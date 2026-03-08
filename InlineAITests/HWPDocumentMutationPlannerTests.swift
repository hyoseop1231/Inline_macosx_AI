import XCTest
@testable import InlineAI

final class HWPDocumentMutationPlannerTests: XCTestCase {
    func testPlanInsertBeforeSplitsParagraphsAndKeepsOrder() throws {
        let planner = HWPDocumentMutationPlanner(snapshot: makeSnapshot())

        let mutationPlan = try XCTUnwrap(
            planner.plan(
                intent: .insertBefore,
                reference: HWPDocumentSelectionReference(
                    selectedText: "Target paragraph.",
                    preferredSectionPath: ["Results"]
                ),
                text: "First inserted.\n\nSecond inserted."
            )
        )

        XCTAssertEqual(
            mutationPlan.actions,
            [
                .insertParagraph(sectionIndex: 1, afterIndex: 1, text: "First inserted."),
                .insertParagraph(sectionIndex: 1, afterIndex: 2, text: "Second inserted."),
            ]
        )
    }

    func testPlanInsertAfterUsesAnchorParagraphIndex() throws {
        let planner = HWPDocumentMutationPlanner(snapshot: makeSnapshot())

        let mutationPlan = try XCTUnwrap(
            planner.plan(
                intent: .insertAfter,
                reference: HWPDocumentSelectionReference(
                    selectedText: "Target paragraph.",
                    preferredSectionPath: ["Results"]
                ),
                text: "Follow-up paragraph."
            )
        )

        XCTAssertEqual(
            mutationPlan.actions,
            [
                .insertParagraph(sectionIndex: 1, afterIndex: 2, text: "Follow-up paragraph."),
            ]
        )
    }

    func testPlanDeleteSelectionDeletesParagraphsInReverseOrder() throws {
        let planner = HWPDocumentMutationPlanner(snapshot: makeSnapshot())

        let mutationPlan = try XCTUnwrap(
            planner.plan(
                intent: .deleteSelection,
                reference: HWPDocumentSelectionReference(
                    selectedText: "Delete A.\n\nDelete B.",
                    preferredSectionPath: ["Results"]
                )
            )
        )

        XCTAssertEqual(
            mutationPlan.actions,
            [
                .deleteParagraph(sectionIndex: 1, paragraphIndex: 4),
                .deleteParagraph(sectionIndex: 1, paragraphIndex: 3),
            ]
        )
    }

    func testPlanAppendToSectionUsesLastBlockInSection() throws {
        let planner = HWPDocumentMutationPlanner(snapshot: makeSnapshot())

        let mutationPlan = try XCTUnwrap(
            planner.plan(
                intent: .appendToSection,
                reference: HWPDocumentSelectionReference(
                    preferredSectionPath: ["Results"]
                ),
                text: "Section appendix."
            )
        )

        XCTAssertEqual(
            mutationPlan.actions,
            [
                .insertParagraph(sectionIndex: 1, afterIndex: 4, text: "Section appendix."),
            ]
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
                    text: "Lead paragraph.",
                    headingPath: ["Results"],
                    order: 3,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 1, blockIndex: 3)
                ),
                makeBlock(
                    id: "paragraph-3",
                    kind: .paragraph,
                    text: "Target paragraph.",
                    headingPath: ["Results"],
                    order: 4,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 2, blockIndex: 4)
                ),
                makeBlock(
                    id: "paragraph-4",
                    kind: .paragraph,
                    text: "Delete A.",
                    headingPath: ["Results"],
                    order: 5,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 3, blockIndex: 5)
                ),
                makeBlock(
                    id: "paragraph-5",
                    kind: .paragraph,
                    text: "Delete B.",
                    headingPath: ["Results"],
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
