import XCTest
@testable import InlineAI

final class HWPDocumentReplacementPlannerTests: XCTestCase {
    func testPlanReplaceSelectionUsesDirectParagraphUpdateForSingleMatchedBlock() throws {
        let planner = HWPDocumentReplacementPlanner(snapshot: makeSnapshot())

        let action = try XCTUnwrap(
            planner.planReplaceSelection(
                originalText: "Results paragraph."
            )
        )

        XCTAssertEqual(
            action,
            .updateParagraph(
                sectionIndex: 1,
                paragraphIndex: 1,
                runIndex: 0,
                oldText: "Results paragraph."
            )
        )
        XCTAssertTrue(action.shouldUseSearchTextPhase)
    }

    func testPlanReplaceSelectionUsesReplaceTextForMultiBlockSelection() throws {
        let planner = HWPDocumentReplacementPlanner(snapshot: makeSnapshot())

        let action = try XCTUnwrap(
            planner.planReplaceSelection(
                originalText: "Part A.\n\nPart B."
            )
        )

        XCTAssertEqual(action, .replaceText(oldText: "Part A.\n\nPart B."))
        XCTAssertFalse(action.shouldUseSearchTextPhase)
    }

    func testPlanReplaceSelectionFallsBackToNormalizedOriginalTextWhenNoMatchExists() throws {
        let planner = HWPDocumentReplacementPlanner(snapshot: makeSnapshot())

        let action = try XCTUnwrap(
            planner.planReplaceSelection(
                originalText: "  Missing text  "
            )
        )

        XCTAssertEqual(action, .replaceText(oldText: "Missing text"))
    }

    func testPlanReplaceSelectionCanPreferScopedSectionPath() throws {
        let planner = HWPDocumentReplacementPlanner(snapshot: makeSnapshotWithDuplicateParagraph())

        let action = try XCTUnwrap(
            planner.planReplaceSelection(
                originalText: "Duplicate paragraph.",
                preferredSectionPath: ["Results"]
            )
        )

        XCTAssertEqual(
            action,
            .updateParagraph(
                sectionIndex: 1,
                paragraphIndex: 1,
                runIndex: 0,
                oldText: "Duplicate paragraph."
            )
        )
    }

    func testPlanReplaceSelectionPreservesStylesForMultiRunParagraphs() throws {
        let planner = HWPDocumentReplacementPlanner(snapshot: makeSnapshotWithStyledParagraph())

        let action = try XCTUnwrap(
            planner.planReplaceSelection(
                originalText: "Styled paragraph."
            )
        )

        XCTAssertEqual(
            action,
            .updateParagraphPreservingStyles(
                sectionIndex: 0,
                paragraphIndex: 1,
                oldText: "Styled paragraph."
            )
        )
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
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 0, runIndex: 0, blockIndex: 0)
                ),
                makeBlock(
                    id: "paragraph-1",
                    kind: .paragraph,
                    text: "Overview paragraph.",
                    headingPath: ["Overview"],
                    order: 1,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 1, runIndex: 0, blockIndex: 1)
                ),
                makeBlock(
                    id: "heading-2",
                    kind: .heading,
                    text: "Results",
                    headingPath: [],
                    order: 2,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 0, runIndex: 0, blockIndex: 2)
                ),
                makeBlock(
                    id: "paragraph-2",
                    kind: .paragraph,
                    text: "Results paragraph.",
                    headingPath: ["Results"],
                    order: 3,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 1, runIndex: 0, blockIndex: 3)
                ),
                makeBlock(
                    id: "paragraph-2b",
                    kind: .paragraph,
                    text: "Part A.",
                    headingPath: ["Results"],
                    order: 4,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 2, runIndex: 0, blockIndex: 4)
                ),
                makeBlock(
                    id: "paragraph-2c",
                    kind: .paragraph,
                    text: "Part B.",
                    headingPath: ["Results"],
                    order: 5,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 3, runIndex: 0, blockIndex: 5)
                ),
            ]
        )
    }

    private func makeSnapshotWithDuplicateParagraph() -> HWPDocumentSnapshot {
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
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 0, runIndex: 0, blockIndex: 0)
                ),
                makeBlock(
                    id: "paragraph-1",
                    kind: .paragraph,
                    text: "Duplicate paragraph.",
                    headingPath: ["Overview"],
                    order: 1,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 1, runIndex: 0, blockIndex: 1)
                ),
                makeBlock(
                    id: "heading-2",
                    kind: .heading,
                    text: "Results",
                    headingPath: [],
                    order: 2,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 0, runIndex: 0, blockIndex: 2)
                ),
                makeBlock(
                    id: "paragraph-2",
                    kind: .paragraph,
                    text: "Duplicate paragraph.",
                    headingPath: ["Results"],
                    order: 3,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 1, runIndex: 0, blockIndex: 3)
                ),
            ]
        )
    }

    private func makeSnapshotWithStyledParagraph() -> HWPDocumentSnapshot {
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
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 0, runIndex: 0, blockIndex: 0)
                ),
                makeBlock(
                    id: "paragraph-1",
                    kind: .paragraph,
                    text: "Styled paragraph.",
                    headingPath: ["Overview"],
                    order: 1,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 1, runIndex: 0, blockIndex: 1),
                    metadata: ["run_count": "2"]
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
        anchor: HWPDocumentAnchor,
        metadata: [String: String] = [:]
    ) -> HWPDocumentBlock {
        HWPDocumentBlock(
            id: id,
            kind: kind,
            text: text,
            headingPath: headingPath,
            anchor: anchor,
            parentID: nil,
            order: order,
            metadata: metadata
        )
    }
}
