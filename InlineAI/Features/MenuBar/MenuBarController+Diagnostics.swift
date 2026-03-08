import AppKit

@MainActor
extension AppDelegate {
    func buildAccessibilityDiagnosticsSubmenu() async -> NSMenu {
        let submenu = NSMenu()
        let diagnostics = await environment.accessibilityCaptureDiagnosticsService().getRecent(limit: 6)

        if diagnostics.isEmpty {
            let item = NSMenuItem(title: "No recent captures", action: nil, keyEquivalent: "")
            item.isEnabled = false
            submenu.addItem(item)
            return submenu
        }

        for diagnostic in diagnostics {
            let item = NSMenuItem(
                title: diagnostic.menuTitle,
                action: #selector(copyAccessibilityDiagnostic(_:)),
                keyEquivalent: ""
            )
            item.representedObject = diagnostic.clipboardSummary
            item.target = self
            submenu.addItem(item)
        }

        submenu.addItem(NSMenuItem.separator())
        let clearItem = NSMenuItem(
            title: "Clear Diagnostics",
            action: #selector(clearAccessibilityDiagnostics(_:)),
            keyEquivalent: ""
        )
        clearItem.target = self
        submenu.addItem(clearItem)
        return submenu
    }

    @objc func copyAccessibilityDiagnostic(_ sender: NSMenuItem) {
        guard let summary = sender.representedObject as? String else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(summary, forType: .string)
    }

    @objc func clearAccessibilityDiagnostics(_ sender: NSMenuItem) {
        Task {
            await environment.accessibilityCaptureDiagnosticsService().clear()
        }
    }
}
