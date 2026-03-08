import AppKit

// @MX:NOTE: PopupAlertPresenting centralizes modal alerts for popup actions.

@MainActor
protocol PopupAlertPresenting {
    func confirmEdit(intent: HWPDocumentEditIntent, previewText: String?) -> Bool
    func presentEditFailure(intent: HWPDocumentEditIntent)
    func presentUndoFailure()
}

@MainActor
struct SystemPopupAlertPresenter: PopupAlertPresenting {
    func confirmEdit(intent: HWPDocumentEditIntent, previewText: String?) -> Bool {
        let copy = confirmationCopy(for: intent)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = copy.title
        alert.informativeText = """
        \(copy.message)

        \(preview(for: previewText))
        """
        alert.addButton(withTitle: copy.primaryButton)
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    func presentEditFailure(intent: HWPDocumentEditIntent) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = failureTitle(for: intent)
        alert.informativeText = failureMessage(for: intent)
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func presentUndoFailure() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Couldn't undo the last document edit."
        alert.informativeText = "Retry while Hancom HWP is focused. The last applied document change may still be present."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func preview(for transformedText: String?) -> String {
        let preview = (transformedText ?? "")
            .split(whereSeparator: \.isNewline)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if preview.isEmpty {
            return "(Empty text)"
        }
        if preview.count > 160 {
            return String(preview.prefix(160)) + "..."
        }
        return preview
    }

    private func confirmationCopy(for intent: HWPDocumentEditIntent) -> (title: String, message: String, primaryButton: String) {
        switch intent {
        case .replaceSelection:
            return (
                title: "Apply transformed text?",
                message: "This will replace the current selection in the source app.",
                primaryButton: "Replace"
            )
        case .insertBefore:
            return (
                title: "Insert generated text before the current selection?",
                message: "This will add new text immediately before the matched HWP paragraph.",
                primaryButton: "Insert"
            )
        case .insertAfter:
            return (
                title: "Insert generated text after the current selection?",
                message: "This will add new text immediately after the matched HWP paragraph.",
                primaryButton: "Insert"
            )
        case .appendToSection:
            return (
                title: "Append generated text to the current section?",
                message: "This will add new text after the last block in the matched HWP section.",
                primaryButton: "Append"
            )
        case .deleteSelection:
            return (
                title: "Delete the matched selection?",
                message: "This will remove the matched HWP paragraph block(s) from the document.",
                primaryButton: "Delete"
            )
        }
    }

    private func failureTitle(for intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "Couldn't apply transformed text."
        case .insertBefore, .insertAfter, .appendToSection:
            return "Couldn't insert generated text."
        case .deleteSelection:
            return "Couldn't delete the selected content."
        }
    }

    private func failureMessage(for intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "The generated result is still available in the popup. Copy it manually or retry after refocusing the source app."
        case .insertBefore, .insertAfter, .appendToSection:
            return "The generated result is still available in the popup. Retry after refocusing Hancom HWP or copy the text manually."
        case .deleteSelection:
            return "Retry after refocusing Hancom HWP. The document was not changed."
        }
    }
}
