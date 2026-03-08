import Foundation

// @MX:NOTE: PromptTemplate defines predefined AI transformation prompts
// REQ-E-005: At least 6 predefined prompt templates
enum PromptTemplate: Sendable, Equatable {
    case rewrite
    case translateKoToEn
    case translateEnToKo
    case summarize
    case expand
    case fixGrammar
    case custom(String)

    var systemPrompt: String {
        switch self {
        case .rewrite:
            return "Rewrite the following text to improve clarity, flow, and readability while preserving the original meaning. Output only the rewritten text without any explanation."
        case .translateKoToEn:
            return "Translate the following Korean text into natural, fluent English. Output only the translated text without any explanation."
        case .translateEnToKo:
            return "Translate the following English text into natural, fluent Korean. Output only the translated text without any explanation."
        case .summarize:
            return "Summarize the following text concisely while capturing all key points. Output only the summary without any explanation."
        case .expand:
            return "Expand the following text with more detail, examples, and depth while maintaining the original tone and intent. Output only the expanded text without any explanation."
        case .fixGrammar:
            return "Fix all grammar, spelling, and punctuation errors in the following text. Output only the corrected text without any explanation."
        case .custom(let prompt):
            return "\(prompt)\n\nOutput only the result without any explanation."
        }
    }

    var displayName: String {
        switch self {
        case .rewrite:
            return "Rewrite"
        case .translateKoToEn:
            return "Translate KO > EN"
        case .translateEnToKo:
            return "Translate EN > KO"
        case .summarize:
            return "Summarize"
        case .expand:
            return "Expand"
        case .fixGrammar:
            return "Fix Grammar"
        case .custom:
            return "Custom"
        }
    }

    // REQ-E-005: AC-E005-1 - at least 6 predefined templates
    static let allPredefined: [PromptTemplate] = [
        .rewrite,
        .translateKoToEn,
        .translateEnToKo,
        .summarize,
        .expand,
        .fixGrammar,
    ]

    // MARK: - Template ID Support

    /// Unique identifier for this template
    /// Used for preference storage and template selection
    var id: String {
        switch self {
        case .rewrite:
            return "rewrite"
        case .translateKoToEn:
            return "translate-ko-en"
        case .translateEnToKo:
            return "translate-en-ko"
        case .summarize:
            return "summarize"
        case .expand:
            return "expand"
        case .fixGrammar:
            return "fix-grammar"
        case .custom:
            return "custom"
        }
    }

    /// Resolve a template from its ID
    /// Returns nil if the ID doesn't match any predefined template
    static func fromId(_ id: String) -> PromptTemplate? {
        allPredefined.first { $0.id == id }
    }
}
