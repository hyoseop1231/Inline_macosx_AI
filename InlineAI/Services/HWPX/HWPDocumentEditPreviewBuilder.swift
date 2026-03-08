import Foundation

struct HWPDocumentEditPreview: Sendable, Equatable {
    let intent: HWPDocumentEditIntent
    let operation: HWPDocumentEditOperation
    let matchSource: HWPDocumentSelectionMatchSource
    let sectionPath: [String]
    let anchorText: String
    let targetText: String?
    let previousText: String?
    let nextText: String?
    let targetBlockIDs: [String]
}

struct HWPDocumentEditPreviewBuilder: Sendable {
    let snapshot: HWPDocumentSnapshot

    func preview(
        intent: HWPDocumentEditIntent,
        reference: HWPDocumentSelectionReference
    ) -> HWPDocumentEditPreview? {
        let index = snapshot.makeIndex()
        let resolver = HWPDocumentSelectionResolver(index: index)
        guard let resolved = resolver.resolve(reference: reference) else {
            return nil
        }

        let planner = HWPDocumentEditPlanner(index: index)
        guard let plan = planner.plan(intent: intent, resolvedSelection: resolved) else {
            return nil
        }

        let anchorText = index.block(id: plan.anchorBlockID)?.text ?? resolved.primaryBlock.text

        return HWPDocumentEditPreview(
            intent: intent,
            operation: plan.operation,
            matchSource: resolved.matchSource,
            sectionPath: plan.sectionPath,
            anchorText: anchorText,
            targetText: plan.originalText,
            previousText: resolved.context.previousBlocks.last?.text,
            nextText: resolved.context.nextBlocks.first?.text,
            targetBlockIDs: plan.targetBlockIDs
        )
    }
}
