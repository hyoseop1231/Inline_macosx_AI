import XCTest
@testable import InlineAI

final class HWPDocumentIndexTests: XCTestCase {
    func testLocationTracksNeighborsAndAncestorHeadings() throws {
        let index = makeSnapshot().makeIndex()

        let location = try XCTUnwrap(index.location(of: "paragraph-3"))

        XCTAssertEqual(location.position, 5)
        XCTAssertEqual(location.previousBlockID, "heading-2-1")
        XCTAssertNil(location.nextBlockID)
        XCTAssertEqual(location.ancestorHeadingIDs, ["heading-2", "heading-2-1"])
        XCTAssertEqual(location.parentHeadingID, "heading-2-1")
        XCTAssertEqual(location.sectionPath, ["Results", "Details"])
    }

    func testBlocksMatchingAnchorSupportsPartialQueries() {
        let index = makeSnapshot().makeIndex()

        XCTAssertEqual(
            index.blocks(matching: HWPDocumentAnchor(sectionIndex: 1)).map(\.id),
            ["heading-2", "paragraph-2", "heading-2-1", "paragraph-3"]
        )
        XCTAssertEqual(
            index.block(matching: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 3))?.id,
            "paragraph-3"
        )
    }

    func testBlocksInSectionPathCanIncludeNestedOrDirectContents() {
        let index = makeSnapshot().makeIndex()

        XCTAssertEqual(
            index.blocks(inSectionPath: ["Results"], includeNested: false).map(\.id),
            ["heading-2", "paragraph-2", "heading-2-1"]
        )
        XCTAssertEqual(
            index.blocks(inSectionPath: ["Results"], includeNested: true).map(\.id),
            ["heading-2", "paragraph-2", "heading-2-1", "paragraph-3"]
        )
    }

    func testContextForAnchorReturnsSurroundingBlocksAndSectionPath() throws {
        let index = makeSnapshot().makeIndex()

        let context = try XCTUnwrap(
            index.context(
                for: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 3),
                radius: 1
            )
        )

        XCTAssertEqual(context.focusBlock.id, "paragraph-3")
        XCTAssertEqual(context.ancestorHeadings.map(\.id), ["heading-2", "heading-2-1"])
        XCTAssertEqual(context.previousBlocks.map(\.id), ["heading-2-1"])
        XCTAssertEqual(context.nextBlocks.map(\.id), [])
        XCTAssertEqual(context.sectionPath, ["Results", "Details"])
    }

    private func makeSnapshot() -> HWPDocumentSnapshot {
        HWPDocumentSnapshot(
            documentPath: "/tmp/report.hwpx",
            documentTitle: "report",
            scannedAt: Date(timeIntervalSince1970: 1),
            blocks: [
                makeBlock(
                    id: "heading-1",
                    kind: .heading,
                    text: "Overview",
                    headingPath: [],
                    order: 0,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 0, blockIndex: 0)
                ),
                makeBlock(
                    id: "paragraph-1",
                    kind: .paragraph,
                    text: "Overview paragraph.",
                    headingPath: ["Overview"],
                    order: 1,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 1, blockIndex: 1)
                ),
                makeBlock(
                    id: "heading-2",
                    kind: .heading,
                    text: "Results",
                    headingPath: [],
                    order: 2,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 0, blockIndex: 2)
                ),
                makeBlock(
                    id: "paragraph-2",
                    kind: .paragraph,
                    text: "Results paragraph.",
                    headingPath: ["Results"],
                    order: 3,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 1, blockIndex: 3)
                ),
                makeBlock(
                    id: "heading-2-1",
                    kind: .heading,
                    text: "Details",
                    headingPath: ["Results"],
                    order: 4,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 2, blockIndex: 4)
                ),
                makeBlock(
                    id: "paragraph-3",
                    kind: .paragraph,
                    text: "Nested paragraph.",
                    headingPath: ["Results", "Details"],
                    order: 5,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 3, blockIndex: 5)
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
