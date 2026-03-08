import XCTest
@testable import InlineAI

// MockKeychainServicing is defined in Mocks/MockKeychainServicing.swift

actor MockAccessibilityCaptureDiagnosticsService: AccessibilityCaptureDiagnosticsProviding {
    var diagnostics: [AccessibilityCaptureDiagnostic] = []
    var exportedPayload: String = ""
    let logURL: URL

    init(
        diagnostics: [AccessibilityCaptureDiagnostic] = [],
        exportedPayload: String = "",
        logURL: URL = URL(fileURLWithPath: "/tmp/accessibility-captures.jsonl")
    ) {
        self.diagnostics = diagnostics
        self.exportedPayload = exportedPayload
        self.logURL = logURL
    }

    func record(_ diagnostic: AccessibilityCaptureDiagnostic) async {
        diagnostics.append(diagnostic)
    }

    func getRecent(limit: Int) async -> [AccessibilityCaptureDiagnostic] {
        Array(diagnostics.suffix(limit)).reversed()
    }

    func exportJSONLines(limit: Int?) async throws -> String {
        if exportedPayload.isEmpty {
            let records = limit.map { Array(diagnostics.suffix($0)) } ?? diagnostics
            return records
                .map { #"{"bundleID":"\#($0.bundleID)","status":"\#($0.status.rawValue)"}"# }
                .joined(separator: "\n")
        }
        return exportedPayload
    }

    func logFileURL() async -> URL {
        logURL
    }

    func clear() async {
        diagnostics.removeAll()
    }
}

@MainActor
final class MockSettingsPopupResultExportService: PopupResultExporting {
    private(set) var lastExportedText: String?
    private(set) var lastSuggestedFileName: String?
    var returnedURL: URL?

    func export(text: String, suggestedFileName: String) async throws -> URL? {
        lastExportedText = text
        lastSuggestedFileName = suggestedFileName
        return returnedURL
    }
}

// MARK: - SettingsViewModel Tests
// SPEC-INLINE-002: REQ-E-002 API Key Input and Validation, REQ-U-002 Non-Secret Settings

@MainActor
final class SettingsViewModelTests: XCTestCase {

    private var mockKeychain: MockKeychainServicing!
    private var viewModel: SettingsViewModel!
    private var mockDiagnosticsService: MockAccessibilityCaptureDiagnosticsService!
    private var mockPopupResultExportService: MockSettingsPopupResultExportService!

    override func setUp() async throws {
        try await super.setUp()
        mockKeychain = MockKeychainServicing()
        mockDiagnosticsService = MockAccessibilityCaptureDiagnosticsService()
        mockPopupResultExportService = MockSettingsPopupResultExportService()
        viewModel = SettingsViewModel(
            keychainService: mockKeychain,
            connectionTester: { _ in .success },
            accessibilityCaptureDiagnosticsService: mockDiagnosticsService,
            popupResultExportService: mockPopupResultExportService
        )
    }

    override func tearDown() async throws {
        viewModel = nil
        mockKeychain = nil
        mockDiagnosticsService = nil
        mockPopupResultExportService = nil
        try await super.tearDown()
    }

    // MARK: - Default Values Tests

    /// Test that default template ID defaults to "rewrite" (or whatever UserDefaults holds)
    func testDefaultTemplateIdHasValue() {
        // Then -- defaultTemplateId should have a value loaded from UserDefaults
        XCTAssertFalse(viewModel.defaultTemplateId.isEmpty, "defaultTemplateId should have a default value")
    }

    /// Test legacy display-name template values are migrated to stable template IDs
    func testDefaultTemplateIdMigratesFromDisplayName() {
        let key = SettingsStorageKey.defaultTemplateId.rawValue
        let originalValue = UserDefaults.standard.string(forKey: key)
        defer {
            if let originalValue {
                UserDefaults.standard.set(originalValue, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }

        UserDefaults.standard.set("Translate KO > EN", forKey: key)
        let migratedViewModel = SettingsViewModel(
            keychainService: mockKeychain,
            connectionTester: { _ in .success }
        )

        XCTAssertEqual(migratedViewModel.defaultTemplateId, "translate-ko-en")
        XCTAssertEqual(UserDefaults.standard.string(forKey: key), "translate-ko-en")
    }

    /// Test that preferredLanguage has a valid default
    func testPreferredLanguageDefaultValue() {
        // Then -- should be one of the valid PreferredLanguage cases
        let allLanguages = PreferredLanguage.allCases
        XCTAssertTrue(allLanguages.contains(viewModel.preferredLanguage), "preferredLanguage should be a valid case")
    }

    /// Test that streamingAnimationEnabled defaults to true
    func testStreamingAnimationEnabledDefaultValue() {
        // Then -- default is true per REQ-E-015
        XCTAssertTrue(viewModel.streamingAnimationEnabled, "streamingAnimationEnabled should default to true")
    }

    /// Test that showInsertConfirmation defaults to false
    func testShowInsertConfirmationDefaultValue() {
        XCTAssertFalse(viewModel.showInsertConfirmation, "showInsertConfirmation should default to false")
    }

    /// Test that autoCopyToClipboard defaults to true
    func testAutoCopyToClipboardDefaultValue() {
        XCTAssertTrue(viewModel.autoCopyToClipboard, "autoCopyToClipboard should default to true")
    }

    /// Test that hwpxDirectEditingEnabled defaults to true
    func testHwpxDirectEditingEnabledDefaultValue() {
        XCTAssertTrue(viewModel.hwpxDirectEditingEnabled, "hwpxDirectEditingEnabled should default to true")
    }

    /// Test that hwpxMCPCommand defaults to empty
    func testHwpxMCPCommandDefaultValue() {
        XCTAssertEqual(viewModel.hwpxMCPCommand, "")
    }

    /// Test that hwpxMCPArguments defaults to empty
    func testHwpxMCPArgumentsDefaultValue() {
        XCTAssertEqual(viewModel.hwpxMCPArguments, "")
    }

    /// Test that hwpxMCPRequestTimeoutSeconds defaults to 10
    func testHwpxMCPRequestTimeoutDefaultValue() {
        XCTAssertEqual(viewModel.hwpxMCPRequestTimeoutSeconds, 10)
    }

    /// Test that hwpxMCPDocumentPathHint defaults to empty
    func testHwpxMCPDocumentPathHintDefaultValue() {
        XCTAssertEqual(viewModel.hwpxMCPDocumentPathHint, "")
    }

    /// Test that hwpxMCPDocumentSearchRoots defaults to empty
    func testHwpxMCPDocumentSearchRootsDefaultValue() {
        XCTAssertEqual(viewModel.hwpxMCPDocumentSearchRoots, "")
    }

    /// Test that accessibility diagnostics default to enabled.
    func testAccessibilityDiagnosticsEnabledDefaultValue() {
        let key = SettingsStorageKey.accessibilityDiagnosticsEnabled.rawValue
        let originalValue = UserDefaults.standard.object(forKey: key)
        defer {
            if let originalValue {
                UserDefaults.standard.set(originalValue, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }

        UserDefaults.standard.removeObject(forKey: key)
        let refreshedViewModel = SettingsViewModel(
            keychainService: mockKeychain,
            connectionTester: { _ in .success },
            accessibilityCaptureDiagnosticsService: mockDiagnosticsService,
            popupResultExportService: mockPopupResultExportService
        )

        XCTAssertTrue(refreshedViewModel.accessibilityDiagnosticsEnabled)
    }

    // MARK: - API Key Validation Tests

    /// Test valid API key with sk-ant- prefix and sufficient length
    func testValidateAPIKey_validFormat() {
        // Given
        let validKey = "sk-ant-api03-valid-key-12345678901234567890"

        // When
        let isValid = viewModel.validateAPIKey(validKey)

        // Then
        XCTAssertTrue(isValid, "API key with sk-ant- prefix and length >= 26 should be valid")
        XCTAssertNil(viewModel.apiKeyValidationError, "No validation error for valid key")
    }

    /// Test empty API key is invalid
    func testValidateAPIKey_empty() {
        // Given
        let emptyKey = ""

        // When
        let isValid = viewModel.validateAPIKey(emptyKey)

        // Then
        XCTAssertFalse(isValid, "Empty API key should be invalid")
        XCTAssertNotNil(viewModel.apiKeyValidationError)
    }

    /// Test API key with wrong prefix is invalid
    func testValidateAPIKey_wrongPrefix() {
        // Given
        let wrongPrefix = "invalid-prefix-key-12345678901234567890"

        // When
        let isValid = viewModel.validateAPIKey(wrongPrefix)

        // Then
        XCTAssertFalse(isValid, "API key without sk-ant- prefix should be invalid")
        XCTAssertNotNil(viewModel.apiKeyValidationError)
        XCTAssertTrue(viewModel.apiKeyValidationError?.contains("sk-ant-") ?? false)
    }

    /// Test API key too short is invalid
    func testValidateAPIKey_tooShort() {
        // Given
        let shortKey = "sk-ant-short"

        // When
        let isValid = viewModel.validateAPIKey(shortKey)

        // Then
        XCTAssertFalse(isValid, "API key shorter than 26 chars should be invalid")
        XCTAssertNotNil(viewModel.apiKeyValidationError)
        XCTAssertTrue(viewModel.apiKeyValidationError?.contains("short") ?? false)
    }

    /// Test API key with whitespace only is invalid
    func testValidateAPIKey_whitespaceOnly() {
        // Given
        let whitespaceKey = "   "

        // When
        let isValid = viewModel.validateAPIKey(whitespaceKey)

        // Then
        XCTAssertFalse(isValid, "Whitespace-only API key should be invalid")
    }

    /// Test validation clears previous error on valid key
    func testValidateAPIKey_clearsPreviousError() {
        // Given -- set a previous error
        _ = viewModel.validateAPIKey("bad")
        XCTAssertNotNil(viewModel.apiKeyValidationError)

        // When -- validate a good key
        let validKey = "sk-ant-api03-valid-key-12345678901234567890"
        let isValid = viewModel.validateAPIKey(validKey)

        // Then
        XCTAssertTrue(isValid)
        XCTAssertNil(viewModel.apiKeyValidationError, "Validation error should be cleared")
    }

    // MARK: - API Key Masking Tests

    /// Test masked API key shows last 4 chars with asterisks
    func testAPIKeyMasked_existingKey() async {
        // Given
        let testKey = "sk-ant-api03-1234567890abcdef-1234567890abcdef"
        try? await mockKeychain.saveAPIKey(testKey)

        // When
        let masked = await viewModel.apiKeyMasked

        // Then
        XCTAssertTrue(masked.hasPrefix("****"), "Masked key should start with ****")
        XCTAssertTrue(masked.contains("..."), "Masked key should contain ellipsis")
        XCTAssertTrue(masked.hasSuffix("cdef"), "Masked key should show last 4 chars")
        XCTAssertEqual(masked, "****...cdef")
    }

    /// Test masked API key when not configured
    func testAPIKeyMasked_notConfigured() async {
        // Given -- no key stored

        // When
        let masked = await viewModel.apiKeyMasked

        // Then
        XCTAssertEqual(masked, "Not configured")
    }

    /// Test masked API key with short key (4 or fewer chars)
    func testAPIKeyMasked_shortKey() async {
        // Given
        try? await mockKeychain.saveAPIKey("abcd")

        // When
        let masked = await viewModel.apiKeyMasked

        // Then
        XCTAssertEqual(masked, "****", "Short key should show only asterisks")
    }

    /// Test masked API key with exactly 5 chars
    func testAPIKeyMasked_fiveChars() async {
        // Given
        try? await mockKeychain.saveAPIKey("abcde")

        // When
        let masked = await viewModel.apiKeyMasked

        // Then
        XCTAssertTrue(masked.hasSuffix("bcde"), "Should show last 4 of 5-char key")
    }

    // MARK: - Accessibility Diagnostics Tests

    func testRefreshAccessibilityDiagnosticsLoadsRecentDiagnostics() async {
        let diagnostic = AccessibilityCaptureDiagnostic(
            bundleID: "com.hancom.hwp",
            processID: 100,
            windowTitle: "draft.hwpx",
            selectionCharacterCount: 9,
            rangeLocation: 3,
            rangeLength: 2,
            containerUTF16Length: 90,
            selectionBoundsInScreen: nil,
            popupAnchorRectInScreen: nil,
            status: .captured
        )
        await mockDiagnosticsService.record(diagnostic)

        await viewModel.refreshAccessibilityDiagnostics()

        XCTAssertEqual(viewModel.recentAccessibilityDiagnostics.first?.bundleID, "com.hancom.hwp")
        XCTAssertEqual(viewModel.accessibilityDiagnosticsStatusMessage, "Latest: Captured · com.hancom.hwp · draft.hwpx")
    }

    func testClearAccessibilityDiagnosticsRemovesRecentEntries() async {
        await mockDiagnosticsService.record(
            AccessibilityCaptureDiagnostic(
                bundleID: "com.test.app",
                processID: 5,
                windowTitle: nil,
                selectionCharacterCount: 3,
                rangeLocation: 1,
                rangeLength: 1,
                containerUTF16Length: 10,
                selectionBoundsInScreen: nil,
                popupAnchorRectInScreen: nil,
                status: .missingSelectedTextRange
            )
        )
        await viewModel.refreshAccessibilityDiagnostics()

        await viewModel.clearAccessibilityDiagnostics()

        XCTAssertTrue(viewModel.recentAccessibilityDiagnostics.isEmpty)
        XCTAssertEqual(viewModel.accessibilityDiagnosticsStatusMessage, "Diagnostics cleared")
    }

    func testExportAccessibilityDiagnosticsUsesPopupExportService() async {
        let expectedURL = URL(fileURLWithPath: "/tmp/accessibility-export.jsonl")
        mockPopupResultExportService.returnedURL = expectedURL
        await mockDiagnosticsService.record(
            AccessibilityCaptureDiagnostic(
                bundleID: "com.hancom.hwp",
                processID: 42,
                windowTitle: "memo.hwpx",
                selectionCharacterCount: 11,
                rangeLocation: 4,
                rangeLength: 3,
                containerUTF16Length: 44,
                selectionBoundsInScreen: nil,
                popupAnchorRectInScreen: nil,
                status: .captured
            )
        )

        await viewModel.exportAccessibilityDiagnostics()

        XCTAssertEqual(mockPopupResultExportService.lastExportedText?.contains("\"bundleID\":\"com.hancom.hwp\""), true)
        XCTAssertEqual(mockPopupResultExportService.lastSuggestedFileName?.hasPrefix("accessibility-diagnostics-"), true)
        XCTAssertEqual(viewModel.accessibilityDiagnosticsStatusMessage, "Exported accessibility-export.jsonl")
    }

    // MARK: - Save API Key Tests

    /// Test saving a valid API key succeeds
    func testSaveAPIKey_valid() async throws {
        // Given
        let validKey = "sk-ant-api03-valid-key-12345678901234567890"

        // When
        try await viewModel.saveAPIKey(validKey)

        // Then
        XCTAssertTrue(viewModel.apiKeySaveSuccess, "Save should succeed")
        XCTAssertNil(viewModel.apiKeyValidationError, "No error after successful save")
        let retrieved = try? await mockKeychain.retrieveAPIKey()
        XCTAssertEqual(retrieved, validKey, "Key should be stored in keychain")
    }

    /// Test saving API key posts change notification for API client invalidation
    func testSaveAPIKey_postsChangeNotification() async throws {
        let exp = expectation(description: "API key change notification posted")
        let token = NotificationCenter.default.addObserver(
            forName: .inlineAIApiKeyDidChange,
            object: nil,
            queue: .main
        ) { _ in
            exp.fulfill()
        }
        defer { NotificationCenter.default.removeObserver(token) }

        try await viewModel.saveAPIKey("sk-ant-api03-valid-key-12345678901234567890")
        await fulfillment(of: [exp], timeout: 1.0)
    }

    /// Test saving an invalid API key throws error
    func testSaveAPIKey_invalid() async {
        // Given
        let invalidKey = "invalid-key"

        // When/Then
        do {
            try await viewModel.saveAPIKey(invalidKey)
            XCTFail("Should throw SettingsError.invalidAPIKeyFormat")
        } catch {
            XCTAssertTrue(error is SettingsError, "Should throw SettingsError")
        }
    }

    /// Test saving fails when keychain throws
    func testSaveAPIKey_keychainError() async {
        // Given
        mockKeychain.shouldThrow = true
        let validKey = "sk-ant-api03-valid-key-12345678901234567890"

        // When/Then
        do {
            try await viewModel.saveAPIKey(validKey)
            XCTFail("Should throw keychain error")
        } catch {
            // Expected
        }
    }

    // MARK: - Delete API Key Tests

    /// Test deleting API key
    func testDeleteAPIKey() async throws {
        // Given
        try await mockKeychain.saveAPIKey("sk-ant-api03-key-to-delete-12345678901234567890")

        // When
        try await viewModel.deleteAPIKey()

        // Then
        let retrieved = try? await mockKeychain.retrieveAPIKey()
        XCTAssertNil(retrieved, "Key should be deleted")
    }

    /// Test deleting API key posts change notification for API client invalidation
    func testDeleteAPIKey_postsChangeNotification() async throws {
        try await mockKeychain.saveAPIKey("sk-ant-api03-key-to-delete-12345678901234567890")

        let exp = expectation(description: "API key delete notification posted")
        let token = NotificationCenter.default.addObserver(
            forName: .inlineAIApiKeyDidChange,
            object: nil,
            queue: .main
        ) { _ in
            exp.fulfill()
        }
        defer { NotificationCenter.default.removeObserver(token) }

        try await viewModel.deleteAPIKey()
        await fulfillment(of: [exp], timeout: 1.0)
    }

    // MARK: - hasAPIKey Tests

    /// Test hasAPIKey when key exists
    func testHasAPIKey_true() async {
        // Given
        try? await mockKeychain.saveAPIKey("sk-ant-test")

        // When
        let hasKey = await viewModel.hasAPIKey

        // Then
        XCTAssertTrue(hasKey)
    }

    /// Test hasAPIKey when no key
    func testHasAPIKey_false() async {
        // When
        let hasKey = await viewModel.hasAPIKey

        // Then
        XCTAssertFalse(hasKey)
    }

    // MARK: - Preference Persistence Tests

    /// Test preferredLanguage change persists to UserDefaults
    func testPreferredLanguagePersistsToUserDefaults() {
        // Given
        let original = viewModel.preferredLanguage

        // When
        viewModel.preferredLanguage = .japanese

        // Then
        let stored = UserDefaults.standard.string(forKey: SettingsStorageKey.preferredLanguage.rawValue)
        XCTAssertEqual(stored, PreferredLanguage.japanese.rawValue)

        // Cleanup -- restore original
        viewModel.preferredLanguage = original
    }

    /// Test streamingAnimationEnabled change persists to UserDefaults
    func testStreamingAnimationEnabledPersistsToUserDefaults() {
        // Given
        let original = viewModel.streamingAnimationEnabled

        // When
        viewModel.streamingAnimationEnabled = false

        // Then
        let stored = UserDefaults.standard.bool(forKey: SettingsStorageKey.streamingAnimationEnabled.rawValue)
        XCTAssertFalse(stored)

        // Cleanup
        viewModel.streamingAnimationEnabled = original
    }

    /// Test defaultTemplateId change persists to UserDefaults
    func testDefaultTemplateIdPersistsToUserDefaults() {
        // Given
        let original = viewModel.defaultTemplateId

        // When
        viewModel.defaultTemplateId = "translate-ko-en"

        // Then
        let stored = UserDefaults.standard.string(forKey: SettingsStorageKey.defaultTemplateId.rawValue)
        XCTAssertEqual(stored, "translate-ko-en")

        // Cleanup
        viewModel.defaultTemplateId = original
    }

    /// Test showInsertConfirmation change persists to UserDefaults
    func testShowInsertConfirmationPersistsToUserDefaults() {
        // Given
        let original = viewModel.showInsertConfirmation

        // When
        viewModel.showInsertConfirmation = true

        // Then
        let stored = UserDefaults.standard.bool(forKey: SettingsStorageKey.showInsertConfirmation.rawValue)
        XCTAssertTrue(stored)

        // Cleanup
        viewModel.showInsertConfirmation = original
    }

    /// Test autoCopyToClipboard change persists to UserDefaults
    func testAutoCopyToClipboardPersistsToUserDefaults() {
        // Given
        let original = viewModel.autoCopyToClipboard

        // When
        viewModel.autoCopyToClipboard = false

        // Then
        let stored = UserDefaults.standard.bool(forKey: SettingsStorageKey.autoCopyToClipboard.rawValue)
        XCTAssertFalse(stored)

        // Cleanup
        viewModel.autoCopyToClipboard = original
    }

    /// Test hwpxDirectEditingEnabled change persists to UserDefaults
    func testHwpxDirectEditingEnabledPersistsToUserDefaults() {
        // Given
        let original = viewModel.hwpxDirectEditingEnabled

        // When
        viewModel.hwpxDirectEditingEnabled = false

        // Then
        let stored = UserDefaults.standard.bool(forKey: SettingsStorageKey.hwpxDirectEditingEnabled.rawValue)
        XCTAssertFalse(stored)

        // Cleanup
        viewModel.hwpxDirectEditingEnabled = original
    }

    /// Test hwpxMCPCommand change persists to UserDefaults
    func testHwpxMCPCommandPersistsToUserDefaults() {
        let original = viewModel.hwpxMCPCommand

        viewModel.hwpxMCPCommand = "node"

        let stored = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPCommand.rawValue)
        XCTAssertEqual(stored, "node")

        viewModel.hwpxMCPCommand = original
    }

    /// Test hwpxMCPArguments change persists to UserDefaults
    func testHwpxMCPArgumentsPersistsToUserDefaults() {
        let original = viewModel.hwpxMCPArguments

        viewModel.hwpxMCPArguments = "/tmp/server.js --flag"

        let stored = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPArguments.rawValue)
        XCTAssertEqual(stored, "/tmp/server.js --flag")

        viewModel.hwpxMCPArguments = original
    }

    /// Test hwpxMCPRequestTimeoutSeconds change persists to UserDefaults
    func testHwpxMCPRequestTimeoutPersistsToUserDefaults() {
        let original = viewModel.hwpxMCPRequestTimeoutSeconds

        viewModel.hwpxMCPRequestTimeoutSeconds = 25

        let stored = UserDefaults.standard.double(forKey: SettingsStorageKey.hwpxMCPRequestTimeoutSeconds.rawValue)
        XCTAssertEqual(stored, 25)

        viewModel.hwpxMCPRequestTimeoutSeconds = original
    }

    /// Test hwpxMCPDocumentPathHint change persists to UserDefaults
    func testHwpxMCPDocumentPathHintPersistsToUserDefaults() {
        let original = viewModel.hwpxMCPDocumentPathHint

        viewModel.hwpxMCPDocumentPathHint = "/Users/test/sample.hwpx"

        let stored = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPDocumentPathHint.rawValue)
        XCTAssertEqual(stored, "/Users/test/sample.hwpx")

        viewModel.hwpxMCPDocumentPathHint = original
    }

    /// Test hwpxMCPDocumentSearchRoots change persists to UserDefaults
    func testHwpxMCPDocumentSearchRootsPersistsToUserDefaults() {
        let original = viewModel.hwpxMCPDocumentSearchRoots

        viewModel.hwpxMCPDocumentSearchRoots = "/Users/test/Documents;/Users/test/Desktop"

        let stored = UserDefaults.standard.string(forKey: SettingsStorageKey.hwpxMCPDocumentSearchRoots.rawValue)
        XCTAssertEqual(stored, "/Users/test/Documents;/Users/test/Desktop")

        viewModel.hwpxMCPDocumentSearchRoots = original
    }

    // MARK: - Window Position Tests

    /// Test save and load window position
    func testSaveAndLoadWindowPosition() {
        // Given
        let position = CGPoint(x: 100, y: 200)

        // When
        viewModel.saveWindowPosition(position)
        let loaded = viewModel.loadWindowPosition()

        // Then
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.x, 100)
        XCTAssertEqual(loaded?.y, 200)

        // Cleanup
        UserDefaults.standard.removeObject(forKey: SettingsStorageKey.settingsWindowPosition.rawValue)
    }

    /// Test load window position when not saved
    func testLoadWindowPosition_notSaved() {
        // Given
        UserDefaults.standard.removeObject(forKey: SettingsStorageKey.settingsWindowPosition.rawValue)

        // When
        let loaded = viewModel.loadWindowPosition()

        // Then
        XCTAssertNil(loaded)
    }

    // MARK: - PreferredLanguage Enum Tests

    /// Test PreferredLanguage has expected cases
    func testPreferredLanguageCases() {
        let allCases = PreferredLanguage.allCases
        XCTAssertEqual(allCases.count, 3)
        XCTAssertTrue(allCases.contains(.korean))
        XCTAssertTrue(allCases.contains(.english))
        XCTAssertTrue(allCases.contains(.japanese))
    }

    /// Test PreferredLanguage displayName values
    func testPreferredLanguageDisplayNames() {
        XCTAssertEqual(PreferredLanguage.korean.displayName, "Korean")
        XCTAssertEqual(PreferredLanguage.english.displayName, "English")
        XCTAssertEqual(PreferredLanguage.japanese.displayName, "Japanese")
    }

    /// Test PreferredLanguage rawValues
    func testPreferredLanguageRawValues() {
        XCTAssertEqual(PreferredLanguage.korean.rawValue, "ko")
        XCTAssertEqual(PreferredLanguage.english.rawValue, "en")
        XCTAssertEqual(PreferredLanguage.japanese.rawValue, "ja")
    }

    // MARK: - Connection Test Tests

    /// Test connection test with no API key
    func testTestConnection_noKey() async {
        // Given -- no key stored in mock keychain

        // When
        let result = await viewModel.testConnection()

        // Then
        XCTAssertFalse(result.isSuccess)
        XCTAssertTrue(result.message.contains("No API key"))
    }

    /// Test connection test sets loading state
    func testTestConnection_setsLoadingState() async {
        // Given
        try? await mockKeychain.saveAPIKey("sk-ant-api03-valid-key-12345678901234567890")

        // When -- test connection is async
        _ = await viewModel.testConnection()

        // Then -- after completion, loading should be false
        XCTAssertFalse(viewModel.isTestingConnection, "Should not be testing after completion")
    }

    // MARK: - Security Tests

    /// Test API key is not stored in UserDefaults
    func testNoAPIKeyInUserDefaults() {
        // Given
        let userDefaults = UserDefaults.standard

        // When
        let allKeys = userDefaults.dictionaryRepresentation().keys

        // Then
        for key in allKeys {
            XCTAssertFalse(
                key.lowercased().contains("apikey") ||
                key.lowercased().contains("api_key") ||
                key.lowercased().contains("secret"),
                "UserDefaults should not contain API key: \(key)"
            )
        }
    }

    // MARK: - ConnectionTestResult Tests

    /// Test ConnectionTestResult success
    func testConnectionTestResult_success() {
        let result = ConnectionTestResult.success
        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.message, "Connection successful")
    }

    /// Test ConnectionTestResult failure
    func testConnectionTestResult_failure() {
        let result = ConnectionTestResult.failure("Test error")
        XCTAssertFalse(result.isSuccess)
        XCTAssertEqual(result.message, "Test error")
    }

    /// Test ConnectionTestResult Equatable
    func testConnectionTestResult_equatable() {
        XCTAssertEqual(ConnectionTestResult.success, ConnectionTestResult.success)
        XCTAssertEqual(ConnectionTestResult.failure("a"), ConnectionTestResult.failure("a"))
        XCTAssertNotEqual(ConnectionTestResult.success, ConnectionTestResult.failure("x"))
    }

    // MARK: - SettingsError Tests

    /// Test SettingsError descriptions
    func testSettingsError_descriptions() {
        let formatError = SettingsError.invalidAPIKeyFormat
        XCTAssertEqual(formatError.errorDescription, "Invalid API key format")
    }

    // MARK: - SettingsStorageKey Tests

    /// Test SettingsStorageKey raw values
    func testSettingsStorageKeyRawValues() {
        XCTAssertEqual(SettingsStorageKey.defaultTemplateId.rawValue, "defaultTemplateId")
        XCTAssertEqual(SettingsStorageKey.preferredLanguage.rawValue, "preferredLanguage")
        XCTAssertEqual(SettingsStorageKey.streamingAnimationEnabled.rawValue, "streamingAnimationEnabled")
        XCTAssertEqual(SettingsStorageKey.showInsertConfirmation.rawValue, "showInsertConfirmation")
        XCTAssertEqual(SettingsStorageKey.autoCopyToClipboard.rawValue, "autoCopyToClipboard")
        XCTAssertEqual(SettingsStorageKey.hwpxDirectEditingEnabled.rawValue, "hwpxDirectEditingEnabled")
        XCTAssertEqual(SettingsStorageKey.hwpxMCPCommand.rawValue, "hwpxMCPCommand")
        XCTAssertEqual(SettingsStorageKey.hwpxMCPArguments.rawValue, "hwpxMCPArguments")
        XCTAssertEqual(SettingsStorageKey.hwpxMCPRequestTimeoutSeconds.rawValue, "hwpxMCPRequestTimeoutSeconds")
        XCTAssertEqual(SettingsStorageKey.hwpxMCPDocumentPathHint.rawValue, "hwpxMCPDocumentPathHint")
        XCTAssertEqual(SettingsStorageKey.hwpxMCPDocumentSearchRoots.rawValue, "hwpxMCPDocumentSearchRoots")
        XCTAssertEqual(SettingsStorageKey.recentReferenceFocusQueries.rawValue, "recentReferenceFocusQueries")
        XCTAssertEqual(SettingsStorageKey.savedReferenceFocusPresets.rawValue, "savedReferenceFocusPresets")
        XCTAssertEqual(SettingsStorageKey.settingsWindowPosition.rawValue, "settingsWindowPosition")
    }
}
