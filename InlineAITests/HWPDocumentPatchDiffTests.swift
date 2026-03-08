import XCTest
@testable import InlineAI

final class HWPDocumentPatchDiffTests: XCTestCase {
    func testReplaceDiffExtractsChangedMiddleSegment() {
        let diff = HWPDocumentPatchDiff.between(
            original: "The launch plan starts now.",
            updated: "The rollout plan starts now."
        )

        XCTAssertEqual(diff.unchangedPrefix, "The ")
        XCTAssertEqual(diff.removedText, "launch")
        XCTAssertEqual(diff.insertedText, "rollout")
        XCTAssertEqual(diff.unchangedSuffix, " plan starts now.")
    }

    func testInsertionDiffKeepsRemovedSegmentEmpty() {
        let diff = HWPDocumentPatchDiff.between(
            original: "시장 전략",
            updated: "시장 실행 전략"
        )

        XCTAssertEqual(diff.unchangedPrefix, "시장 ")
        XCTAssertTrue(diff.removedText.isEmpty)
        XCTAssertEqual(diff.insertedText, "실행 ")
        XCTAssertEqual(diff.unchangedSuffix, "전략")
    }

    func testDeletionDiffKeepsInsertedSegmentEmpty() {
        let diff = HWPDocumentPatchDiff.between(
            original: "Alpha beta gamma",
            updated: "Alpha gamma"
        )

        XCTAssertEqual(diff.unchangedPrefix, "Alpha ")
        XCTAssertEqual(diff.removedText, "beta ")
        XCTAssertTrue(diff.insertedText.isEmpty)
        XCTAssertEqual(diff.unchangedSuffix, "gamma")
    }

    func testIdenticalTextHasNoChanges() {
        let diff = HWPDocumentPatchDiff.between(
            original: "Same paragraph",
            updated: "Same paragraph"
        )

        XCTAssertFalse(diff.hasChanges)
        XCTAssertEqual(diff.unchangedPrefix, "Same paragraph")
        XCTAssertTrue(diff.removedText.isEmpty)
        XCTAssertTrue(diff.insertedText.isEmpty)
        XCTAssertTrue(diff.unchangedSuffix.isEmpty)
    }
}
