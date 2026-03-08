import Foundation
import SwiftUI

// @MX:NOTE: UserPreferences manages non-secret user settings via @AppStorage
// @MX:REASON: Only stores preferences like template IDs, language codes - never API keys or user content
// @MX:SPEC: SPEC-INLINE-002

/// Manages user preferences stored in UserDefaults
/// SECURITY: Only non-secret preferences are stored here.
/// API keys are handled by KeychainService.
struct UserPreferences: Sendable {
    // MARK: - AppStorage Keys

    /// User's default prompt template ID
    /// Empty string means no default selected
    @AppStorage("defaultTemplateId")
    var defaultTemplateId: String = ""

    /// Preferred language code (ISO 639-1)
    /// Default: "en" (English)
    @AppStorage("preferredLanguage")
    var language: String = "en"

    /// Enable streaming animation in popup
    /// Default: true
    @AppStorage("streamingAnimationEnabled")
    var streamingAnimationEnabled: Bool = true

    /// Show confirmation before inserting text
    /// Default: false
    @AppStorage("showInsertConfirmation")
    var showInsertConfirmation: Bool = false

    /// Auto-copy result to clipboard after transformation
    /// Default: true
    @AppStorage("autoCopyToClipboard")
    var autoCopyToClipboard: Bool = true

    /// Enable direct HWP/HWPX editing through MCP bridge when available.
    /// Default: true
    @AppStorage("hwpxDirectEditingEnabled")
    var hwpxDirectEditingEnabled: Bool = true

    // MARK: - Computed Properties

    /// Check if a default template is configured
    var hasDefaultTemplate: Bool {
        !defaultTemplateId.isEmpty
    }

    // MARK: - Initialization

    init() {}

    // MARK: - Methods

    /// Reset all preferences to default values
    mutating func reset() {
        defaultTemplateId = ""
        language = "en"
        streamingAnimationEnabled = true
        showInsertConfirmation = false
        autoCopyToClipboard = true
        hwpxDirectEditingEnabled = true
    }
}
