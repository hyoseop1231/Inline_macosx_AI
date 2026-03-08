import AppKit
import ApplicationServices
import OSLog

// @MX:ANCHOR: AccessibilityService is the primary text capture mechanism
// @MX:REASON: REQ-E-003 mandates AXUIElement text capture; all text capture routes through this service
// @MX:SPEC: SPEC-INLINE-001

/// Protocol for text capture (testable interface)
protocol TextCapturing: Sendable {
    func captureSelectedText() async throws -> TextSelection?
}

/// Error types for accessibility operations
enum AccessibilityError: Error, Sendable {
    case permissionDenied
    case noFrontmostApplication
    case noFocusedElement
    case noSelectedText
    case apiError(String)
}

/// AXUIElement-based text capture service
/// REQ-E-003: All AXUIElement calls execute on @MainActor
/// REQ-U-003: Uses OSLog, never logs user text
@MainActor
final class AccessibilityService: TextCapturing {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "AccessibilityService")
    private let diagnosticsRecorder: (any AccessibilityCaptureDiagnosticsProviding)?
    private let isDiagnosticsEnabled: @Sendable () -> Bool

    init(
        diagnosticsRecorder: (any AccessibilityCaptureDiagnosticsProviding)? = nil,
        isDiagnosticsEnabled: @escaping @Sendable () -> Bool = {
            UserDefaults.standard.object(forKey: SettingsStorageKey.accessibilityDiagnosticsEnabled.rawValue) as? Bool ?? true
        }
    ) {
        self.diagnosticsRecorder = diagnosticsRecorder
        self.isDiagnosticsEnabled = isDiagnosticsEnabled
    }

    /// Checks if the process has Accessibility permission
    static func isAccessibilityGranted() -> Bool {
        AXIsProcessTrusted()
    }

    /// Requests Accessibility permission with system prompt
    /// REQ-E-002: Display permission dialog and open System Settings
    static func requestAccessibilityPermission() {
        // Use the documented TCC option key string to avoid cross-actor global var access.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    /// Opens System Settings to Accessibility pane
    /// REQ-E-011: Deep link to Privacy & Security > Accessibility
    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Captures selected text from the frontmost application
    /// REQ-E-003: AC-E003-1 through AC-E003-5
    func captureSelectedText() async throws -> TextSelection? {
        guard Self.isAccessibilityGranted() else {
            Self.logger.warning("Accessibility permission not granted")
            throw AccessibilityError.permissionDenied
        }

        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            Self.logger.warning("No frontmost application found")
            throw AccessibilityError.noFrontmostApplication
        }

        let appElement = AXUIElementCreateApplication(frontApp.processIdentifier)

        // Get focused UI element
        var focusedElement: CFTypeRef?
        let focusResult = AXUIElementCopyAttributeValue(
            appElement,
            kAXFocusedUIElementAttribute as CFString,
            &focusedElement
        )
        guard focusResult == .success, focusedElement != nil else {
            Self.logger.info("No focused element found")
            return nil
        }

        let element = focusedElement as! AXUIElement

        // Get selected text
        var selectedTextRef: CFTypeRef?
        let textResult = AXUIElementCopyAttributeValue(
            element,
            kAXSelectedTextAttribute as CFString,
            &selectedTextRef
        )

        guard textResult == .success,
              let text = selectedTextRef as? String,
              !text.isEmpty else {
            Self.logger.info("No text selected")
            return nil
        }

        let windowTitle = getWindowTitle(from: appElement)
        let appContext = AppContext(
            bundleID: frontApp.bundleIdentifier ?? "",
            processID: frontApp.processIdentifier,
            windowTitle: windowTitle
        )
        let runtimeContext = await captureRuntimeContext(
            from: element,
            appContext: appContext,
            selectionCharacterCount: text.count
        )

        Self.logger.info("Text captured from \(frontApp.bundleIdentifier ?? "unknown", privacy: .public)")
        return TextSelection(rawText: text, sourceApp: appContext, runtimeContext: runtimeContext)
    }

    // MARK: - Private Helpers

    private func captureRuntimeContext(
        from element: AXUIElement,
        appContext: AppContext,
        selectionCharacterCount: Int
    ) async -> TextSelectionRuntimeContext? {
        guard let selectionRange = selectedTextRange(from: element) else {
            Self.logger.debug("Runtime context unavailable: selected text range missing")
            await recordDiagnostic(
                appContext: appContext,
                selectionCharacterCount: selectionCharacterCount,
                status: .missingSelectedTextRange,
                range: nil,
                containerLength: nil,
                selectionBounds: nil,
                popupAnchorRect: nil
            )
            return nil
        }

        let window = 160
        let selectionBounds = boundsInScreen(for: selectionRange, from: element)
        let popupAnchorRect = preferredPopupAnchorRect(
            for: selectionRange,
            selectionBounds: selectionBounds,
            from: element
        )
        let leadingContext: String
        let trailingContext: String
        let containerLength: Int?

        if let fullText = stringValue(from: element) {
            let nsText = fullText as NSString
            let safeLocation = min(max(selectionRange.location, 0), nsText.length)
            let safeLength = min(max(selectionRange.length, 0), max(0, nsText.length - safeLocation))
            let leadingLength = min(window, safeLocation)
            let trailingLocation = safeLocation + safeLength
            let trailingLength = min(window, max(0, nsText.length - trailingLocation))

            leadingContext = nsText.substring(with: NSRange(location: safeLocation - leadingLength, length: leadingLength))
            trailingContext = nsText.substring(with: NSRange(location: trailingLocation, length: trailingLength))
            containerLength = nsText.length
        } else {
            leadingContext = parameterizedString(
                for: CFRange(
                    location: max(0, selectionRange.location - window),
                    length: min(window, selectionRange.location)
                ),
                from: element
            ) ?? ""
            trailingContext = parameterizedString(
                for: CFRange(
                    location: selectionRange.location + selectionRange.length,
                    length: window
                ),
                from: element
            ) ?? ""
            containerLength = numberOfCharacters(from: element)
        }

        guard !leadingContext.isEmpty || !trailingContext.isEmpty || containerLength != nil || selectionBounds != nil else {
            Self.logger.debug(
                """
                Runtime context unavailable after capture. hasSelectionBounds=\(selectionBounds != nil, privacy: .public) \
                hasPopupAnchor=\(popupAnchorRect != nil, privacy: .public) \
                containerLengthKnown=\(containerLength != nil, privacy: .public)
                """
            )
            await recordDiagnostic(
                appContext: appContext,
                selectionCharacterCount: selectionCharacterCount,
                status: .unavailableRuntimeContext,
                range: selectionRange,
                containerLength: containerLength,
                selectionBounds: selectionBounds,
                popupAnchorRect: popupAnchorRect
            )
            return nil
        }

        logRuntimeContext(
            selectionRange: selectionRange,
            selectionBounds: selectionBounds,
            popupAnchorRect: popupAnchorRect,
            containerLength: containerLength
        )

        await recordDiagnostic(
            appContext: appContext,
            selectionCharacterCount: selectionCharacterCount,
            status: .captured,
            range: selectionRange,
            containerLength: containerLength,
            selectionBounds: selectionBounds,
            popupAnchorRect: popupAnchorRect
        )

        return TextSelectionRuntimeContext(
            utf16Range: selectionRange,
            leadingContext: leadingContext,
            trailingContext: trailingContext,
            containerUTF16Length: containerLength,
            boundsInScreen: selectionBounds,
            popupAnchorRectInScreen: popupAnchorRect
        )
    }

    private func getWindowTitle(from appElement: AXUIElement) -> String? {
        var window: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(
            appElement,
            kAXFocusedWindowAttribute as CFString,
            &window
        )
        guard result == .success, window != nil else { return nil }

        let windowElement = window as! AXUIElement
        var title: CFTypeRef?
        let titleResult = AXUIElementCopyAttributeValue(
            windowElement,
            kAXTitleAttribute as CFString,
            &title
        )
        return titleResult == .success ? (title as? String) : nil
    }

    private func selectedTextRange(from element: AXUIElement) -> TextSelectionRuntimeRange? {
        var rangeRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(
            element,
            kAXSelectedTextRangeAttribute as CFString,
            &rangeRef
        )
        guard result == .success,
              let value = rangeRef,
              CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        let axValue = unsafeDowncast(value, to: AXValue.self)
        guard AXValueGetType(axValue) == .cfRange else { return nil }

        var range = CFRange()
        guard AXValueGetValue(axValue, .cfRange, &range) else { return nil }
        return TextSelectionRuntimeRange(location: range.location, length: range.length)
    }

    private func stringValue(from element: AXUIElement) -> String? {
        var valueRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(
            element,
            kAXValueAttribute as CFString,
            &valueRef
        )
        guard result == .success else { return nil }
        return valueRef as? String
    }

    private func numberOfCharacters(from element: AXUIElement) -> Int? {
        var valueRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(
            element,
            kAXNumberOfCharactersAttribute as CFString,
            &valueRef
        )
        guard result == .success else { return nil }
        if let number = valueRef as? NSNumber {
            return number.intValue
        }
        return nil
    }

    private func parameterizedString(for range: CFRange, from element: AXUIElement) -> String? {
        guard range.location >= 0, range.length > 0 else { return nil }

        var mutableRange = range
        guard let rangeValue = AXValueCreate(.cfRange, &mutableRange) else {
            return nil
        }

        var result: CFTypeRef?
        let status = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXStringForRangeParameterizedAttribute as CFString,
            rangeValue,
            &result
        )
        guard status == .success else { return nil }
        return result as? String
    }

    private func boundsInScreen(for range: TextSelectionRuntimeRange, from element: AXUIElement) -> CGRect? {
        guard range.location >= 0 else { return nil }

        let requestedLengths: [Int]
        if range.length == 0 {
            requestedLengths = [0, 1]
        } else {
            requestedLengths = [range.length]
        }

        for length in requestedLengths {
            var mutableRange = CFRange(location: range.location, length: length)
            guard let rangeValue = AXValueCreate(.cfRange, &mutableRange) else {
                continue
            }

            var result: CFTypeRef?
            let status = AXUIElementCopyParameterizedAttributeValue(
                element,
                kAXBoundsForRangeParameterizedAttribute as CFString,
                rangeValue,
                &result
            )
            guard status == .success,
                  let value = result,
                  CFGetTypeID(value) == AXValueGetTypeID() else {
                continue
            }

            let axValue = unsafeDowncast(value, to: AXValue.self)
            guard AXValueGetType(axValue) == .cgRect else { continue }

            var rect = CGRect.zero
            guard AXValueGetValue(axValue, .cgRect, &rect), !rect.isNull, !rect.isEmpty else {
                continue
            }
            return rect
        }

        return nil
    }

    private func preferredPopupAnchorRect(
        for selectionRange: TextSelectionRuntimeRange,
        selectionBounds: CGRect?,
        from element: AXUIElement
    ) -> CGRect? {
        let caretLocation = selectionRange.location + selectionRange.length
        if let caretRect = boundsInScreen(
            for: TextSelectionRuntimeRange(location: caretLocation, length: 0),
            from: element
        ) {
            return caretRect
        }

        if selectionRange.length > 0 {
            let trailingLocation = max(selectionRange.location, selectionRange.location + selectionRange.length - 1)
            if let trailingGlyphRect = boundsInScreen(
                for: TextSelectionRuntimeRange(location: trailingLocation, length: 1),
                from: element
            ) {
                return trailingEdgeAnchorRect(for: trailingGlyphRect)
            }
        }

        if let selectionBounds {
            return trailingEdgeAnchorRect(for: selectionBounds)
        }

        return focusedElementFrame(from: element)
    }

    private func trailingEdgeAnchorRect(for rect: CGRect) -> CGRect {
        let anchorWidth = min(max(rect.width, 2), 24)
        return CGRect(
            x: max(rect.minX, rect.maxX - anchorWidth),
            y: rect.minY,
            width: anchorWidth,
            height: max(rect.height, 1)
        )
    }

    private func focusedElementFrame(from element: AXUIElement) -> CGRect? {
        guard let origin = pointAttribute(kAXPositionAttribute as CFString, from: element),
              let size = sizeAttribute(kAXSizeAttribute as CFString, from: element) else {
            return nil
        }

        return CGRect(origin: origin, size: size)
    }

    private func logRuntimeContext(
        selectionRange: TextSelectionRuntimeRange,
        selectionBounds: CGRect?,
        popupAnchorRect: CGRect?,
        containerLength: Int?
    ) {
        let selectionWidth = Int(selectionBounds?.width.rounded() ?? 0)
        let selectionHeight = Int(selectionBounds?.height.rounded() ?? 0)
        let popupAnchorX = Int(popupAnchorRect?.origin.x.rounded() ?? -1)
        let popupAnchorY = Int(popupAnchorRect?.origin.y.rounded() ?? -1)
        let popupAnchorWidth = Int(popupAnchorRect?.width.rounded() ?? 0)
        let popupAnchorHeight = Int(popupAnchorRect?.height.rounded() ?? 0)

        Self.logger.debug(
            """
            Runtime context captured. rangeLocation=\(selectionRange.location, privacy: .public) \
            rangeLength=\(selectionRange.length, privacy: .public) \
            containerLength=\(containerLength ?? -1, privacy: .public) \
            selectionBoundsWidth=\(selectionWidth, privacy: .public) \
            selectionBoundsHeight=\(selectionHeight, privacy: .public) \
            popupAnchorX=\(popupAnchorX, privacy: .public) \
            popupAnchorY=\(popupAnchorY, privacy: .public) \
            popupAnchorWidth=\(popupAnchorWidth, privacy: .public) \
            popupAnchorHeight=\(popupAnchorHeight, privacy: .public)
            """
        )
    }

    private func recordDiagnostic(
        appContext: AppContext,
        selectionCharacterCount: Int,
        status: AccessibilityCaptureDiagnosticStatus,
        range: TextSelectionRuntimeRange?,
        containerLength: Int?,
        selectionBounds: CGRect?,
        popupAnchorRect: CGRect?
    ) async {
        guard let diagnosticsRecorder, isDiagnosticsEnabled() else { return }

        let diagnostic = AccessibilityCaptureDiagnostic(
            bundleID: appContext.bundleID,
            processID: appContext.processID,
            windowTitle: appContext.windowTitle,
            selectionCharacterCount: selectionCharacterCount,
            rangeLocation: range?.location,
            rangeLength: range?.length,
            containerUTF16Length: containerLength,
            selectionBoundsInScreen: selectionBounds,
            popupAnchorRectInScreen: popupAnchorRect,
            status: status
        )
        await diagnosticsRecorder.record(diagnostic)
    }

    private func pointAttribute(_ attribute: CFString, from element: AXUIElement) -> CGPoint? {
        var valueRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &valueRef)
        guard result == .success,
              let value = valueRef,
              CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        let axValue = unsafeDowncast(value, to: AXValue.self)
        guard AXValueGetType(axValue) == .cgPoint else { return nil }

        var point = CGPoint.zero
        guard AXValueGetValue(axValue, .cgPoint, &point) else { return nil }
        return point
    }

    private func sizeAttribute(_ attribute: CFString, from element: AXUIElement) -> CGSize? {
        var valueRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &valueRef)
        guard result == .success,
              let value = valueRef,
              CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        let axValue = unsafeDowncast(value, to: AXValue.self)
        guard AXValueGetType(axValue) == .cgSize else { return nil }

        var size = CGSize.zero
        guard AXValueGetValue(axValue, .cgSize, &size), !size.equalTo(.zero) else { return nil }
        return size
    }
}
