import AppKit
import ApplicationServices
import OSLog

// @MX:NOTE: TextInjectionService injects transformed text back via AXUIElement
// REQ-E-008: Set kAXValueAttribute on original focused UI element

/// Protocol for text injection (testable interface)
protocol TextInjecting: Sendable {
    func inject(text: String, into context: AppContext) async throws -> Bool
}

/// AXUIElement-based text injection service
/// REQ-E-008: AC-E008-1 through AC-E008-4
@MainActor
final class TextInjectionService: TextInjecting {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "TextInjection")

    /// Injects text into the source application by setting the AXValue attribute
    func inject(text: String, into context: AppContext) async throws -> Bool {
        guard AccessibilityService.isAccessibilityGranted() else {
            Self.logger.warning("Accessibility permission not granted for injection")
            return false
        }

        // Find the target application by process ID
        let appElement = AXUIElementCreateApplication(context.processID)

        // Get focused UI element
        var focusedElement: CFTypeRef?
        let focusResult = AXUIElementCopyAttributeValue(
            appElement,
            kAXFocusedUIElementAttribute as CFString,
            &focusedElement
        )
        guard focusResult == .success, focusedElement != nil else {
            Self.logger.info("No focused element for injection")
            return false
        }

        let element = focusedElement as! AXUIElement

        // Set the selected text to the transformed text
        let setResult = AXUIElementSetAttributeValue(
            element,
            kAXSelectedTextAttribute as CFString,
            text as CFTypeRef
        )

        if setResult == .success {
            Self.logger.info("Text injected via AXUIElement")
            return true
        } else {
            Self.logger.info("AXUIElement injection failed with status: \(setResult.rawValue)")
            return false
        }
    }
}
