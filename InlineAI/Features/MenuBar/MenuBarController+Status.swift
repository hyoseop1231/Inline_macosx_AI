import AppKit

// [AUTO] @MX:NOTE: Extension on AppDelegate to update menu bar status icon
// @MX:SPEC: SPEC-INLINE-002

/// Extension on AppDelegate for status indicator updates
/// REQ-E-016: Dynamic status indicator in menu bar icon
@MainActor
extension AppDelegate {
    /// Updates the menu bar icon based on current app status
    /// REQ-E-016: AC-E016-1 through AC-E016-3
    func updateStatusIcon(_ status: AppStatus) {
        guard let button = statusItem?.button else { return }
        button.image = NSImage(
            systemSymbolName: status.icon,
            accessibilityDescription: status.accessibilityDescription
        )
    }
}
