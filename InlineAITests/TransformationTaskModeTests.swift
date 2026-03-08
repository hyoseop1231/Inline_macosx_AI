import XCTest
@testable import InlineAI

final class TransformationTaskModeTests: XCTestCase {
    func testInferTranslateModeFromTranslationTemplate() {
        XCTAssertEqual(
            TransformationTaskMode.infer(from: .translateKoToEn, hasReferences: false),
            .translate
        )
    }

    func testInferReferenceAwareModeWhenRewriteHasReferences() {
        XCTAssertEqual(
            TransformationTaskMode.infer(from: .rewrite, hasReferences: true),
            .referenceAwareRewrite
        )
    }

    func testReferenceAwareModeRequiresReferenceContext() {
        XCTAssertTrue(TransformationTaskMode.referenceAwareRewrite.requiresReferenceContext)
        XCTAssertFalse(TransformationTaskMode.rewrite.requiresReferenceContext)
    }
}
