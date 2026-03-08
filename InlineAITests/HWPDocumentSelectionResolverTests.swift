import XCTest
@testable import InlineAI

final class HWPDocumentSelectionResolverTests: XCTestCase {
    func testResolveRangeReturnsContiguousBlocks() throws {
        let index = makeSnapshot().makeIndex()
        let resolver = HWPDocumentSelectionResolver(index: index)

        let resolved = try XCTUnwrap(
            resolver.resolve(
                reference: HWPDocumentSelectionReference(
                    range: HWPDocumentAnchorRange(
                        start: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 1),
                        end: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 2)
                    ),
                    contextRadius: 1
                )
            )
        )

        XCTAssertEqual(resolved.matchSource, .anchorRange)
        XCTAssertEqual(resolved.primaryBlock.id, "paragraph-2")
        XCTAssertEqual(resolved.matchedBlocks.map(\.id), ["paragraph-2", "paragraph-2b"])
    }

    func testResolveTextSearchFallsBackFromPreferredSectionPathToGlobalSearch() throws {
        let index = makeSnapshot().makeIndex()
        let resolver = HWPDocumentSelectionResolver(index: index)

        let resolved = try XCTUnwrap(
            resolver.resolve(
                reference: HWPDocumentSelectionReference(
                    selectedText: "Overview paragraph.",
                    preferredSectionPath: ["Results"],
                    contextRadius: 1
                )
            )
        )

        XCTAssertEqual(resolved.matchSource, .textSearch)
        XCTAssertEqual(resolved.primaryBlock.id, "paragraph-1")
    }

    func testResolveTextSearchCanMatchAcrossTwoAdjacentBlocks() throws {
        let index = makeSnapshot().makeIndex()
        let resolver = HWPDocumentSelectionResolver(index: index)

        let resolved = try XCTUnwrap(
            resolver.resolve(
                reference: HWPDocumentSelectionReference(
                    selectedText: "Part A.\n\nPart B.",
                    preferredSectionPath: ["Results"],
                    contextRadius: 1
                )
            )
        )

        XCTAssertEqual(resolved.matchSource, .textSearch)
        XCTAssertEqual(resolved.matchedBlocks.map(\.id), ["paragraph-2", "paragraph-2b"])
    }

    func testPlanReplaceSelectionUsesResolvedBlockRange() throws {
        let index = makeSnapshot().makeIndex()
        let resolver = HWPDocumentSelectionResolver(index: index)
        let planner = HWPDocumentEditPlanner(index: index)
        let resolved = try XCTUnwrap(
            resolver.resolve(
                reference: HWPDocumentSelectionReference(
                    range: HWPDocumentAnchorRange(
                        start: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 1),
                        end: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 2)
                    ),
                    contextRadius: 1
                )
            )
        )

        let plan = try XCTUnwrap(
            planner.plan(intent: .replaceSelection, resolvedSelection: resolved)
        )

        XCTAssertEqual(plan.operation, .replaceBlocks)
        XCTAssertEqual(plan.anchorBlockID, "paragraph-2")
        XCTAssertEqual(plan.targetBlockIDs, ["paragraph-2", "paragraph-2b"])
        XCTAssertEqual(plan.originalText, "Part A.\n\nPart B.")
    }

    func testPlanAppendToSectionAnchorsAfterLastBlockInSection() throws {
        let index = makeSnapshot().makeIndex()
        let resolver = HWPDocumentSelectionResolver(index: index)
        let planner = HWPDocumentEditPlanner(index: index)
        let resolved = try XCTUnwrap(
            resolver.resolve(
                reference: HWPDocumentSelectionReference(
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 1),
                    contextRadius: 1
                )
            )
        )

        let plan = try XCTUnwrap(
            planner.plan(intent: .appendToSection, resolvedSelection: resolved)
        )

        XCTAssertEqual(plan.operation, .appendAfterBlock)
        XCTAssertEqual(plan.sectionPath, ["Results"])
        XCTAssertEqual(plan.anchorBlockID, "paragraph-3")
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
                    text: "Part A.",
                    headingPath: ["Results"],
                    order: 3,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 1, blockIndex: 3)
                ),
                makeBlock(
                    id: "paragraph-2b",
                    kind: .paragraph,
                    text: "Part B.",
                    headingPath: ["Results"],
                    order: 4,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 2, blockIndex: 4)
                ),
                makeBlock(
                    id: "heading-2-1",
                    kind: .heading,
                    text: "Details",
                    headingPath: ["Results"],
                    order: 5,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 3, blockIndex: 5)
                ),
                makeBlock(
                    id: "paragraph-3",
                    kind: .paragraph,
                    text: "Nested paragraph.",
                    headingPath: ["Results", "Details"],
                    order: 6,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 4, blockIndex: 6)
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
