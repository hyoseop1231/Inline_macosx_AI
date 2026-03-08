import XCTest
@testable import InlineAI

final class FormatModeTests: XCTestCase {

    func testTextOnlyCase() {
        let mode = FormatMode.textOnly
        XCTAssertEqual(mode, .textOnly)
    }

    func testRichTextCase() {
        let mode = FormatMode.richText
        XCTAssertEqual(mode, .richText)
    }

    func testHwpxDirectCase() {
        let mode = FormatMode.hwpxDirect
        XCTAssertEqual(mode, .hwpxDirect)
    }

    func testDefaultIsTextOnly() {
        let mode = FormatMode.default
        XCTAssertEqual(mode, .textOnly)
    }

    func testSendableConformance() {
        let mode: any Sendable = FormatMode.textOnly
        XCTAssertTrue(mode is FormatMode)
    }

    func testCodableConformance() throws {
        let original = FormatMode.richText
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(FormatMode.self, from: data)
        XCTAssertEqual(original, decoded)
    }
}
