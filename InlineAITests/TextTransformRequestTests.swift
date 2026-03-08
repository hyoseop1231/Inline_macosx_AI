import XCTest
import Foundation
@testable import InlineAI

final class TextTransformRequestTests: XCTestCase {

    func testInitializesWithRequiredProperties() {
        let request = TextTransformRequest(
            selectedText: "Hello World",
            promptTemplate: .rewrite,
            formatMode: .textOnly
        )
        XCTAssertEqual(request.selectedText, "Hello World")
        XCTAssertEqual(request.promptTemplate, .rewrite)
        XCTAssertEqual(request.formatMode, .textOnly)
    }

    func testIncludesCustomPrompt() {
        let request = TextTransformRequest(
            selectedText: "Hello",
            promptTemplate: .custom("Make it formal"),
            formatMode: .textOnly
        )
        if case .custom(let prompt) = request.promptTemplate {
            XCTAssertEqual(prompt, "Make it formal")
        } else {
            XCTFail("Expected custom prompt template")
        }
    }

    func testSendableConformance() {
        let request: any Sendable = TextTransformRequest(
            selectedText: "Hello",
            promptTemplate: .rewrite,
            formatMode: .textOnly
        )
        XCTAssertTrue(request is TextTransformRequest)
    }

    func testDefaultMaxTokens() {
        let request = TextTransformRequest(
            selectedText: "Hello",
            promptTemplate: .rewrite,
            formatMode: .textOnly
        )
        XCTAssertEqual(request.maxTokens, 4096)
    }

    func testCustomMaxTokens() {
        let request = TextTransformRequest(
            selectedText: "Hello",
            promptTemplate: .rewrite,
            formatMode: .textOnly,
            maxTokens: 1024
        )
        XCTAssertEqual(request.maxTokens, 1024)
    }
}
