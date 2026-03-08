import XCTest
@testable import InlineAI

// MARK: - Settings Keychain Integration Tests
// SPEC-INLINE-002: REQ-E-002 API Key Input and Validation
// Integration: SettingsViewModel + KeychainServicing (MockKeychainStore for isolation)

@MainActor
final class SettingsKeychainIntegrationTests: XCTestCase {

    private var mockKeychain: MockKeychainServicing!
    private var viewModel: SettingsViewModel!

    override func setUp() async throws {
        try await super.setUp()
        mockKeychain = MockKeychainServicing()
        viewModel = SettingsViewModel(
            keychainService: mockKeychain,
            connectionTester: { _ in .success }
        )
    }

    override func tearDown() async throws {
        try? await mockKeychain.deleteAPIKey()
        viewModel = nil
        mockKeychain = nil
        try await super.tearDown()
    }

    // MARK: - Save and Load Cycle Tests

    /// Test full save-load-mask cycle via SettingsViewModel
    func testSaveAndLoadAPIKeyCycle() async throws {
        // Given
        let testKey = "sk-ant-test-integration-key-12345678"

        // When -- save via settings
        try await viewModel.saveAPIKey(testKey)

        // Then -- retrieve from keychain
        let loadedKey = try await mockKeychain.retrieveAPIKey()
        XCTAssertEqual(loadedKey, testKey)
    }

    /// Test masked key shows last 4 chars after save
    func testMaskedKeyAfterSave() async throws {
        // Given
        let testKey = "sk-ant-api03-abcdefghijklmnopqrstuvwxyz"

        // When
        try await viewModel.saveAPIKey(testKey)
        let masked = await viewModel.apiKeyMasked

        // Then
        XCTAssertTrue(masked.hasPrefix("****"), "Key should be masked with asterisks")
        XCTAssertTrue(masked.contains("..."), "Key should contain ellipsis")
        XCTAssertTrue(masked.hasSuffix("wxyz"), "Last 4 characters should be visible")
        XCTAssertFalse(masked.contains(testKey), "Full key should not be visible")
    }

    /// Test masked key shows "Not configured" when no key exists
    func testMaskedKeyNotConfiguredWhenEmpty() async throws {
        // Given -- ensure no key
        try? await mockKeychain.deleteAPIKey()

        // When
        let newVM = SettingsViewModel(
            keychainService: mockKeychain,
            connectionTester: { _ in .success }
        )
        let masked = await newVM.apiKeyMasked

        // Then
        XCTAssertEqual(masked, "Not configured")
    }

    // MARK: - Update Cycle Tests

    /// Test updating API key replaces old key
    func testUpdatingAPIKeyReplacesOld() async throws {
        // Given
        let oldKey = "sk-ant-old-key-1234567890123456789"
        let newKey = "sk-ant-new-key-9876543210987654321"

        // When
        try await viewModel.saveAPIKey(oldKey)
        try await viewModel.saveAPIKey(newKey)

        // Then
        let loadedKey = try await mockKeychain.retrieveAPIKey()
        XCTAssertEqual(loadedKey, newKey)
        XCTAssertNotEqual(loadedKey, oldKey)
    }

    // MARK: - Delete Cycle Tests

    /// Test deleting API key clears from keychain
    func testDeletingAPIKeyClears() async throws {
        // Given
        let testKey = "sk-ant-test-delete-key-1234567890"
        try await viewModel.saveAPIKey(testKey)
        let beforeDelete = try await mockKeychain.retrieveAPIKey()
        XCTAssertNotNil(beforeDelete)

        // When
        try await viewModel.deleteAPIKey()

        // Then
        let afterDelete = try await mockKeychain.retrieveAPIKey()
        XCTAssertNil(afterDelete, "Key should be deleted")
    }

    /// Test masked key shows "Not configured" after delete
    func testMaskedKeyNotConfiguredAfterDelete() async throws {
        // Given
        try await viewModel.saveAPIKey("sk-ant-api03-delete-me-12345678901234567890")

        // When
        try await viewModel.deleteAPIKey()
        let masked = await viewModel.apiKeyMasked

        // Then
        XCTAssertEqual(masked, "Not configured")
    }

    // MARK: - Validation Integration Tests

    /// Test invalid key is not saved to keychain
    func testInvalidKeyIsNotSaved() async throws {
        // Given -- save a valid key first
        let validKey = "sk-ant-api03-valid-key-12345678901234567890"
        try await viewModel.saveAPIKey(validKey)

        // When -- try to save invalid key (should throw)
        let invalidKey = "invalid-key-format"
        do {
            try await viewModel.saveAPIKey(invalidKey)
            XCTFail("Should throw for invalid key")
        } catch {
            // Expected
        }

        // Then -- original valid key should still be in keychain
        let keyAfterAttempt = try await mockKeychain.retrieveAPIKey()
        XCTAssertEqual(keyAfterAttempt, validKey, "Valid key should not be overwritten by invalid save")
    }

    /// Test validation error is set for invalid key
    func testValidationErrorSetForInvalidKey() async throws {
        // Given
        let invalidKey = "bad-key"

        // When
        do {
            try await viewModel.saveAPIKey(invalidKey)
        } catch {
            // Expected
        }

        // Then
        XCTAssertNotNil(viewModel.apiKeyValidationError)
    }

    // MARK: - hasAPIKey Integration Tests

    /// Test hasAPIKey returns true after save
    func testHasAPIKeyAfterSave() async throws {
        // Given
        try await viewModel.saveAPIKey("sk-ant-api03-valid-key-12345678901234567890")

        // When
        let hasKey = await viewModel.hasAPIKey

        // Then
        XCTAssertTrue(hasKey)
    }

    /// Test hasAPIKey returns false after delete
    func testHasAPIKeyAfterDelete() async throws {
        // Given
        try await viewModel.saveAPIKey("sk-ant-api03-valid-key-12345678901234567890")
        try await viewModel.deleteAPIKey()

        // When
        let hasKey = await viewModel.hasAPIKey

        // Then
        XCTAssertFalse(hasKey)
    }

    // MARK: - Preferences Independence Tests

    /// Test preferences persist independently of API key changes
    func testPreferencesPersistIndependentlyOfAPIKey() async throws {
        // Given
        viewModel.defaultTemplateId = "translate-ko-en"
        viewModel.preferredLanguage = .japanese
        viewModel.streamingAnimationEnabled = false
        viewModel.showInsertConfirmation = true
        viewModel.autoCopyToClipboard = false

        // When -- save API key (should not affect preferences)
        try await viewModel.saveAPIKey("sk-ant-api03-test-key-12345678901234567890")

        // Then -- preferences should still be set
        XCTAssertEqual(viewModel.defaultTemplateId, "translate-ko-en")
        XCTAssertEqual(viewModel.preferredLanguage, .japanese)
        XCTAssertFalse(viewModel.streamingAnimationEnabled)
        XCTAssertTrue(viewModel.showInsertConfirmation)
        XCTAssertFalse(viewModel.autoCopyToClipboard)
    }

    // MARK: - API Key Not in UserDefaults Tests

    /// Test API key is never stored in UserDefaults
    func testAPIKeyNeverInUserDefaults() async throws {
        // Given
        let testKey = "sk-ant-test-key-for-userdefaults-check-1234567890"
        try await viewModel.saveAPIKey(testKey)

        // When
        let userDefaults = UserDefaults.standard
        let allKeys = userDefaults.dictionaryRepresentation().keys

        // Then
        for key in allKeys {
            let value = userDefaults.object(forKey: key)
            if let stringValue = value as? String {
                XCTAssertFalse(
                    stringValue.contains("sk-ant-"),
                    "UserDefaults should not contain API key data in key: \(key)"
                )
            }
        }
    }

    // MARK: - Connection Test Integration Tests

    /// Test connection test with valid key
    func testConnectionTestWithValidKey() async throws {
        // Given
        try await viewModel.saveAPIKey("sk-ant-api03-valid-key-12345678901234567890")

        // When
        let result = await viewModel.testConnection()

        // Then
        XCTAssertFalse(viewModel.isTestingConnection, "Should not be testing after completion")
        // Result depends on mock behavior -- with mock keychain, the stub returns success
        XCTAssertNotNil(result)
    }

    /// Test connection test with no key
    func testConnectionTestWithNoKey() async throws {
        // Given -- no key stored

        // When
        let result = await viewModel.testConnection()

        // Then
        XCTAssertFalse(result.isSuccess, "Should fail with no API key")
        XCTAssertTrue(result.message.contains("No API key"))
    }

    // MARK: - apiKeySaveSuccess State Tests

    /// Test save success flag is set after valid save
    func testSaveSuccessFlagSetAfterSave() async throws {
        // Given
        XCTAssertFalse(viewModel.apiKeySaveSuccess)

        // When
        try await viewModel.saveAPIKey("sk-ant-api03-valid-key-12345678901234567890")

        // Then
        XCTAssertTrue(viewModel.apiKeySaveSuccess, "Save success flag should be set")
    }
}
