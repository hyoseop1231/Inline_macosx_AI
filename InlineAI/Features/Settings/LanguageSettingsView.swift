import AppKit
import SwiftUI

// @MX:NOTE: LanguageSettingsView manages preferred language for translations
// REQ-E-005: Language preference picker (Korean, English, Japanese)

/// Language settings view with preference picker
struct LanguageSettingsView: View {
    @Bindable var viewModel: SettingsViewModel

    var body: some View {
        Form {
            Section {
                Picker("Preferred Language:", selection: $viewModel.preferredLanguage) {
                    ForEach(PreferredLanguage.allCases) { language in
                        Text(language.displayName)
                            .tag(language)
                    }
                }
                .pickerStyle(.radioGroup)
                .accessibilityIdentifier("languagePicker")

                // Streaming animation toggle
                Toggle("Enable streaming animation", isOn: $viewModel.streamingAnimationEnabled)
                    .accessibilityIdentifier("streamingAnimationToggle")

                Text("When enabled, AI responses appear with a typing animation effect.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } header: {
                Text("Translation Preferences")
                    .font(.headline)
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("This language is used as the default target for translation prompts.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("You can still select a different language in individual translation prompts.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Section {
                Toggle("Ask before inserting transformed text", isOn: $viewModel.showInsertConfirmation)
                    .accessibilityIdentifier("showInsertConfirmationToggle")

                Toggle("Automatically copy completed result to clipboard", isOn: $viewModel.autoCopyToClipboard)
                    .accessibilityIdentifier("autoCopyToClipboardToggle")

                Toggle("Enable direct HWP/HWPX editing (MCP)", isOn: $viewModel.hwpxDirectEditingEnabled)
                    .accessibilityIdentifier("hwpxDirectEditingToggle")
            } header: {
                Text("Result Handling")
                    .font(.headline)
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("When confirmation is enabled, Accept prompts before replacing text in the source app.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("Automatic copy runs when a transformation finishes successfully.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("When enabled, Hancom HWP/HWPX windows try MCP-based direct document edits before AX/clipboard fallback.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Section {
                TextField("MCP Command (optional override)", text: $viewModel.hwpxMCPCommand)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("hwpxMCPCommandField")

                TextField("MCP Arguments", text: $viewModel.hwpxMCPArguments)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("hwpxMCPArgumentsField")

                Stepper(value: $viewModel.hwpxMCPRequestTimeoutSeconds, in: 1...120, step: 1) {
                    Text("Request timeout: \(Int(viewModel.hwpxMCPRequestTimeoutSeconds)) seconds")
                }
                .accessibilityIdentifier("hwpxMCPTimeoutStepper")

                TextField("Document path hint (absolute path)", text: $viewModel.hwpxMCPDocumentPathHint)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("hwpxMCPDocumentPathHintField")

                VStack(alignment: .leading, spacing: 6) {
                    Text("Document search roots (comma, semicolon, or newline separated)")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    TextEditor(text: $viewModel.hwpxMCPDocumentSearchRoots)
                        .font(.system(.body, design: .monospaced))
                        .frame(minHeight: 70)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                        )
                        .accessibilityIdentifier("hwpxMCPDocumentSearchRootsEditor")
                }
            } header: {
                Text("HWP/HWPX MCP")
                    .font(.headline)
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Leave command blank to auto-detect local hwpx-mcp server paths.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("If HWP window titles do not include full paths, set a path hint or search roots.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Language Codes")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    ForEach(PreferredLanguage.allCases) { language in
                        HStack {
                            Text(language.displayName)
                                .frame(width: 100, alignment: .leading)

                            Text(language.rawValue.uppercased())
                                .font(.system(.body, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                }
            } header: {
                Text("Reference")
                    .font(.headline)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Preview

#if canImport(PreviewsMacros)
#Preview {
    LanguageSettingsView(viewModel: SettingsViewModel())
        .frame(width: 450, height: 350)
}
#endif
