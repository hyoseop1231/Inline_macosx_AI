import AppKit
import CoreGraphics
import OSLog

// @MX:NOTE: ClipboardCaptureService is the fallback text capture when AXUIElement fails
// REQ-E-004: Clipboard fallback via Cmd+C simulation

/// Clipboard-based text capture fallback service
/// REQ-E-004: AC-E004-1 through AC-E004-3
@MainActor
final class ClipboardCaptureService: TextCapturing {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "ClipboardCapture")

    /// Captures selected text using clipboard simulation
    ///
    /// Strategy:
    /// 1. Save current clipboard contents
    /// 2. Simulate Cmd+C to copy selection
    /// 3. Read plain text from NSPasteboard
    /// 4. Restore original clipboard contents
    func captureSelectedText() async throws -> TextSelection? {
        let pasteboard = NSPasteboard.general

        // Save original clipboard
        let originalItems = snapshotPasteboardItems(pasteboard)
        let originalChangeCount = pasteboard.changeCount

        // Simulate Cmd+C
        simulateCmdC()

        // Wait for clipboard update; if unchanged, treat as "no selection"
        let didUpdate = await waitForPasteboardChange(
            pasteboard,
            from: originalChangeCount,
            timeout: .milliseconds(450),
            pollInterval: .milliseconds(25)
        )

        // Read captured text only after update
        let capturedText = didUpdate ? pasteboard.string(forType: .string) : nil

        // Restore original clipboard
        restorePasteboardItems(originalItems, to: pasteboard)

        guard let text = capturedText, !text.isEmpty else {
            Self.logger.info("Clipboard capture: no text captured")
            return nil
        }

        // Build context from frontmost app
        let frontApp = NSWorkspace.shared.frontmostApplication
        let appContext = AppContext(
            bundleID: frontApp?.bundleIdentifier ?? "",
            processID: frontApp?.processIdentifier ?? 0,
            windowTitle: nil
        )

        Self.logger.info("Text captured via clipboard fallback")
        return TextSelection(rawText: text, sourceApp: appContext)
    }

    // MARK: - Private

    private func snapshotPasteboardItems(_ pasteboard: NSPasteboard) -> [NSPasteboardItem] {
        pasteboard.pasteboardItems?.map { item in
            let snapshot = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) {
                    snapshot.setData(data, forType: type)
                }
            }
            return snapshot
        } ?? []
    }

    private func restorePasteboardItems(_ items: [NSPasteboardItem], to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }
        _ = pasteboard.writeObjects(items)
    }

    private func waitForPasteboardChange(
        _ pasteboard: NSPasteboard,
        from baseline: Int,
        timeout: Duration,
        pollInterval: Duration
    ) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)

        while clock.now < deadline {
            if pasteboard.changeCount != baseline {
                return true
            }
            try? await Task.sleep(for: pollInterval)
        }
        return pasteboard.changeCount != baseline
    }

    private func simulateCmdC() {
        let source = CGEventSource(stateID: .combinedSessionState)
        // Key code 0x08 = 'C'
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x08, keyDown: true)
        keyDown?.flags = .maskCommand
        keyDown?.post(tap: .cgAnnotatedSessionEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x08, keyDown: false)
        keyUp?.flags = .maskCommand
        keyUp?.post(tap: .cgAnnotatedSessionEventTap)
    }
}
