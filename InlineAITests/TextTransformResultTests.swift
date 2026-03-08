import XCTest
import Foundation
@testable import InlineAI

final class TextTransformResultTests: XCTestCase {

    func testInitializesWithTransformedText() {
        let result = TextTransformResult(
            transformedText: "Transformed output",
            originalText: "Original input",
            promptTemplate: .rewrite
        )
        XCTAssertEqual(result.transformedText, "Transformed output")
        XCTAssertEqual(result.originalText, "Original input")
        XCTAssertEqual(result.promptTemplate, .rewrite)
    }

    func testTracksTokenUsage() {
        let result = TextTransformResult(
            transformedText: "Output",
            originalText: "Input",
            promptTemplate: .summarize,
            inputTokens: 10,
            outputTokens: 20
        )
        XCTAssertEqual(result.inputTokens, 10)
        XCTAssertEqual(result.outputTokens, 20)
    }

    func testDefaultTokenUsageIsNil() {
        let result = TextTransformResult(
            transformedText: "Output",
            originalText: "Input",
            promptTemplate: .rewrite
        )
        XCTAssertNil(result.inputTokens)
        XCTAssertNil(result.outputTokens)
    }

    func testSendableConformance() {
        let result: any Sendable = TextTransformResult(
            transformedText: "Output",
            originalText: "Input",
            promptTemplate: .rewrite
        )
        XCTAssertTrue(result is TextTransformResult)
    }
}
