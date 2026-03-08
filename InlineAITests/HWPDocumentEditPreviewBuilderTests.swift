import XCTest
@testable import InlineAI

final class HWPDocumentEditPreviewBuilderTests: XCTestCase {
    func testPreviewIncludesSectionAnchorAndNeighbors() throws {
        let snapshot = makeSnapshot()
        let builder = HWPDocumentEditPreviewBuilder(snapshot: snapshot)

        let preview = try XCTUnwrap(
            builder.preview(
                intent: .insertAfter,
                reference: HWPDocumentSelectionReference(
                    selectedText: "Target paragraph.",
                    preferredSectionPath: ["Results"],
                    contextRadius: 1
                )
            )
        )

        XCTAssertEqual(preview.intent, .insertAfter)
        XCTAssertEqual(preview.operation, .insertAfterBlock)
        XCTAssertEqual(preview.matchSource, .textSearch)
        XCTAssertEqual(preview.sectionPath, ["Results"])
        XCTAssertEqual(preview.anchorText, "Target paragraph.")
        XCTAssertEqual(preview.previousText, "Lead paragraph.")
        XCTAssertEqual(preview.nextText, "Following paragraph.")
    }

    func testAppendPreviewAnchorsLastBlockInSection() throws {
        let snapshot = makeSnapshot()
        let builder = HWPDocumentEditPreviewBuilder(snapshot: snapshot)

        let preview = try XCTUnwrap(
            builder.preview(
                intent: .appendToSection,
                reference: HWPDocumentSelectionReference(
                    selectedText: "Target paragraph.",
                    preferredSectionPath: ["Results"],
                    contextRadius: 1
                )
            )
        )

        XCTAssertEqual(preview.operation, .appendAfterBlock)
        XCTAssertEqual(preview.anchorText, "Final paragraph.")
    }

    private func makeSnapshot() -> HWPDocumentSnapshot {
        HWPDocumentSnapshot(
            documentPath: "/tmp/results.hwpx",
            documentTitle: "results",
            scannedAt: Date(timeIntervalSince1970: 1),
            blocks: [
                makeBlock(
                    id: "heading-1",
                    kind: .heading,
                    text: "Results",
                    headingPath: [],
                    order: 0,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 0, blockIndex: 0)
                ),
                makeBlock(
                    id: "paragraph-1",
                    kind: .paragraph,
                    text: "Lead paragraph.",
                    headingPath: ["Results"],
                    order: 1,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 1, blockIndex: 1)
                ),
                makeBlock(
                    id: "paragraph-2",
                    kind: .paragraph,
                    text: "Target paragraph.",
                    headingPath: ["Results"],
                    order: 2,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 2, blockIndex: 2)
                ),
                makeBlock(
                    id: "paragraph-3",
                    kind: .paragraph,
                    text: "Following paragraph.",
                    headingPath: ["Results"],
                    order: 3,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 3, blockIndex: 3)
                ),
                makeBlock(
                    id: "paragraph-4",
                    kind: .paragraph,
                    text: "Final paragraph.",
                    headingPath: ["Results"],
                    order: 4,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 4, blockIndex: 4)
                ),
            ]
        )
    }

    private func makeBlock(
        id: String,
        kind: HWPDocumentBlockKind,
        text: String,
        headingPath: [String],
        order: Int,
        anchor: HWPDocumentAnchor
    ) -> HWPDocumentBlock {
        HWPDocumentBlock(
            id: id,
            kind: kind,
            text: text,
            headingPath: headingPath,
            anchor: anchor,
            parentID: nil,
            order: order,
            metadata: [:]
        )
    }
}
