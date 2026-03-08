import Foundation

// @MX:NOTE: TextTransformResult holds AI-generated transformed text with metadata
// REQ-E-006, REQ-E-007: Accumulates streaming response into final result
struct TextTransformResult: Sendable {
    let transformedText: String
    let originalText: String
    let promptTemplate: PromptTemplate
    let inputTokens: Int?
    let outputTokens: Int?

    init(
        transformedText: String,
        originalText: String,
        promptTemplate: PromptTemplate,
        inputTokens: Int? = nil,
        outputTokens: Int? = nil
    ) {
        self.transformedText = transformedText
        self.originalText = originalText
        self.promptTemplate = promptTemplate
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
    }
}
