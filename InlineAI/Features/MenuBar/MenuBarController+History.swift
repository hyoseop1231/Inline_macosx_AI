import AppKit

// [AUTO] @MX:NOTE: Extension on AppDelegate to build history submenu
// @MX:SPEC: SPEC-INLINE-002

/// Extension on AppDelegate for transformation history menu
/// REQ-E-013: Menu bar history submenu with last 5 entries
@MainActor
extension AppDelegate {
    private static let maxHistoryPreviewLength = 60

    /// Builds the "Recent Transformations" submenu
    /// REQ-E-013: AC-E013-1 through AC-E013-4
    func buildHistorySubmenu() async -> NSMenu {
        let submenu = NSMenu()
        let records = await environment.historyService().getAll()

        if records.isEmpty {
            let item = NSMenuItem(
                title: "No recent transformations",
                action: nil,
                keyEquivalent: ""
            )
            item.isEnabled = false
            submenu.addItem(item)
        } else {
            // Show newest first (reversed) for natural reading order
            for record in records.reversed() {
                let item = NSMenuItem(
                    title: historyItemTitle(for: record),
                    action: #selector(copyHistoryItem(_:)),
                    keyEquivalent: ""
                )
                item.representedObject = record.resultText
                item.target = self
                submenu.addItem(item)
            }

            submenu.addItem(NSMenuItem.separator())
            let clearItem = NSMenuItem(
                title: "Clear History",
                action: #selector(clearHistoryMenu(_:)),
                keyEquivalent: ""
            )
            clearItem.target = self
            submenu.addItem(clearItem)
        }
        return submenu
    }

    /// Formats a history item title for menu readability.
    func historyItemTitle(for record: TransformationRecord) -> String {
        let normalized = record.originalText
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let preview: String
        if normalized.isEmpty {
            preview = "(Empty text)"
        } else if normalized.count > Self.maxHistoryPreviewLength {
            preview = String(normalized.prefix(Self.maxHistoryPreviewLength)) + "..."
        } else {
            preview = normalized
        }

        return "\(preview) -> \(record.taskMode.displayName)"
    }

    /// Copy the history item's result text to clipboard
    @objc func copyHistoryItem(_ sender: NSMenuItem) {
        guard let text = sender.representedObject as? String else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// Clears all in-memory transformation history records.
    @objc func clearHistoryMenu(_ sender: NSMenuItem) {
        Task {
            await environment.historyService().clear()
        }
    }
}
