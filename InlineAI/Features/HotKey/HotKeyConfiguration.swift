import KeyboardShortcuts

// @MX:NOTE: HotKeyConfiguration defines the default and configurable hotkey
// REQ-E-001: Cmd+Shift+I global hotkey via KeyboardShortcuts package

extension KeyboardShortcuts.Name {
    /// Default hotkey: Cmd+Shift+I for inline AI activation
    /// REQ-E-001: AC-E001-4 - registered via KeyboardShortcuts SPM package
    static let inlineAIActivation = Self("inlineAIActivation", default: .init(.i, modifiers: [.command, .shift]))
}
