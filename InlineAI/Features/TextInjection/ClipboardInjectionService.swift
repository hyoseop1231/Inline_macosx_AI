import AppKit
import CoreGraphics
import OSLog

// @MX:NOTE: ClipboardInjectionService is the fallback when AXUIElement injection fails
// REQ-E-009: Clipboard + Cmd+V simulation for Electron apps

/// Clipboard-based text injection fallback
/// REQ-E-009: AC-E009-1 through AC-E009-3
@MainActor
final class ClipboardInjectionService: TextInjecting {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "ClipboardInjection")
    typealias AppActivator = @MainActor @Sendable (AppContext) async -> Bool
    typealias PasteAction = @MainActor @Sendable () -> Void

    private let pasteboard: NSPasteboard
    private let appActivator: AppActivator
    private let pasteAction: PasteAction
    private let prePasteDelay: Duration
    private let postPasteDelay: Duration

    init(
        pasteboard: NSPasteboard = .general,
        appActivator: @escaping AppActivator = ClipboardInjectionService.activateTargetApplication(for:),
        pasteAction: @escaping PasteAction = ClipboardInjectionService.performPasteAction,
        prePasteDelay: Duration = .milliseconds(50),
        postPasteDelay: Duration = .milliseconds(120)
    ) {
        self.pasteboard = pasteboard
        self.appActivator = appActivator
        self.pasteAction = pasteAction
        self.prePasteDelay = prePasteDelay
        self.postPasteDelay = postPasteDelay
    }

    /// Injects text by placing on clipboard and simulating Cmd+V
    func inject(text: String, into context: AppContext) async throws -> Bool {
        let originalItems = snapshotPasteboardItems(pasteboard)

        guard await appActivator(context) else {
            Self.logger.warning("Unable to activate target application for clipboard injection")
            return false
        }

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        do {
            // Brief delay to ensure pasteboard is updated
            try await Task.sleep(for: prePasteDelay)

            // REQ-E-009: AC-E009-2 - Cmd+V simulation via CGEvent with key code 0x09
            pasteAction()
            // Give target app time to consume the temporary pasteboard value.
            try await Task.sleep(for: postPasteDelay)
        } catch {
            restorePasteboardItems(originalItems, to: pasteboard)
            throw error
        }

        restorePasteboardItems(originalItems, to: pasteboard)

        Self.logger.info("Text injected via clipboard fallback")
        return true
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

    private static func activateTargetApplication(for context: AppContext) async -> Bool {
        guard context.processID > 0,
              let targetApp = NSRunningApplication(processIdentifier: context.processID) else {
            return false
        }

        if targetApp.isActive {
            return true
        }

        let requestedActivation = targetApp.activate(options: [])
        try? await Task.sleep(for: .milliseconds(120))
        return requestedActivation || targetApp.isActive
    }

    private static func performPasteAction() {
        let source = CGEventSource(stateID: .combinedSessionState)
        // Key code 0x09 = 'V'
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true)
        keyDown?.flags = .maskCommand
        keyDown?.post(tap: .cgAnnotatedSessionEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false)
        keyUp?.flags = .maskCommand
        keyUp?.post(tap: .cgAnnotatedSessionEventTap)
    }
}
