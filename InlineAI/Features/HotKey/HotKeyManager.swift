import KeyboardShortcuts
import OSLog

// @MX:NOTE: HotKeyManager registers and handles the global hotkey
// REQ-E-001: System-wide keyboard event capture via KeyboardShortcuts

/// Manages global hotkey registration and callback
/// REQ-E-001: AC-E001-1 through AC-E001-5
@MainActor
final class HotKeyManager {
    private static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "HotKeyManager")

    private var onActivation: (@MainActor () -> Void)?

    /// Registers the global hotkey with a callback
    func register(onActivation: @MainActor @escaping () -> Void) {
        self.onActivation = onActivation
        KeyboardShortcuts.onKeyUp(for: .inlineAIActivation) { [weak self] in
            Task { @MainActor in
                Self.logger.info("Global hotkey activated")
                self?.onActivation?()
            }
        }
        Self.logger.info("Global hotkey registered")
    }

    /// Unregisters the global hotkey
    func unregister() {
        KeyboardShortcuts.disable(.inlineAIActivation)
        onActivation = nil
        Self.logger.info("Global hotkey unregistered")
    }
}
