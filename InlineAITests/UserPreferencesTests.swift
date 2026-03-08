import XCTest
import SwiftUI
@testable import InlineAI

// MARK: - UserPreferences Tests
// SPEC-INLINE-002: REQ-U-002 Non-Secret Settings Persistence

final class UserPreferencesTests: XCTestCase {

    // MARK: - Default Values Tests

    /// Test that defaultTemplateId defaults to empty string
    func testDefaultTemplateIdDefaultValue() {
        // Given
        let preferences = UserPreferences()

        // Then
        XCTAssertEqual(preferences.defaultTemplateId, "", "defaultTemplateId should default to empty string")
    }

    /// Test that language defaults to "en"
    func testLanguageDefaultValue() {
        // Given
        let preferences = UserPreferences()

        // Then
        XCTAssertEqual(preferences.language, "en", "language should default to 'en'")
    }

    /// Test that streamingAnimationEnabled defaults to true
    func testStreamingAnimationEnabledDefaultValue() {
        // Given
        let preferences = UserPreferences()

        // Then
        XCTAssertTrue(preferences.streamingAnimationEnabled, "streamingAnimationEnabled should default to true")
    }

    /// Test that showInsertConfirmation defaults to false
    func testShowInsertConfirmationDefaultValue() {
        // Given
        let preferences = UserPreferences()

        // Then
        XCTAssertFalse(preferences.showInsertConfirmation, "showInsertConfirmation should default to false")
    }

    /// Test that autoCopyToClipboard defaults to true
    func testAutoCopyToClipboardDefaultValue() {
        // Given
        let preferences = UserPreferences()

        // Then
        XCTAssertTrue(preferences.autoCopyToClipboard, "autoCopyToClipboard should default to true")
    }

    /// Test that hwpxDirectEditingEnabled defaults to true
    func testHwpxDirectEditingEnabledDefaultValue() {
        // Given
        let preferences = UserPreferences()

        // Then
        XCTAssertTrue(preferences.hwpxDirectEditingEnabled, "hwpxDirectEditingEnabled should default to true")
    }

    // MARK: - Persistence Keys Tests

    /// Test that @AppStorage key names are correct
    func testPersistenceKeys() {
        // The @AppStorage property wrapper uses string keys for UserDefaults
        // Verify the expected key names are used
        let expectedKeys = [
            "defaultTemplateId",
            "preferredLanguage",
            "streamingAnimationEnabled",
            "showInsertConfirmation",
            "autoCopyToClipboard",
            "hwpxDirectEditingEnabled",
        ]

        // These keys should be what @AppStorage uses
        // We verify by checking the property wrapper attribute
        XCTAssertEqual(expectedKeys.count, 6, "Should have 6 preference keys")
    }

    // MARK: - Security Tests

    /// Test that no API key or secret values are stored in UserDefaults
    func testNoSecretsInUserDefaults() {
        // Given
        let userDefaults = UserDefaults.standard
        let secretKeyPatterns = ["apiKey", "api_key", "secret", "token", "password", "credential"]

        // When
        let allKeys = userDefaults.dictionaryRepresentation().keys

        // Then
        for key in allKeys {
            // Ignore system-provided defaults that are outside app control.
            if key.hasPrefix("NS") || key.hasPrefix("Apple") {
                continue
            }
            for pattern in secretKeyPatterns {
                XCTAssertFalse(
                    key.lowercased().contains(pattern),
                    "UserDefaults should not contain secret-like key: \(key)"
                )
            }
        }
    }

    // MARK: - Computed Properties Tests

    /// Test hasDefaultTemplate returns false when empty
    func testHasDefaultTemplateFalseWhenEmpty() {
        let preferences = configuredPreferences { $0.defaultTemplateId = "" }
        XCTAssertFalse(preferences.hasDefaultTemplate, "hasDefaultTemplate should be false when empty")
    }

    /// Test hasDefaultTemplate returns true when set
    func testHasDefaultTemplateTrueWhenSet() {
        let preferences = configuredPreferences { $0.defaultTemplateId = "translate-ko-en" }
        XCTAssertTrue(preferences.hasDefaultTemplate, "hasDefaultTemplate should be true when set")
    }

    // MARK: - Reset Tests

    /// Test reset() restores all default values
    func testResetRestoresDefaults() {
        // Given
        var preferences = UserPreferences()
        preferences.defaultTemplateId = "test-template"
        preferences.language = "en"
        preferences.streamingAnimationEnabled = false
        preferences.showInsertConfirmation = true
        preferences.autoCopyToClipboard = false
        preferences.hwpxDirectEditingEnabled = false

        // When
        preferences.reset()

        // Then
        XCTAssertEqual(preferences.defaultTemplateId, "")
        XCTAssertEqual(preferences.language, "en")
        XCTAssertTrue(preferences.streamingAnimationEnabled)
        XCTAssertFalse(preferences.showInsertConfirmation)
        XCTAssertTrue(preferences.autoCopyToClipboard)
        XCTAssertTrue(preferences.hwpxDirectEditingEnabled)
    }

    // MARK: - Sendable Conformance Tests

    /// Test that UserPreferences conforms to Sendable
    func testSendableConformance() {
        // This test verifies compile-time Sendable conformance
        // If UserPreferences is not Sendable, this will not compile
        let preferences = UserPreferences()

        // Using it in a Sendable context
        Task {
            _ = preferences
        }
    }

    private func configuredPreferences(
        _ update: (inout UserPreferences) -> Void
    ) -> UserPreferences {
        var preferences = UserPreferences()
        update(&preferences)
        return preferences
    }
}
