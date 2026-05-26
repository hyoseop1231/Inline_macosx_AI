import Foundation

// @MX:TODO: DEPRECATED — rhwp 경로에서는 `rhwp-mcp/src/planner/selection-resolver.ts` + `mutation-planner.ts` 가
// 정본이다 (Phase A TS 포팅본, Phase C 편평화 이후 Swift Bridge 는 rhwp_apply_edit tool 에 위임).
// 이 파일은 현재 `HWPXMCPBridgeService` 경로 (.hwpx 쓰기 폴백, legacy scan 휴리스틱) 에서만 사용된다.
// rhwp-mcp 가 .hwpx 쓰기 (rhwp #196) 를 커버하고 scan 상위 로직까지 흡수하면 이 파일은 삭제 예정.

struct HWPDocumentSelectionResolver: Sendable {
    let index: HWPDocumentIndex

    func resolve(reference: HWPDocumentSelectionReference) -> HWPDocumentResolvedSelection? {
        if let preferredBlockID = reference.preferredBlockID,
           let preferred = index.block(id: preferredBlockID),
           let context = index.context(for: preferred.id, radius: reference.contextRadius) {
            return HWPDocumentResolvedSelection(
                primaryBlock: preferred,
                matchedBlocks: [preferred],
                context: context,
                matchSource: .preferredBlock,
                selectedText: reference.selectedText
            )
        }

        if let range = reference.range,
           let resolved = resolveRange(range, contextRadius: reference.contextRadius, selectedText: reference.selectedText) {
            return resolved
        }

        if let anchor = reference.anchor,
           let block = index.block(matching: anchor),
           let context = index.context(for: block.id, radius: reference.contextRadius) {
            return HWPDocumentResolvedSelection(
                primaryBlock: block,
                matchedBlocks: [block],
                context: context,
                matchSource: .anchor,
                selectedText: reference.selectedText
            )
        }

        if let selectedText = reference.selectedText,
           let resolved = resolveText(
                selectedText,
                preferredSectionPath: reference.preferredSectionPath,
                contextRadius: reference.contextRadius
           ) {
            return resolved
        }

        let preferredSectionPath = normalizePath(reference.preferredSectionPath)
        if !preferredSectionPath.isEmpty,
           let fallback = index.blocks(inSectionPath: preferredSectionPath, includeNested: true).last,
           let context = index.context(for: fallback.id, radius: reference.contextRadius) {
            return HWPDocumentResolvedSelection(
                primaryBlock: fallback,
                matchedBlocks: [fallback],
                context: context,
                matchSource: .sectionPathFallback,
                selectedText: reference.selectedText
            )
        }

        return nil
    }

    private func resolveRange(
        _ range: HWPDocumentAnchorRange,
        contextRadius: Int,
        selectedText: String?
    ) -> HWPDocumentResolvedSelection? {
        guard let startBlock = index.block(matching: range.start),
              let endBlock = index.block(matching: range.end),
              let startLocation = index.location(of: startBlock.id),
              let endLocation = index.location(of: endBlock.id) else {
            return nil
        }

        let lower = min(startLocation.position, endLocation.position)
        let upper = max(startLocation.position, endLocation.position)
        let matchedBlocks = Array(index.orderedBlocks[lower...upper])
        guard let primaryBlock = matchedBlocks.first,
              let context = index.context(for: primaryBlock.id, radius: contextRadius) else {
            return nil
        }

        return HWPDocumentResolvedSelection(
            primaryBlock: primaryBlock,
            matchedBlocks: matchedBlocks,
            context: context,
            matchSource: .anchorRange,
            selectedText: selectedText
        )
    }

    private func resolveText(
        _ selectedText: String,
        preferredSectionPath: [String],
        contextRadius: Int
    ) -> HWPDocumentResolvedSelection? {
        let normalizedSelection = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedSelection.isEmpty else { return nil }

        let scopedBlocks = candidateBlocks(for: preferredSectionPath)
        let initialSearchBlocks = scopedBlocks.isEmpty ? index.orderedBlocks : scopedBlocks

        if let matchedBlocks = matchBlocks(for: normalizedSelection, within: initialSearchBlocks),
           let primaryBlock = matchedBlocks.first,
           let context = index.context(for: primaryBlock.id, radius: contextRadius) {
            return HWPDocumentResolvedSelection(
                primaryBlock: primaryBlock,
                matchedBlocks: matchedBlocks,
                context: context,
                matchSource: .textSearch,
                selectedText: selectedText
            )
        }

        if !scopedBlocks.isEmpty,
           let matchedBlocks = matchBlocks(for: normalizedSelection, within: index.orderedBlocks),
           let primaryBlock = matchedBlocks.first,
           let context = index.context(for: primaryBlock.id, radius: contextRadius) {
            return HWPDocumentResolvedSelection(
                primaryBlock: primaryBlock,
                matchedBlocks: matchedBlocks,
                context: context,
                matchSource: .textSearch,
                selectedText: selectedText
            )
        }

        return nil
    }

    private func candidateBlocks(for preferredSectionPath: [String]) -> [HWPDocumentBlock] {
        let normalized = normalizePath(preferredSectionPath)
        guard !normalized.isEmpty else { return [] }
        return index.blocks(inSectionPath: normalized, includeNested: true)
    }

    private func matchBlocks(for selectedText: String, within blocks: [HWPDocumentBlock]) -> [HWPDocumentBlock]? {
        for block in blocks where block.text.localizedCaseInsensitiveContains(selectedText) {
            return [block]
        }

        let maxWindowSize = min(3, blocks.count)
        guard maxWindowSize >= 2 else { return nil }

        for windowSize in 2...maxWindowSize {
            for start in 0...(blocks.count - windowSize) {
                let window = Array(blocks[start..<(start + windowSize)])
                let combinedText = window.map(\.text).joined(separator: "\n\n")
                if combinedText.localizedCaseInsensitiveContains(selectedText) {
                    return window
                }
            }
        }

        return nil
    }

    private func normalizePath(_ path: [String]) -> [String] {
        path
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

struct HWPDocumentEditPlanner: Sendable {
    let index: HWPDocumentIndex

    func plan(
        intent: HWPDocumentEditIntent,
        resolvedSelection: HWPDocumentResolvedSelection
    ) -> HWPDocumentEditPlan? {
        let matchedBlocks = resolvedSelection.matchedBlocks.isEmpty
            ? [resolvedSelection.primaryBlock]
            : resolvedSelection.matchedBlocks
        let primaryBlock = resolvedSelection.primaryBlock
        let sectionPath = resolvedSelection.context.sectionPath
        let contextBlockIDs = resolvedSelection.context.previousBlocks.map(\.id)
            + [primaryBlock.id]
            + resolvedSelection.context.nextBlocks.map(\.id)

        switch intent {
        case .replaceSelection:
            return HWPDocumentEditPlan(
                intent: intent,
                operation: .replaceBlocks,
                primaryBlockID: primaryBlock.id,
                anchorBlockID: matchedBlocks.first?.id ?? primaryBlock.id,
                targetBlockIDs: matchedBlocks.map(\.id),
                sectionPath: sectionPath,
                contextBlockIDs: contextBlockIDs,
                originalText: joinedText(of: matchedBlocks)
            )

        case .deleteSelection:
            return HWPDocumentEditPlan(
                intent: intent,
                operation: .deleteBlocks,
                primaryBlockID: primaryBlock.id,
                anchorBlockID: matchedBlocks.first?.id ?? primaryBlock.id,
                targetBlockIDs: matchedBlocks.map(\.id),
                sectionPath: sectionPath,
                contextBlockIDs: contextBlockIDs,
                originalText: joinedText(of: matchedBlocks)
            )

        case .insertBefore:
            return HWPDocumentEditPlan(
                intent: intent,
                operation: .insertBeforeBlock,
                primaryBlockID: primaryBlock.id,
                anchorBlockID: primaryBlock.id,
                targetBlockIDs: [],
                sectionPath: sectionPath,
                contextBlockIDs: contextBlockIDs,
                originalText: nil
            )

        case .insertAfter:
            let anchorBlockID = matchedBlocks.last?.id ?? primaryBlock.id
            return HWPDocumentEditPlan(
                intent: intent,
                operation: .insertAfterBlock,
                primaryBlockID: primaryBlock.id,
                anchorBlockID: anchorBlockID,
                targetBlockIDs: [],
                sectionPath: sectionPath,
                contextBlockIDs: contextBlockIDs,
                originalText: nil
            )

        case .appendToSection:
            let sectionBlocks = index.blocks(inSectionPath: sectionPath, includeNested: true)
            let anchorBlockID = sectionBlocks.last?.id ?? primaryBlock.id
            return HWPDocumentEditPlan(
                intent: intent,
                operation: .appendAfterBlock,
                primaryBlockID: primaryBlock.id,
                anchorBlockID: anchorBlockID,
                targetBlockIDs: [],
                sectionPath: sectionPath,
                contextBlockIDs: contextBlockIDs,
                originalText: nil
            )
        }
    }

    private func joinedText(of blocks: [HWPDocumentBlock]) -> String? {
        let joined = blocks
            .map(\.text)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")

        return joined.isEmpty ? nil : joined
    }
}
