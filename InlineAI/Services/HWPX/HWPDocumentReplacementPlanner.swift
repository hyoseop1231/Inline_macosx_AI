import Foundation

// @MX:TODO: DEPRECATED — rhwp 경로는 `rhwp-mcp/src/planner/mutation-planner.ts` 가 replaceText 경로를 통합 처리.
// 현재 파일은 legacy `HWPXMCPBridgeService` (hwpx-mcp) 에서 run 보존 단일/다중 블록 교체 분기에만 사용.
// rhwp-mcp 가 run 보존 replace 를 엔진 레벨에서 해소하면 이 파일은 제거 예정.

enum HWPDocumentReplacementAction: Sendable, Equatable {
    case updateParagraph(sectionIndex: Int, paragraphIndex: Int, runIndex: Int, oldText: String)
    case updateParagraphPreservingStyles(sectionIndex: Int, paragraphIndex: Int, oldText: String)
    case replaceText(oldText: String)

    var oldText: String {
        switch self {
        case .updateParagraph(_, _, _, let oldText):
            return oldText
        case .updateParagraphPreservingStyles(_, _, let oldText):
            return oldText
        case .replaceText(let oldText):
            return oldText
        }
    }

    var shouldUseSearchTextPhase: Bool {
        !oldText.contains("\n\n")
    }
}

struct HWPDocumentReplacementPlanner: Sendable {
    let snapshot: HWPDocumentSnapshot

    func planReplaceSelection(
        originalText: String,
        preferredSectionPath: [String] = []
    ) -> HWPDocumentReplacementAction? {
        planReplaceSelection(
            reference: HWPDocumentSelectionReference(
                selectedText: originalText,
                preferredSectionPath: preferredSectionPath,
                contextRadius: 1
            )
        )
    }

    func planReplaceSelection(reference: HWPDocumentSelectionReference) -> HWPDocumentReplacementAction? {
        let normalizedReference = normalized(reference)
        guard let normalizedOriginal = normalizedReference.selectedText else { return nil }

        let index = snapshot.makeIndex()
        let resolver = HWPDocumentSelectionResolver(index: index)

        guard let resolved = resolver.resolve(reference: normalizedReference) else {
            return .replaceText(oldText: normalizedOriginal)
        }

        let planner = HWPDocumentEditPlanner(index: index)
        guard let plan = planner.plan(intent: .replaceSelection, resolvedSelection: resolved) else {
            return .replaceText(oldText: normalizedOriginal)
        }

        if plan.targetBlockIDs.count == 1,
           let blockID = plan.targetBlockIDs.first,
           let block = index.block(id: blockID),
           let sectionIndex = block.anchor.sectionIndex,
           let paragraphIndex = block.anchor.paragraphIndex {
            if (Int(block.metadata["run_count"] ?? "") ?? 0) > 1 {
                return .updateParagraphPreservingStyles(
                    sectionIndex: sectionIndex,
                    paragraphIndex: paragraphIndex,
                    oldText: plan.originalText ?? normalizedOriginal
                )
            }
            return .updateParagraph(
                sectionIndex: sectionIndex,
                paragraphIndex: paragraphIndex,
                runIndex: block.anchor.runIndex ?? 0,
                oldText: plan.originalText ?? normalizedOriginal
            )
        }

        return .replaceText(oldText: plan.originalText ?? normalizedOriginal)
    }

    private func normalized(_ reference: HWPDocumentSelectionReference) -> HWPDocumentSelectionReference {
        let normalizedText = reference.selectedText?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return HWPDocumentSelectionReference(
            preferredBlockID: reference.preferredBlockID,
            anchor: reference.anchor,
            range: reference.range,
            selectedText: normalizedText,
            preferredSectionPath: reference.preferredSectionPath,
            contextRadius: reference.contextRadius
        )
    }
}
