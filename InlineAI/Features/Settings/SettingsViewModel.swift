import AppKit
import SwiftUI
import Foundation
import KeyboardShortcuts

// @MX:NOTE: SettingsViewModel manages user preferences with @AppStorage and Keychain integration
// REQ-U-002: Non-secret settings persistence in UserDefaults
// REQ-E-002: API key validation and Keychain storage

/// Keys for UserDefaults storage
enum SettingsStorageKey: String {
    case defaultTemplateId = "defaultTemplateId"
    case preferredLanguage = "preferredLanguage"
    case streamingAnimationEnabled = "streamingAnimationEnabled"
    case showInsertConfirmation = "showInsertConfirmation"
    case autoCopyToClipboard = "autoCopyToClipboard"
    case hwpxDirectEditingEnabled = "hwpxDirectEditingEnabled"
    case hwpxMCPCommand = "hwpxMCPCommand"
    case hwpxMCPArguments = "hwpxMCPArguments"
    case hwpxMCPRequestTimeoutSeconds = "hwpxMCPRequestTimeoutSeconds"
    case hwpxMCPDocumentPathHint = "hwpxMCPDocumentPathHint"
    case hwpxMCPDocumentSearchRoots = "hwpxMCPDocumentSearchRoots"
    case hwpBridgeUseRouter = "hwpBridgeUseRouter"
    case rhwpBridgeEnabled = "rhwpBridgeEnabled"
    case rhwpAllowHwpxWrite = "rhwpAllowHwpxWrite"
    case recentReferenceFocusQueries = "recentReferenceFocusQueries"
    case savedReferenceFocusPresets = "savedReferenceFocusPresets"
    case settingsWindowPosition = "settingsWindowPosition"
    case accessibilityDiagnosticsEnabled = "accessibilityDiagnosticsEnabled"
}

/// Supported languages for translation prompts
enum PreferredLanguage: String, CaseIterable, Identifiable {
    case korean = "ko"
    case english = "en"
    case japanese = "ja"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .korean: return "Korean"
        case .english: return "English"
        case .japanese: return "Japanese"
        }
    }
}

/// Protocol for Keychain access to enable testability
/// Methods are async because KeychainService is an actor
protocol KeychainServicing: Sendable {
    func retrieveAPIKey() async throws -> String?
    func saveAPIKey(_ key: String) async throws
    func deleteAPIKey() async throws
}

/// Extension to make KeychainService conform to KeychainServicing
/// KeychainService actor methods are implicitly async when called from outside
extension KeychainService: KeychainServicing {}

/// ViewModel for Settings window
/// @MainActor isolated for UI binding safety
/// @Observable for SwiftUI reactive updates
@MainActor
@Observable
final class SettingsViewModel {
    typealias ConnectionTester = @Sendable (String) async -> ConnectionTestResult

    // MARK: - Published Properties

    /// Default prompt template ID for new popup invocations
    /// REQ-E-004: AC-E004-4 - persists across app restarts
    var defaultTemplateId: String {
        didSet {
            UserDefaults.standard.set(defaultTemplateId, forKey: SettingsStorageKey.defaultTemplateId.rawValue)
        }
    }

    /// Preferred target language for translations
    /// REQ-E-005: AC-E005-3 - persists across app restarts
    var preferredLanguage: PreferredLanguage {
        didSet {
            UserDefaults.standard.set(preferredLanguage.rawValue, forKey: SettingsStorageKey.preferredLanguage.rawValue)
        }
    }

    /// Toggle for character-by-character streaming animation
    /// REQ-E-015: AC-E015-3 - animation can be disabled
    var streamingAnimationEnabled: Bool {
        didSet {
            UserDefaults.standard.set(streamingAnimationEnabled, forKey: SettingsStorageKey.streamingAnimationEnabled.rawValue)
        }
    }

    /// Toggle for confirmation prompt before final text injection
    var showInsertConfirmation: Bool {
        didSet {
            UserDefaults.standard.set(showInsertConfirmation, forKey: SettingsStorageKey.showInsertConfirmation.rawValue)
        }
    }

    /// Toggle for automatically copying completed result to clipboard
    var autoCopyToClipboard: Bool {
        didSet {
            UserDefaults.standard.set(autoCopyToClipboard, forKey: SettingsStorageKey.autoCopyToClipboard.rawValue)
        }
    }

    /// Toggle for direct HWPX editing path via MCP bridge.
    var hwpxDirectEditingEnabled: Bool {
        didSet {
            UserDefaults.standard.set(hwpxDirectEditingEnabled, forKey: SettingsStorageKey.hwpxDirectEditingEnabled.rawValue)
        }
    }

    /// Command used to start the HWPX MCP server (for example: node, bun, uvx).
    var hwpxMCPCommand: String {
        didSet {
            UserDefaults.standard.set(hwpxMCPCommand, forKey: SettingsStorageKey.hwpxMCPCommand.rawValue)
        }
    }

    /// Raw command-line arguments passed to the MCP command.
    var hwpxMCPArguments: String {
        didSet {
            UserDefaults.standard.set(hwpxMCPArguments, forKey: SettingsStorageKey.hwpxMCPArguments.rawValue)
        }
    }

    /// Request timeout (seconds) for MCP JSON-RPC calls.
    var hwpxMCPRequestTimeoutSeconds: Double {
        didSet {
            let clamped = min(max(hwpxMCPRequestTimeoutSeconds, 1), 120)
            if clamped != hwpxMCPRequestTimeoutSeconds {
                hwpxMCPRequestTimeoutSeconds = clamped
                return
            }
            UserDefaults.standard.set(clamped, forKey: SettingsStorageKey.hwpxMCPRequestTimeoutSeconds.rawValue)
        }
    }

    /// Optional absolute file path hint used by MCP `open_document`.
    var hwpxMCPDocumentPathHint: String {
        didSet {
            UserDefaults.standard.set(hwpxMCPDocumentPathHint, forKey: SettingsStorageKey.hwpxMCPDocumentPathHint.rawValue)
        }
    }

    /// Optional semicolon/comma/newline-separated roots for resolving window title -> file path.
    var hwpxMCPDocumentSearchRoots: String {
        didSet {
            UserDefaults.standard.set(hwpxMCPDocumentSearchRoots, forKey: SettingsStorageKey.hwpxMCPDocumentSearchRoots.rawValue)
        }
    }

    /// Toggle for runtime AX diagnostics capture and persistence.
    var accessibilityDiagnosticsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(accessibilityDiagnosticsEnabled, forKey: SettingsStorageKey.accessibilityDiagnosticsEnabled.rawValue)
        }
    }

    /// API key validation state
    var apiKeyValidationError: String?

    /// API key save success state
    var apiKeySaveSuccess: Bool = false

    /// API key test connection state
    var isTestingConnection: Bool = false

    /// API key test result
    var connectionTestResult: ConnectionTestResult?

    /// Most recent AX diagnostics shown in Settings.
    var recentAccessibilityDiagnostics: [AccessibilityCaptureDiagnostic] = []

    /// Export / refresh status for AX diagnostics.
    var accessibilityDiagnosticsStatusMessage: String?

    // MARK: - Private Properties

    private let keychainService: KeychainServicing
    private let connectionTester: ConnectionTester?
    private let accessibilityCaptureDiagnosticsService: any AccessibilityCaptureDiagnosticsProviding
    private let popupResultExportService: any PopupResultExporting

    // MARK: - Computed Properties

    /// Masked API key display showing only last 4 characters
    /// REQ-E-002: AC-E002-1, AC-E002-4 - mask all but last 4 chars
    var apiKeyMasked: String {
        get async {
            do {
                guard let key = try await keychainService.retrieveAPIKey() else {
                    return "Not configured"
                }
                return maskAPIKey(key)
            } catch {
                return "Not configured"
            }
        }
    }

    /// Check if API key exists in Keychain
    var hasAPIKey: Bool {
        get async {
            do {
                return try await keychainService.retrieveAPIKey() != nil
            } catch {
                return false
            }
        }
    }

    // MARK: - Initialization

    init(
        keychainService: KeychainServicing = KeychainService(),
        connectionTester: ConnectionTester? = nil,
        accessibilityCaptureDiagnosticsService: any AccessibilityCaptureDiagnosticsProviding = AccessibilityCaptureDiagnosticsService.shared,
        popupResultExportService: any PopupResultExporting = PopupResultExportService()
    ) {
        self.keychainService = keychainService
        self.connectionTester = connectionTester
        self.accessibilityCaptureDiagnosticsService = accessibilityCaptureDiagnosticsService
        self.popupResultExportService = popupResultExportService

        // Load persisted values from UserDefaults
        let storedTemplateValue = UserDefaults.standard.string(forKey: SettingsStorageKey.defaultTemplateId.rawValue)
        if let storedTemplateValue,
           let migratedTemplate = PromptTemplate.allPredefined.first(where: { $0.displayName == storedTemplateValue }) {
            self.defaultTemplateId = migratedTemplate.id
            UserDefaults.standard.set(migratedTemplate.id, forKey: SettingsStorageKey.defaultTemplateId.rawValue)
        } else if let storedTemplateValue,
                  PromptTemplate.fromId(storedTemplateValue) != nil {
            self.defaultTemplateId = storedTemplateValue
        } else {
            self.defaultTemplateId = PromptTemplate.rewrite.id
        }
        self.preferredLanguage = PreferredLanguage(rawValue: UserDefaults.standard.string(forKey: SettingsStorageKey.preferredLanguage.rawValue) ?? "en") ?? .english
        self.streamingAnimationEnabled = UserDefaults.standard.object(forKey: SettingsStorageKey.streamingAnimationEnabled.rawValue) as? Bool ?? true
        self.showInsertConfirmation = UserDefaults.standard.object(forKey: SettingsStorageKey.showInsertConfirmation.rawValue) as? Bool ?? false
        self.autoCopyToClipboard = UserDefaults.standard.object(forKey: SettingsStorageKey.autoCopyToClipboard.rawValue) as? Bool ?? true
        self.hwpxDirectEditingEnabled = UserDefaults.standard.object(forKey: SettingsStorageKey.hwpxDirectEditingEnabled.rawValue) as? Bool ?? true
        self.hwpxMCPCommand = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPCommand.rawValue) ?? ""
        self.hwpxMCPArguments = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPArguments.rawValue) ?? ""
        let storedTimeout = (UserDefaults.standard.object(forKey: SettingsStorageKey.hwpxMCPRequestTimeoutSeconds.rawValue) as? NSNumber)?.doubleValue ?? 10
        self.hwpxMCPRequestTimeoutSeconds = min(max(storedTimeout, 1), 120)
        self.hwpxMCPDocumentPathHint = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPDocumentPathHint.rawValue) ?? ""
        self.hwpxMCPDocumentSearchRoots = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPDocumentSearchRoots.rawValue) ?? ""
        self.accessibilityDiagnosticsEnabled = UserDefaults.standard.object(forKey: SettingsStorageKey.accessibilityDiagnosticsEnabled.rawValue) as? Bool ?? true
    }

    // MARK: - API Key Management

    /// Validates API key format
    /// REQ-E-002: AC-E002-2 - check starts with 'sk-ant-' and minimum length
    /// - Parameter key: The API key to validate
    /// - Returns: true if valid, false otherwise
    func validateAPIKey(_ key: String) -> Bool {
        // Clear previous validation error
        apiKeyValidationError = nil

        // Check minimum length (sk-ant- prefix + at least 20 characters)
        guard key.count >= 26 else {
            apiKeyValidationError = "Invalid API key format - too short"
            return false
        }

        // Check prefix
        guard key.hasPrefix("sk-ant-") else {
            apiKeyValidationError = "Invalid API key format - must start with sk-ant-"
            return false
        }

        return true
    }

    /// Saves API key to Keychain after validation
    /// REQ-E-002: AC-E002-3 - valid key stored in Keychain
    /// - Parameter key: The API key to save
    /// - Throws: KeychainError on save failure
    func saveAPIKey(_ key: String) async throws {
        // Validate first
        guard validateAPIKey(key) else {
            throw SettingsError.invalidAPIKeyFormat
        }

        // Save to Keychain
        try await keychainService.saveAPIKey(key)
        NotificationCenter.default.post(name: .inlineAIApiKeyDidChange, object: nil)

        // Update success state
        apiKeySaveSuccess = true
        apiKeyValidationError = nil

        // Reset success state after delay
        Task {
            try? await Task.sleep(for: .seconds(2))
            await MainActor.run {
                self.apiKeySaveSuccess = false
            }
        }
    }

    /// Deletes the stored API key from Keychain
    func deleteAPIKey() async throws {
        try await keychainService.deleteAPIKey()
        NotificationCenter.default.post(name: .inlineAIApiKeyDidChange, object: nil)
    }

    /// Tests API connection with current key
    /// REQ-E-002: AC-E002-5 - minimal API call to verify key works
    /// - Returns: Connection test result
    func testConnection() async -> ConnectionTestResult {
        isTestingConnection = true
        connectionTestResult = nil

        do {
            guard let key = try await keychainService.retrieveAPIKey() else {
                let result: ConnectionTestResult = .failure("No API key configured")
                isTestingConnection = false
                connectionTestResult = result
                return result
            }

            // Validate key format first
            guard validateAPIKey(key) else {
                let result: ConnectionTestResult = .failure(apiKeyValidationError ?? "Invalid API key format")
                isTestingConnection = false
                connectionTestResult = result
                return result
            }

            // Perform minimal API call
            let result = await performConnectionTest(with: key)
            isTestingConnection = false
            connectionTestResult = result
            return result
        } catch {
            let result: ConnectionTestResult = .failure(error.localizedDescription)
            isTestingConnection = false
            connectionTestResult = result
            return result
        }
    }

    /// Performs actual API connection test
    /// - Parameter apiKey: The API key to test
    /// - Returns: Connection test result
    private func performConnectionTest(with apiKey: String) async -> ConnectionTestResult {
        if let connectionTester {
            return await connectionTester(apiKey)
        }

        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let body: [String: Any] = [
            "model": "claude-sonnet-4-20250514",
            "max_tokens": 1,
            "messages": [
                ["role": "user", "content": "ping"]
            ],
            "stream": false,
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            return .failure("Failed to encode connection test request")
        }

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                return .failure("Invalid response from server")
            }

            switch httpResponse.statusCode {
            case 200:
                return .success
            case 401:
                return .failure("Invalid API key")
            case 429:
                return .failure("Rate limit exceeded. Try again later.")
            default:
                return .failure("Connection failed (HTTP \(httpResponse.statusCode))")
            }
        } catch {
            return .failure("Network error: \(error.localizedDescription)")
        }
    }

    // MARK: - Helper Methods

    /// Masks API key showing only last 4 characters
    /// - Parameter key: The API key to mask
    /// - Returns: Masked string in format "****...xxxx"
    private func maskAPIKey(_ key: String) -> String {
        guard key.count > 4 else {
            return "****"
        }
        let lastFour = String(key.suffix(4))
        return "****...\(lastFour)"
    }

    // MARK: - Window Position

    /// Saves Settings window position
    /// REQ-O-001: AC-O001-1 - remember window position
    func saveWindowPosition(_ origin: CGPoint) {
        let positionData = ["x": origin.x, "y": origin.y]
        UserDefaults.standard.set(positionData, forKey: SettingsStorageKey.settingsWindowPosition.rawValue)
    }

    /// Loads saved Settings window position
    /// - Returns: Saved window position or nil if not saved
    func loadWindowPosition() -> CGPoint? {
        guard let positionData = UserDefaults.standard.dictionary(forKey: SettingsStorageKey.settingsWindowPosition.rawValue) else {
            return nil
        }

        func toCGFloat(_ value: Any?) -> CGFloat? {
            switch value {
            case let value as CGFloat:
                return value
            case let value as Double:
                return CGFloat(value)
            case let value as Float:
                return CGFloat(value)
            case let value as NSNumber:
                return CGFloat(value.doubleValue)
            default:
                return nil
            }
        }

        guard let x = toCGFloat(positionData["x"]),
              let y = toCGFloat(positionData["y"]) else {
            return nil
        }
        return CGPoint(x: x, y: y)
    }

    // MARK: - Reset to Defaults

    /// Resets hotkey to default (Cmd+Shift+I)
    /// REQ-E-003: AC-E003-4 - Reset to Default button
    func resetHotkeyToDefault() {
        // Reset KeyboardShortcuts to default
        KeyboardShortcuts.reset(.inlineAIActivation)
    }

    // MARK: - Accessibility Diagnostics

    func refreshAccessibilityDiagnostics(limit: Int = 12) async {
        recentAccessibilityDiagnostics = await accessibilityCaptureDiagnosticsService.getRecent(limit: limit)
        if let latest = recentAccessibilityDiagnostics.first {
            accessibilityDiagnosticsStatusMessage = "Latest: \(latest.menuTitle)"
        } else {
            accessibilityDiagnosticsStatusMessage = "No captured diagnostics yet"
        }
    }

    func clearAccessibilityDiagnostics() async {
        await accessibilityCaptureDiagnosticsService.clear()
        recentAccessibilityDiagnostics = []
        accessibilityDiagnosticsStatusMessage = "Diagnostics cleared"
    }

    func copyAccessibilityDiagnostics(limit: Int = 12) async {
        do {
            let payload = try await accessibilityCaptureDiagnosticsService.exportJSONLines(limit: limit)
            guard !payload.isEmpty else {
                accessibilityDiagnosticsStatusMessage = "No diagnostics to copy"
                return
            }

            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(payload, forType: .string)
            accessibilityDiagnosticsStatusMessage = "Copied \(min(limit, recentAccessibilityDiagnostics.count)) diagnostics"
        } catch {
            accessibilityDiagnosticsStatusMessage = "Copy failed: \(error.localizedDescription)"
        }
    }

    func exportAccessibilityDiagnostics() async {
        do {
            let payload = try await accessibilityCaptureDiagnosticsService.exportJSONLines(limit: nil)
            guard !payload.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                accessibilityDiagnosticsStatusMessage = "No diagnostics to export"
                return
            }

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyyMMdd-HHmmss"
            let fileName = "accessibility-diagnostics-\(formatter.string(from: Date())).jsonl"
            let url = try await popupResultExportService.export(text: payload, suggestedFileName: fileName)
            if let url {
                accessibilityDiagnosticsStatusMessage = "Exported \(url.lastPathComponent)"
            } else {
                accessibilityDiagnosticsStatusMessage = "Export cancelled"
            }
        } catch {
            accessibilityDiagnosticsStatusMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    func accessibilityDiagnosticsLogPath() async -> String {
        let url = await accessibilityCaptureDiagnosticsService.logFileURL()
        return url.path
    }
}

// MARK: - Supporting Types

/// Connection test result
enum ConnectionTestResult: Equatable {
    case success
    case failure(String)

    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    var message: String {
        switch self {
        case .success:
            return "Connection successful"
        case .failure(let message):
            return message
        }
    }
}

/// Settings-specific errors
enum SettingsError: LocalizedError {
    case invalidAPIKeyFormat
    case keychainError(Error)

    var errorDescription: String? {
        switch self {
        case .invalidAPIKeyFormat:
            return "Invalid API key format"
        case .keychainError(let error):
            return "Keychain error: \(error.localizedDescription)"
        }
    }
}

extension Notification.Name {
    static let inlineAIApiKeyDidChange = Notification.Name("inlineAIApiKeyDidChange")
}
