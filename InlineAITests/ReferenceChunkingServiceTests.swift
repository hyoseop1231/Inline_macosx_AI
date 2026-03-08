import XCTest
@testable import InlineAI

final class ReferenceChunkingServiceTests: XCTestCase {
    func testChunkerSplitsParagraphsIntoMultipleChunks() {
        let service = ReferenceChunkingService()
        let text = [
            "Paragraph one contains the opening context and should stay grouped.",
            "Paragraph two adds supporting details and should likely fall into a second chunk when the maximum is small.",
            "Paragraph three closes the reference material."
        ].joined(separator: "\n\n")

        let chunks = service.makeChunks(
            from: text,
            title: "reference.txt",
            preferredSectionPath: ["Intro"],
            maxChunkLength: 90
        )

        XCTAssertGreaterThanOrEqual(chunks.count, 2)
        XCTAssertEqual(chunks.first?.sectionPath, ["Intro"])
        XCTAssertEqual(chunks.first?.order, 0)
    }

    func testChunkerPreservesSingleShortParagraphAsOneChunk() {
        let service = ReferenceChunkingService()
        let chunks = service.makeChunks(
            from: "Single short paragraph.",
            title: "reference.txt",
            preferredSectionPath: [],
            maxChunkLength: 200
        )

        XCTAssertEqual(chunks.count, 1)
        XCTAssertEqual(chunks.first?.text, "Single short paragraph.")
    }
}
