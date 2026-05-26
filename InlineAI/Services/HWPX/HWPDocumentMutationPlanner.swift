import Foundation

// @MX:TODO: DEPRECATED — rhwp 경로는 `rhwp-mcp/src/planner/mutation-planner.ts` 를 정본으로 사용한다.
// 현재 파일은 legacy `HWPXMCPBridgeService` (hwpx-mcp, .hwpx 쓰기 폴백) 에서만 유지.
// rhwp-mcp 가 .hwpx 쓰기까지 커버하면 이 파일은 제거 예정.

enum HWPDocumentMutationAction: Sendable, Equatable {
    case insertParagraph(sectionIndex: Int, afterIndex: Int, text: String)
    case deleteParagraph(sectionIndex: Int, paragraphIndex: Int)
}

struct HWPDocumentMutationPlan: Sendable, Equatable {
    let editPlan: HWPDocumentEditPlan
    let resolvedSelection: HWPDocumentResolvedSelection
    let actions: [HWPDocumentMutationAction]
}

struct HWPDocumentMutationPlanner: Sendable {
    let snapshot: HWPDocumentSnapshot

    func plan(
        intent: HWPDocumentEditIntent,
        reference: HWPDocumentSelectionReference,
        text: String? = nil
    ) -> HWPDocumentMutationPlan? {
        guard intent != .replaceSelection else { return nil }

        let index = snapshot.makeIndex()
        let resolver = HWPDocumentSelectionResolver(index: index)
        guard let resolvedSelection = resolver.resolve(reference: reference) else {
            return nil
        }

        let planner = HWPDocumentEditPlanner(index: index)
        guard let editPlan = planner.plan(intent: intent, resolvedSelection: resolvedSelection) else {
            return nil
        }

        let actions = mutationActions(for: editPlan, using: index, text: text)
        guard !actions.isEmpty else { return nil }

        return HWPDocumentMutationPlan(
            editPlan: editPlan,
            resolvedSelection: resolvedSelection,
            actions: actions
        )
    }

    private func mutationActions(
        for editPlan: HWPDocumentEditPlan,
        using index: HWPDocumentIndex,
        text: String?
    ) -> [HWPDocumentMutationAction] {
        switch editPlan.operation {
        case .insertBeforeBlock:
            guard let anchorBlock = index.block(id: editPlan.anchorBlockID),
                  let sectionIndex = anchorBlock.anchor.sectionIndex,
                  let paragraphIndex = anchorBlock.anchor.paragraphIndex else {
                return []
            }
            return insertActions(sectionIndex: sectionIndex, afterIndex: paragraphIndex - 1, text: text)

        case .insertAfterBlock, .appendAfterBlock:
            guard let anchorBlock = index.block(id: editPlan.anchorBlockID),
                  let sectionIndex = anchorBlock.anchor.sectionIndex,
                  let paragraphIndex = anchorBlock.anchor.paragraphIndex else {
                return []
            }
            return insertActions(sectionIndex: sectionIndex, afterIndex: paragraphIndex, text: text)

        case .deleteBlocks:
            return deleteActions(targetBlockIDs: editPlan.targetBlockIDs, using: index)

        case .replaceBlocks:
            return []
        }
    }

    private func insertActions(sectionIndex: Int, afterIndex: Int, text: String?) -> [HWPDocumentMutationAction] {
        let paragraphs = paragraphTexts(from: text)
        guard !paragraphs.isEmpty else { return [] }

        var currentAfterIndex = afterIndex
        return paragraphs.map { paragraph in
            let action = HWPDocumentMutationAction.insertParagraph(
                sectionIndex: sectionIndex,
                afterIndex: currentAfterIndex,
                text: paragraph
            )
            currentAfterIndex += 1
            return action
        }
    }

    private func deleteActions(targetBlockIDs: [String], using index: HWPDocumentIndex) -> [HWPDocumentMutationAction] {
        struct ParagraphTarget: Hashable {
            let sectionIndex: Int
            let paragraphIndex: Int
        }

        let targets = Set(
            targetBlockIDs.compactMap { blockID -> ParagraphTarget? in
                guard let block = index.block(id: blockID),
                      let sectionIndex = block.anchor.sectionIndex,
                      let paragraphIndex = block.anchor.paragraphIndex else {
                    return nil
                }

                return ParagraphTarget(sectionIndex: sectionIndex, paragraphIndex: paragraphIndex)
            }
        )

        return targets
            .sorted { lhs, rhs in
                if lhs.sectionIndex != rhs.sectionIndex {
                    return lhs.sectionIndex > rhs.sectionIndex
                }
                return lhs.paragraphIndex > rhs.paragraphIndex
            }
            .map { target in
                .deleteParagraph(
                    sectionIndex: target.sectionIndex,
                    paragraphIndex: target.paragraphIndex
                )
            }
    }

    private func paragraphTexts(from text: String?) -> [String] {
        let normalized = (text ?? "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return [] }

        var paragraphs: [String] = []
        var currentLines: [String] = []

        for line in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if !currentLines.isEmpty {
                    paragraphs.append(currentLines.joined(separator: "\n"))
                    currentLines.removeAll(keepingCapacity: true)
                }
                continue
            }
            currentLines.append(String(line))
        }

        if !currentLines.isEmpty {
            paragraphs.append(currentLines.joined(separator: "\n"))
        }

        return paragraphs
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
