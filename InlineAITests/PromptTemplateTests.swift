import XCTest
@testable import InlineAI

final class PromptTemplateTests: XCTestCase {

    func testRewriteCase() {
        let template = PromptTemplate.rewrite
        XCTAssertEqual(template, .rewrite)
    }

    func testTranslateKoToEnCase() {
        let template = PromptTemplate.translateKoToEn
        XCTAssertEqual(template, .translateKoToEn)
    }

    func testTranslateEnToKoCase() {
        let template = PromptTemplate.translateEnToKo
        XCTAssertEqual(template, .translateEnToKo)
    }

    func testSummarizeCase() {
        let template = PromptTemplate.summarize
        XCTAssertEqual(template, .summarize)
    }

    func testExpandCase() {
        let template = PromptTemplate.expand
        XCTAssertEqual(template, .expand)
    }

    func testFixGrammarCase() {
        let template = PromptTemplate.fixGrammar
        XCTAssertEqual(template, .fixGrammar)
    }

    func testCustomCase() {
        let template = PromptTemplate.custom("Make it formal")
        if case .custom(let prompt) = template {
            XCTAssertEqual(prompt, "Make it formal")
        } else {
            XCTFail("Expected custom prompt template")
        }
    }

    func testSystemPromptForRewrite() {
        let prompt = PromptTemplate.rewrite.systemPrompt
        XCTAssertFalse(prompt.isEmpty)
        XCTAssertTrue(prompt.contains("rewrite") || prompt.contains("Rewrite"))
    }

    func testSystemPromptForTranslateKoToEn() {
        let prompt = PromptTemplate.translateKoToEn.systemPrompt
        XCTAssertFalse(prompt.isEmpty)
        XCTAssertTrue(prompt.contains("Korean") || prompt.contains("English"))
    }

    func testSystemPromptForSummarize() {
        let prompt = PromptTemplate.summarize.systemPrompt
        XCTAssertFalse(prompt.isEmpty)
    }

    func testSystemPromptForCustom() {
        let prompt = PromptTemplate.custom("Be concise").systemPrompt
        XCTAssertTrue(prompt.contains("Be concise"))
    }

    func testDisplayNameReturnsName() {
        XCTAssertFalse(PromptTemplate.rewrite.displayName.isEmpty)
        XCTAssertFalse(PromptTemplate.translateKoToEn.displayName.isEmpty)
        XCTAssertFalse(PromptTemplate.summarize.displayName.isEmpty)
        XCTAssertFalse(PromptTemplate.expand.displayName.isEmpty)
        XCTAssertFalse(PromptTemplate.fixGrammar.displayName.isEmpty)
        XCTAssertFalse(PromptTemplate.custom("test").displayName.isEmpty)
    }

    func testAllPredefinedHasMinimumCount() {
        let templates = PromptTemplate.allPredefined
        XCTAssertGreaterThanOrEqual(templates.count, 6)
    }

    func testSendableConformance() {
        let template: any Sendable = PromptTemplate.rewrite
        XCTAssertTrue(template is PromptTemplate)
    }
}
