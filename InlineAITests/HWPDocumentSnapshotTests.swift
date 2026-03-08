import XCTest
@testable import InlineAI

final class HWPDocumentSnapshotTests: XCTestCase {
    func testPlainTextSkipsEmptyBlocksAndPreservesOrder() {
        let snapshot = HWPDocumentSnapshot(
            documentPath: "/tmp/report.hwpx",
            documentTitle: "report",
            scannedAt: Date(timeIntervalSince1970: 1),
            blocks: [
                HWPDocumentBlock(
                    id: "heading-1",
                    kind: .heading,
                    text: "Overview",
                    headingPath: [],
                    anchor: HWPDocumentAnchor(blockIndex: 0),
                    parentID: nil,
                    order: 0,
                    metadata: [:]
                ),
                HWPDocumentBlock(
                    id: "paragraph-1",
                    kind: .paragraph,
                    text: "  First paragraph.  ",
                    headingPath: ["Overview"],
                    anchor: HWPDocumentAnchor(blockIndex: 1),
                    parentID: "heading-1",
                    order: 1,
                    metadata: [:]
                ),
                HWPDocumentBlock(
                    id: "paragraph-2",
                    kind: .paragraph,
                    text: "   ",
                    headingPath: ["Overview"],
                    anchor: HWPDocumentAnchor(blockIndex: 2),
                    parentID: "heading-1",
                    order: 2,
                    metadata: [:]
                ),
            ]
        )

        XCTAssertEqual(snapshot.plainText, "Overview\n\nFirst paragraph.")
    }

    func testContextWindowReturnsRequestedRadius() {
        let snapshot = HWPDocumentSnapshot(
            documentPath: "/tmp/report.hwpx",
            documentTitle: "report",
            scannedAt: Date(timeIntervalSince1970: 1),
            blocks: [
                makeBlock(id: "block-0", order: 0, text: "Zero"),
                makeBlock(id: "block-1", order: 1, text: "One"),
                makeBlock(id: "block-2", order: 2, text: "Two"),
                makeBlock(id: "block-3", order: 3, text: "Three"),
            ]
        )

        let window = snapshot.contextWindow(around: "block-2", radius: 1)

        XCTAssertEqual(window.map(\.id), ["block-1", "block-2", "block-3"])
    }

    func testFirstBlockContainingMatchesCaseInsensitiveText() {
        let snapshot = HWPDocumentSnapshot(
            documentPath: "/tmp/report.hwpx",
            documentTitle: "report",
            scannedAt: Date(timeIntervalSince1970: 1),
            blocks: [
                makeBlock(id: "block-0", order: 0, text: "Alpha"),
                makeBlock(id: "block-1", order: 1, text: "Target paragraph"),
            ]
        )

        XCTAssertEqual(snapshot.firstBlock(containing: "target")?.id, "block-1")
    }

    private func makeBlock(id: String, order: Int, text: String) -> HWPDocumentBlock {
        HWPDocumentBlock(
            id: id,
            kind: .paragraph,
            text: text,
            headingPath: [],
            anchor: HWPDocumentAnchor(blockIndex: order),
            parentID: nil,
            order: order,
            metadata: [:]
        )
    }
}
