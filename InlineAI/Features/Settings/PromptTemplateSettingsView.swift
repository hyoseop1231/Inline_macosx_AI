import AppKit
import SwiftUI

// @MX:NOTE: PromptTemplateSettingsView manages default prompt template selection
// REQ-E-004: Default template picker dropdown

/// Prompt template settings view with default template picker
struct PromptTemplateSettingsView: View {
    @Bindable var viewModel: SettingsViewModel

    // Available templates from PromptTemplate enum
    private let availableTemplates = PromptTemplate.allPredefined

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    // Default template picker
                    Picker("Default Template:", selection: $viewModel.defaultTemplateId) {
                        ForEach(availableTemplates, id: \.id) { template in
                            Text(template.displayName)
                                .tag(template.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .accessibilityIdentifier("defaultTemplatePicker")

                    // Description of selected template
                    if let selectedTemplate = selectedTemplate {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Description:")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Text(templateDescription(for: selectedTemplate))
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 8)
                    }
                }
            } header: {
                Text("Default Prompt Template")
                    .font(.headline)
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("The default template is pre-selected when the popup opens.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("You can still choose a different template in the popup.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Available Templates")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    ForEach(availableTemplates, id: \.id) { template in
                        HStack(alignment: .top) {
                            Text(template.displayName)
                                .fontWeight(.medium)
                                .frame(width: 120, alignment: .leading)

                            Text(templateDescription(for: template))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            } header: {
                Text("Template Reference")
                    .font(.headline)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Computed Properties

    private var selectedTemplate: PromptTemplate? {
        PromptTemplate.fromId(viewModel.defaultTemplateId)
    }

    // MARK: - Helpers

    private func templateDescription(for template: PromptTemplate) -> String {
        switch template {
        case .rewrite:
            return "Improve clarity, flow, and readability while preserving meaning"
        case .translateKoToEn:
            return "Translate Korean text into natural, fluent English"
        case .translateEnToKo:
            return "Translate English text into natural, fluent Korean"
        case .summarize:
            return "Create a concise summary capturing all key points"
        case .expand:
            return "Add more detail, examples, and depth to the text"
        case .fixGrammar:
            return "Fix grammar, spelling, and punctuation errors"
        case .custom:
            return "Custom user-defined prompt"
        }
    }
}

// MARK: - Preview

#if canImport(PreviewsMacros)
#Preview {
    PromptTemplateSettingsView(viewModel: SettingsViewModel())
        .frame(width: 450, height: 400)
}
#endif
