import Foundation

// @MX:NOTE: TextTransformRequest is the input model for AI transformation
// REQ-E-006: Carries selected text, prompt template, format mode to Claude API
struct TextTransformRequest: Sendable {
    let selectedText: String
    let promptTemplate: PromptTemplate
    let formatMode: FormatMode
    let maxTokens: Int

    init(
        selectedText: String,
        promptTemplate: PromptTemplate,
        formatMode: FormatMode,
        maxTokens: Int = 4096
    ) {
        self.selectedText = selectedText
        self.promptTemplate = promptTemplate
        self.formatMode = formatMode
        self.maxTokens = maxTokens
    }
}
