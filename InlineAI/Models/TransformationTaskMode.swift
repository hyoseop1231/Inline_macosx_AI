import Foundation

// @MX:NOTE: TransformationTaskMode captures the user's high-level editing intent
// @MX:REASON: Popup UX, history labels, and future reference-aware flows all need a stable task abstraction

enum TransformationTaskMode: String, Sendable, Equatable, CaseIterable, Codable, Identifiable {
    case rewrite
    case translate
    case summarize
    case expand
    case polish
    case referenceAwareRewrite

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rewrite:
            return "Rewrite"
        case .translate:
            return "Translate"
        case .summarize:
            return "Summarize"
        case .expand:
            return "Expand"
        case .polish:
            return "Polish"
        case .referenceAwareRewrite:
            return "Reference Aware"
        }
    }

    var subtitle: String {
        switch self {
        case .rewrite:
            return "Improve clarity while preserving meaning."
        case .translate:
            return "Change the language without extra commentary."
        case .summarize:
            return "Condense the text to the key points."
        case .expand:
            return "Develop the idea with more detail."
        case .polish:
            return "Tighten grammar, tone, and surface quality."
        case .referenceAwareRewrite:
            return "Rewrite with the active document context in mind."
        }
    }

    var defaultTemplate: PromptTemplate {
        switch self {
        case .rewrite, .referenceAwareRewrite:
            return .rewrite
        case .translate:
            return .translateKoToEn
        case .summarize:
            return .summarize
        case .expand:
            return .expand
        case .polish:
            return .fixGrammar
        }
    }

    var requiresReferenceContext: Bool {
        self == .referenceAwareRewrite
    }

    static func infer(
        from template: PromptTemplate,
        hasReferences: Bool
    ) -> TransformationTaskMode {
        switch template {
        case .translateKoToEn, .translateEnToKo:
            return .translate
        case .summarize:
            return .summarize
        case .expand:
            return .expand
        case .fixGrammar:
            return .polish
        case .rewrite:
            return hasReferences ? .referenceAwareRewrite : .rewrite
        case .custom:
            return hasReferences ? .referenceAwareRewrite : .rewrite
        }
    }
}
