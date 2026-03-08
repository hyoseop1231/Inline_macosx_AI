import XCTest
@testable import InlineAI

final class InlinePopupPromptBuilderTests: XCTestCase {
    private let builder = InlinePopupPromptBuilder()

    func testRequestTemplateUsesPreferredLanguageCodeForTranslation() {
        let template = builder.requestTemplate(
            from: .translateKoToEn,
            preferredLanguageCode: "ja"
        )

        guard case .custom(let prompt) = template else {
            XCTFail("Expected custom translation prompt")
            return
        }

        XCTAssertTrue(prompt.contains("Japanese"))
        XCTAssertTrue(prompt.contains("likely Korean"))
    }

    func testInsertTemplateBuildsSectionAwarePrompt() {
        let template = builder.requestTemplate(
            from: .expand,
            intent: .insertAfter,
            sectionPath: ["실험 결과", "요약"],
            preferredLanguageCode: "en"
        )

        guard case .custom(let prompt) = template else {
            XCTFail("Expected custom insertion prompt")
            return
        }

        XCTAssertTrue(prompt.contains("immediately after"))
        XCTAssertTrue(prompt.contains("실험 결과 > 요약"))
    }

    func testRequestInputTextBuildsReferenceAwareContext() {
        let reference = ReferenceDocument(
            title: "Spec",
            sourceAppBundleID: "local.import",
            kind: .importedFile,
            sectionPath: ["Guide"],
            excerpt: "Fallback excerpt",
            chunks: [
                ReferenceChunk(title: "Spec", text: "Primary chunk", sectionPath: ["Guide"], order: 0),
                ReferenceChunk(title: "Spec", text: "Secondary chunk", sectionPath: ["Guide"], order: 1),
            ]
        )
        let selection = TextSelection(
            rawText: "선택 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 1, windowTitle: "doc.hwpx")
        )
        let preview = HWPDocumentEditPreview(
            intent: .insertAfter,
            operation: .insertAfterBlock,
            matchSource: .anchor,
            sectionPath: ["Results"],
            anchorText: "선택 문단",
            targetText: "선택 문단",
            previousText: "이전 문단",
            nextText: "다음 문단",
            targetBlockIDs: ["p-1"]
        )

        let input = builder.requestInputText(
            for: selection,
            intent: .insertAfter,
            taskMode: .referenceAwareRewrite,
            context: .init(
                preferredLanguageCode: "en",
                activeDocumentTitle: "proposal",
                referenceFocusQuery: "tone @spec",
                attachedReferences: [reference],
                selectedReferenceChunkIDs: [reference.chunks[1].id],
                currentEditPreview: preview
            )
        )

        XCTAssertTrue(input.contains("Document Title: proposal"))
        XCTAssertTrue(input.contains("Reference Focus Query: tone @spec"))
        XCTAssertTrue(input.contains("Reference Chunk 2 (Spec):\nSecondary chunk"))
        XCTAssertTrue(input.contains("Task Mode: Reference-aware rewrite"))
        XCTAssertTrue(input.contains("Section Path: Results"))
        XCTAssertTrue(input.contains("Edit Intent: Insert After Selection"))
        XCTAssertTrue(input.contains("Previous Paragraph:\n이전 문단"))
        XCTAssertTrue(input.contains("Anchor Paragraph:\n선택 문단"))
        XCTAssertTrue(input.contains("Next Paragraph:\n다음 문단"))
    }

    func testRequestInputTextFallsBackToSelectedTextWithoutPreview() {
        let selection = TextSelection(
            rawText: "선택 문단",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 1, windowTitle: "doc.txt")
        )

        let input = builder.requestInputText(
            for: selection,
            intent: .replaceSelection,
            taskMode: .rewrite,
            context: .init(
                preferredLanguageCode: "en",
                activeDocumentTitle: nil,
                referenceFocusQuery: "",
                attachedReferences: [],
                selectedReferenceChunkIDs: [],
                currentEditPreview: nil
            )
        )

        XCTAssertTrue(input.contains("Task Mode: Rewrite"))
        XCTAssertTrue(input.contains("Selected Text:\n선택 문단"))
    }
}
