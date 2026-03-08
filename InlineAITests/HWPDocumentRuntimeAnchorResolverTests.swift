import XCTest
@testable import InlineAI

final class HWPDocumentRuntimeAnchorResolverTests: XCTestCase {
    func testResolveUsesRuntimeContextToDisambiguateDuplicateParagraphs() throws {
        let snapshot = makeSnapshot()
        let resolver = HWPDocumentRuntimeAnchorResolver(snapshot: snapshot)
        let selection = TextSelection(
            rawText: "Repeated paragraph.",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 1, windowTitle: "report.hwpx"),
            runtimeContext: TextSelectionRuntimeContext(
                utf16Range: TextSelectionRuntimeRange(location: 22, length: 19),
                leadingContext: "Alpha intro.\n\n",
                trailingContext: "\n\nUnique tail.",
                containerUTF16Length: 80
            )
        )

        let reference = try XCTUnwrap(resolver.resolve(selection: selection))

        XCTAssertEqual(reference.preferredBlockID, "paragraph-1b")
        XCTAssertEqual(reference.anchor, HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 2, blockIndex: 2))
        XCTAssertEqual(reference.preferredSectionPath, ["First"])
    }

    func testResolveBuildsAnchorRangeForMultiBlockSelection() throws {
        let snapshot = makeSnapshot()
        let resolver = HWPDocumentRuntimeAnchorResolver(snapshot: snapshot)
        let selection = TextSelection(
            rawText: "Part A.\n\nPart B.",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 1, windowTitle: "report.hwpx"),
            runtimeContext: TextSelectionRuntimeContext(
                utf16Range: TextSelectionRuntimeRange(location: 0, length: 16),
                leadingContext: "Range\n\n",
                trailingContext: "\n\nRange tail.",
                containerUTF16Length: 48
            )
        )

        let reference = try XCTUnwrap(resolver.resolve(selection: selection))
        let range = try XCTUnwrap(reference.range)

        XCTAssertEqual(range.start, HWPDocumentAnchor(sectionIndex: 2, paragraphIndex: 1, blockIndex: 8))
        XCTAssertEqual(range.end, HWPDocumentAnchor(sectionIndex: 2, paragraphIndex: 2, blockIndex: 9))
        XCTAssertEqual(reference.preferredSectionPath, ["Range"])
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
                    text: "First",
                    headingPath: [],
                    order: 0,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 0, blockIndex: 0)
                ),
                makeBlock(
                    id: "paragraph-1",
                    kind: .paragraph,
                    text: "Alpha intro.",
                    headingPath: ["First"],
                    order: 1,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 1, blockIndex: 1)
                ),
                makeBlock(
                    id: "paragraph-1b",
                    kind: .paragraph,
                    text: "Repeated paragraph.",
                    headingPath: ["First"],
                    order: 2,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 2, blockIndex: 2)
                ),
                makeBlock(
                    id: "paragraph-1c",
                    kind: .paragraph,
                    text: "Unique tail.",
                    headingPath: ["First"],
                    order: 3,
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 3, blockIndex: 3)
                ),
                makeBlock(
                    id: "heading-2",
                    kind: .heading,
                    text: "Second",
                    headingPath: [],
                    order: 4,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 0, blockIndex: 4)
                ),
                makeBlock(
                    id: "paragraph-2",
                    kind: .paragraph,
                    text: "Other intro.",
                    headingPath: ["Second"],
                    order: 5,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 1, blockIndex: 5)
                ),
                makeBlock(
                    id: "paragraph-2b",
                    kind: .paragraph,
                    text: "Repeated paragraph.",
                    headingPath: ["Second"],
                    order: 6,
                    anchor: HWPDocumentAnchor(sectionIndex: 1, paragraphIndex: 2, blockIndex: 6)
                ),
                makeBlock(
                    id: "heading-3",
                    kind: .heading,
                    text: "Range",
                    headingPath: [],
                    order: 7,
                    anchor: HWPDocumentAnchor(sectionIndex: 2, paragraphIndex: 0, blockIndex: 7)
                ),
                makeBlock(
                    id: "paragraph-3",
                    kind: .paragraph,
                    text: "Part A.",
                    headingPath: ["Range"],
                    order: 8,
                    anchor: HWPDocumentAnchor(sectionIndex: 2, paragraphIndex: 1, blockIndex: 8)
                ),
                makeBlock(
                    id: "paragraph-3b",
                    kind: .paragraph,
                    text: "Part B.",
                    headingPath: ["Range"],
                    order: 9,
                    anchor: HWPDocumentAnchor(sectionIndex: 2, paragraphIndex: 2, blockIndex: 9)
                ),
                makeBlock(
                    id: "paragraph-3c",
                    kind: .paragraph,
                    text: "Range tail.",
                    headingPath: ["Range"],
                    order: 10,
                    anchor: HWPDocumentAnchor(sectionIndex: 2, paragraphIndex: 3, blockIndex: 10)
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
