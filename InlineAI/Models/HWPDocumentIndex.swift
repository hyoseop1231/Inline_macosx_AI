import Foundation

struct HWPDocumentBlockLocation: Sendable, Equatable {
    let blockID: String
    let position: Int
    let previousBlockID: String?
    let nextBlockID: String?
    let ancestorHeadingIDs: [String]
    let parentHeadingID: String?
    let sectionPath: [String]
}

struct HWPDocumentBlockContext: Sendable, Equatable {
    let focusBlock: HWPDocumentBlock
    let ancestorHeadings: [HWPDocumentBlock]
    let previousBlocks: [HWPDocumentBlock]
    let nextBlocks: [HWPDocumentBlock]
    let sectionPath: [String]
}

struct HWPDocumentIndex: Sendable {
    private struct HeadingState: Sendable {
        let id: String
        let title: String
    }

    let snapshot: HWPDocumentSnapshot
    let orderedBlocks: [HWPDocumentBlock]

    private let blocksByID: [String: HWPDocumentBlock]
    private let positionsByID: [String: Int]
    private let ancestorHeadingIDsByBlockID: [String: [String]]
    private let sectionPathByBlockID: [String: [String]]

    init(snapshot: HWPDocumentSnapshot) {
        self.snapshot = snapshot

        let orderedBlocks = snapshot.blocks.sorted { lhs, rhs in
            if lhs.order != rhs.order {
                return lhs.order < rhs.order
            }
            return lhs.id < rhs.id
        }

        var blocksByID: [String: HWPDocumentBlock] = [:]
        var positionsByID: [String: Int] = [:]
        var ancestorHeadingIDsByBlockID: [String: [String]] = [:]
        var sectionPathByBlockID: [String: [String]] = [:]
        var latestHeadingStackByPath: [String: [HeadingState]] = [Self.pathKey(for: []): []]
        var currentHeadingStack: [HeadingState] = []

        for (position, block) in orderedBlocks.enumerated() {
            let normalizedHeadingPath = Self.normalizedPath(block.headingPath)
            let ancestorStack = latestHeadingStackByPath[Self.pathKey(for: normalizedHeadingPath)]
                ?? Self.fallbackHeadingStack(from: currentHeadingStack, matching: normalizedHeadingPath)

            blocksByID[block.id] = block
            positionsByID[block.id] = position
            ancestorHeadingIDsByBlockID[block.id] = ancestorStack.map(\.id)

            let effectiveSectionPath = Self.resolvedEffectiveSectionPath(for: block)
            sectionPathByBlockID[block.id] = effectiveSectionPath

            if block.kind == .heading {
                let headingTitle = Self.normalizedTitle(block.text)
                if !headingTitle.isEmpty {
                    let updatedStack = ancestorStack + [HeadingState(id: block.id, title: headingTitle)]
                    latestHeadingStackByPath[Self.pathKey(for: updatedStack.map(\.title))] = updatedStack
                    currentHeadingStack = updatedStack
                } else {
                    currentHeadingStack = ancestorStack
                }
            } else {
                currentHeadingStack = ancestorStack
            }
        }

        self.orderedBlocks = orderedBlocks
        self.blocksByID = blocksByID
        self.positionsByID = positionsByID
        self.ancestorHeadingIDsByBlockID = ancestorHeadingIDsByBlockID
        self.sectionPathByBlockID = sectionPathByBlockID
    }

    func block(id: String) -> HWPDocumentBlock? {
        blocksByID[id]
    }

    func blocks(matching anchor: HWPDocumentAnchor) -> [HWPDocumentBlock] {
        guard anchor.hasAnyValue else { return [] }

        return orderedBlocks.filter { block in
            anchorMatches(anchor, candidate: block.anchor)
        }
    }

    func block(matching anchor: HWPDocumentAnchor) -> HWPDocumentBlock? {
        blocks(matching: anchor).first
    }

    func location(of blockID: String) -> HWPDocumentBlockLocation? {
        guard let position = positionsByID[blockID] else { return nil }

        let previousBlockID = position > 0 ? orderedBlocks[position - 1].id : nil
        let nextBlockID = position + 1 < orderedBlocks.count ? orderedBlocks[position + 1].id : nil
        let ancestorHeadingIDs = ancestorHeadingIDsByBlockID[blockID] ?? []

        return HWPDocumentBlockLocation(
            blockID: blockID,
            position: position,
            previousBlockID: previousBlockID,
            nextBlockID: nextBlockID,
            ancestorHeadingIDs: ancestorHeadingIDs,
            parentHeadingID: ancestorHeadingIDs.last,
            sectionPath: sectionPathByBlockID[blockID] ?? []
        )
    }

    func ancestorHeadings(of blockID: String) -> [HWPDocumentBlock] {
        (ancestorHeadingIDsByBlockID[blockID] ?? []).compactMap { blocksByID[$0] }
    }

    func nearestHeading(of blockID: String) -> HWPDocumentBlock? {
        ancestorHeadings(of: blockID).last
    }

    func context(for blockID: String, radius: Int) -> HWPDocumentBlockContext? {
        guard let focusBlock = blocksByID[blockID],
              let position = positionsByID[blockID] else {
            return nil
        }

        let safeRadius = max(radius, 0)
        let previousStart = max(0, position - safeRadius)
        let previousBlocks = Array(orderedBlocks[previousStart..<position])

        let nextEnd = min(orderedBlocks.count, position + safeRadius + 1)
        let nextBlocks = Array(orderedBlocks[(position + 1)..<nextEnd])

        return HWPDocumentBlockContext(
            focusBlock: focusBlock,
            ancestorHeadings: ancestorHeadings(of: blockID),
            previousBlocks: previousBlocks,
            nextBlocks: nextBlocks,
            sectionPath: sectionPathByBlockID[blockID] ?? []
        )
    }

    func context(for anchor: HWPDocumentAnchor, radius: Int) -> HWPDocumentBlockContext? {
        guard let block = block(matching: anchor) else { return nil }
        return context(for: block.id, radius: radius)
    }

    func blocks(inSectionPath path: [String], includeNested: Bool = true) -> [HWPDocumentBlock] {
        let normalizedPath = Self.normalizedPath(path)

        return orderedBlocks.filter { block in
            let effectiveSectionPath = sectionPathByBlockID[block.id] ?? Self.resolvedEffectiveSectionPath(for: block)
            let headingPath = Self.normalizedPath(block.headingPath)

            if includeNested {
                return effectiveSectionPath.starts(with: normalizedPath)
            }

            return effectiveSectionPath == normalizedPath || headingPath == normalizedPath
        }
    }

    private func anchorMatches(_ query: HWPDocumentAnchor, candidate: HWPDocumentAnchor) -> Bool {
        if let sectionIndex = query.sectionIndex, candidate.sectionIndex != sectionIndex {
            return false
        }
        if let paragraphIndex = query.paragraphIndex, candidate.paragraphIndex != paragraphIndex {
            return false
        }
        if let runIndex = query.runIndex, candidate.runIndex != runIndex {
            return false
        }
        if let blockIndex = query.blockIndex, candidate.blockIndex != blockIndex {
            return false
        }
        return true
    }

    private static func resolvedEffectiveSectionPath(for block: HWPDocumentBlock) -> [String] {
        let headingPath = Self.normalizedPath(block.headingPath)
        if block.kind == .heading {
            let title = normalizedTitle(block.text)
            if !title.isEmpty {
                return headingPath + [title]
            }
        }
        return headingPath
    }

    private static func fallbackHeadingStack(from currentStack: [HeadingState], matching targetPath: [String]) -> [HeadingState] {
        guard !targetPath.isEmpty else { return [] }

        var stack = currentStack
        while !stack.isEmpty && stack.map(\.title) != targetPath {
            stack.removeLast()
        }
        return stack
    }

    private static func normalizedPath(_ path: [String]) -> [String] {
        path
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func normalizedTitle(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func pathKey(for path: [String]) -> String {
        normalizedPath(path)
            .enumerated()
            .map { "\($0.offset):\($0.element)" }
            .joined(separator: "|")
    }
}

extension HWPDocumentSnapshot {
    func makeIndex() -> HWPDocumentIndex {
        HWPDocumentIndex(snapshot: self)
    }
}

private extension HWPDocumentAnchor {
    var hasAnyValue: Bool {
        sectionIndex != nil || paragraphIndex != nil || runIndex != nil || blockIndex != nil
    }
}
