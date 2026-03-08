import SwiftUI

// @MX:NOTE: ButtonRowView provides context-aware button states for popup workflow
// REQ-U-003: Button row visibility with state-adaptive buttons
// REQ-S-002: Popup button states during streaming
// REQ-S-003: Popup button states after completion

/// Popup phase for button state management
enum PopupPhase: Equatable {
    case idle
    case streaming
    case completed
    case applied
    case error
}

/// Button row view with context-aware button states
/// REQ-U-003: AC-U003-1 through AC-U003-4
struct ButtonRowView: View {
    let phase: PopupPhase
    let onAccept: () -> Void
    let onReject: () -> Void
    let onCancel: () -> Void
    let onCopy: () -> Void
    var onExport: (() -> Void)? = nil
    let onRetry: () -> Void
    var onUndo: (() -> Void)? = nil
    var acceptButtonTitle: String = "Accept"
    var acceptButtonIcon: String = "checkmark"
    var showsCopyButton: Bool = true
    var showsExportButton: Bool = false

    /// Shows checkmark confirmation after copy
    var copyConfirmVisible: Bool = false
    var exportConfirmVisible: Bool = false

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                switch phase {
                case .idle:
                    emptyState

                case .streaming:
                    streamingButtons

                case .completed:
                    completedButtons

                case .applied:
                    appliedButtons

                case .error:
                    errorButtons
                }
            }

            if let hint = footerHint {
                HStack {
                    Text(hint)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 2)
        .frame(minHeight: 58)
    }

    // MARK: - Phase Views

    private var emptyState: some View {
        EmptyView()
    }

    /// REQ-S-002: AC-S002-1 through AC-S002-3
    private var streamingButtons: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Processing...")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(0.06))
            )

            Spacer(minLength: 0)

            Button {
                onCancel()
            } label: {
                Label("Cancel", systemImage: "xmark.circle")
            }
            .buttonStyle(.bordered)
            .keyboardShortcut(.escape)
            .accessibilityIdentifier("cancelButton")
        }
    }

    /// REQ-S-003: AC-S003-1 through AC-S003-3
    private var completedButtons: some View {
        HStack(spacing: 10) {
            Button {
                onCopy()
            } label: {
                Label(copyConfirmVisible ? "Copied" : "Copy",
                      systemImage: copyConfirmVisible ? "checkmark.circle.fill" : "doc.on.clipboard")
            }
            .buttonStyle(.bordered)
            .help("Copy to clipboard")
            .accessibilityIdentifier("copyButton")

            if showsExportButton, let onExport {
                Button {
                    onExport()
                } label: {
                    Label(exportConfirmVisible ? "Exported" : "Export",
                          systemImage: exportConfirmVisible ? "checkmark.circle.fill" : "square.and.arrow.down")
                }
                .buttonStyle(.bordered)
                .help("Save the current result to a file")
                .accessibilityIdentifier("exportButton")
            }

            Button {
                onRetry()
            } label: {
                Label("Retry", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .keyboardShortcut("r", modifiers: .command)
            .help("Retry transformation (Cmd+R)")
            .accessibilityIdentifier("retryButton")

            Spacer(minLength: 0)

            Button {
                onReject()
            } label: {
                Label("Reject", systemImage: "xmark")
            }
            .buttonStyle(.bordered)
            .foregroundStyle(.red)
            .help("Discard result without injection")
            .accessibilityIdentifier("rejectButton")

            Button {
                onAccept()
            } label: {
                Label(acceptButtonTitle, systemImage: acceptButtonIcon)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return)
            .help("Accept and inject text (Enter)")
            .accessibilityIdentifier("acceptButton")
        }
    }

    /// REQ-U-003: AC-U003-4 - On error: Retry and Cancel enabled
    private var errorButtons: some View {
        HStack(spacing: 12) {
            Button {
                onRetry()
            } label: {
                Label("Retry", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut("r", modifiers: .command)
            .help("Retry transformation (Cmd+R)")
            .accessibilityIdentifier("retryButton")

            Spacer(minLength: 0)

            Button {
                onCancel()
            } label: {
                Label("Cancel", systemImage: "xmark.circle")
            }
            .buttonStyle(.bordered)
            .keyboardShortcut(.escape)
            .accessibilityIdentifier("cancelButton")
        }
    }

    private var footerHint: String? {
        switch phase {
        case .idle:
            return nil
        case .streaming:
            return "Esc cancels the active generation."
        case .completed:
            return "Return accepts the result. Cmd+R regenerates."
        case .applied:
            return "Cmd+U undoes the last structured HWP edit."
        case .error:
            return "Cmd+R retries the failed action."
        }
    }

    private var appliedButtons: some View {
        HStack(spacing: 10) {
            if showsCopyButton {
                Button {
                    onCopy()
                } label: {
                    Label(copyConfirmVisible ? "Copied" : "Copy",
                          systemImage: copyConfirmVisible ? "checkmark.circle.fill" : "doc.on.clipboard")
                }
                .buttonStyle(.bordered)
                .help("Copy the applied text")
                .accessibilityIdentifier("copyButton")
            }

            if showsExportButton, let onExport {
                Button {
                    onExport()
                } label: {
                    Label(exportConfirmVisible ? "Exported" : "Export",
                          systemImage: exportConfirmVisible ? "checkmark.circle.fill" : "square.and.arrow.down")
                }
                .buttonStyle(.bordered)
                .help("Save the applied result to a file")
                .accessibilityIdentifier("exportButton")
            }

            Spacer(minLength: 0)

            if let onUndo {
                Button {
                    onUndo()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.bordered)
                .keyboardShortcut("u", modifiers: .command)
                .help("Undo the last structured HWP edit (Cmd+U)")
                .accessibilityIdentifier("undoButton")
            }

            Button {
                onCancel()
            } label: {
                Label("Close", systemImage: "xmark.circle")
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return)
            .accessibilityIdentifier("closeButton")
        }
    }
}

// MARK: - Preview

#if canImport(PreviewsMacros)
#Preview("Streaming") {
    ButtonRowView(
        phase: .streaming,
        onAccept: {},
        onReject: {},
        onCancel: {},
        onCopy: {},
        onRetry: {}
    )
    .padding()
    .frame(width: 400)
}

#Preview("Completed") {
    ButtonRowView(
        phase: .completed,
        onAccept: {},
        onReject: {},
        onCancel: {},
        onCopy: {},
        onRetry: {},
        copyConfirmVisible: true
    )
    .padding()
    .frame(width: 400)
}

#Preview("Error") {
    ButtonRowView(
        phase: .error,
        onAccept: {},
        onReject: {},
        onCancel: {},
        onCopy: {},
        onRetry: {}
    )
    .padding()
    .frame(width: 400)
}
#endif
