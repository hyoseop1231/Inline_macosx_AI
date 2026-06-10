import AppKit
import SwiftUI

// @MX:NOTE: APIKeySettingsView handles API key input, validation, and storage
// REQ-E-002: API key input with masked display, validation, test connection

/// API Key settings view with masked input and validation
struct APIKeySettingsView: View {
    @Bindable var viewModel: SettingsViewModel

    // Local state for input
    @State private var inputKey: String = ""
    @State private var isEditing: Bool = false
    @State private var maskedDisplay: String = "Loading..."
    @State private var hasExistingKey: Bool = false

    // 프록시/엔드포인트 override — 비우면 api.anthropic.com + Keychain 키 사용
    @AppStorage(ClaudeAPIClient.baseURLDefaultsKey) private var apiBaseURL: String = ""
    @AppStorage(ClaudeAPIClient.modelDefaultsKey) private var apiModel: String = ""

    var body: some View {
        Form {
            Section {
                if isEditing {
                    // Input mode - show secure field for new key entry
                    SecureField("API Key", text: $inputKey)
                        .textFieldStyle(.roundedBorder)
                        .help("Enter your Anthropic API key (starts with sk-ant-)")
                        .accessibilityIdentifier("apiKeyInput")

                    HStack {
                        Button("Save") {
                            Task {
                                await saveKey()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(inputKey.isEmpty)

                        Button("Cancel") {
                            cancelEditing()
                        }
                        .buttonStyle(.bordered)
                    }
                } else {
                    // Display mode - show masked key
                    HStack {
                        Text(maskedDisplay)
                            .font(.system(.body, design: .monospaced))
                            .foregroundColor(hasExistingKey ? .primary : .secondary)

                        Spacer()

                        if hasExistingKey {
                            Button("Delete") {
                                Task {
                                    await deleteKey()
                                }
                            }
                            .buttonStyle(.bordered)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("deleteApiKeyButton")
                        }

                        Button(hasExistingKey ? "Change" : "Add") {
                            startEditing()
                        }
                        .accessibilityIdentifier("changeApiKeyButton")
                    }

                    // Success indicator
                    if viewModel.apiKeySaveSuccess {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("API key saved successfully")
                                .foregroundColor(.green)
                        }
                        .transition(.opacity)
                    }
                }

                // Validation error
                if let error = viewModel.apiKeyValidationError {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.red)
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                    .accessibilityIdentifier("apiKeyValidationError")
                }
            } header: {
                Text("Anthropic API Key")
                    .font(.headline)
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your API key is stored securely in the macOS Keychain.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("The key must start with 'sk-ant-' and be at least 26 characters long.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Section {
                TextField("Base URL (예: http://127.0.0.1:8080)", text: $apiBaseURL)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("apiBaseURLInput")

                TextField("Model (예: claude-sonnet-4-6)", text: $apiModel)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("apiModelInput")
            } header: {
                Text("Endpoint Override (선택)")
                    .font(.headline)
            } footer: {
                Text("anthropic Messages 프로토콜을 말하는 로컬 프록시로 바꾸면 API 키 없이 동작합니다. 비우면 기본값(api.anthropic.com / \(ClaudeAPIClient.defaultModel)).")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section {
                HStack {
                    Button("Test Connection") {
                        Task {
                            _ = await viewModel.testConnection()
                        }
                    }
                    .disabled(!hasExistingKey || viewModel.isTestingConnection)
                    .accessibilityIdentifier("testConnectionButton")

                    if viewModel.isTestingConnection {
                        ProgressView()
                            .scaleEffect(0.7)
                    }

                    Spacer()

                    // Connection test result
                    if let result = viewModel.connectionTestResult {
                        HStack(spacing: 4) {
                            Image(systemName: result.isSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(result.isSuccess ? .green : .red)
                            Text(result.message)
                                .foregroundColor(result.isSuccess ? .green : .red)
                                .font(.caption)
                        }
                    }
                }
            } header: {
                Text("Connection Test")
                    .font(.headline)
            }
        }
        .formStyle(.grouped)
        .task {
            await loadExistingKey()
        }
    }

    // MARK: - Actions

    private func loadExistingKey() async {
        hasExistingKey = await viewModel.hasAPIKey
        maskedDisplay = await viewModel.apiKeyMasked
    }

    private func startEditing() {
        isEditing = true
        inputKey = ""
        viewModel.apiKeyValidationError = nil
        viewModel.apiKeySaveSuccess = false
    }

    private func cancelEditing() {
        isEditing = false
        inputKey = ""
        viewModel.apiKeyValidationError = nil
    }

    private func saveKey() async {
        do {
            try await viewModel.saveAPIKey(inputKey)
            isEditing = false
            inputKey = ""
            await loadExistingKey()
        } catch {
            // Error is already set in viewModel
        }
    }

    private func deleteKey() async {
        do {
            try await viewModel.deleteAPIKey()
            await MainActor.run {
                viewModel.connectionTestResult = nil
                viewModel.apiKeyValidationError = nil
                viewModel.apiKeySaveSuccess = false
            }
            await loadExistingKey()
        } catch {
            await MainActor.run {
                viewModel.apiKeyValidationError = error.localizedDescription
            }
        }
    }
}

// MARK: - Preview

#if canImport(PreviewsMacros)
#Preview {
    APIKeySettingsView(viewModel: SettingsViewModel())
        .frame(width: 450, height: 300)
}
#endif
