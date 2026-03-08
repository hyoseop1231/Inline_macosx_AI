import Foundation

struct HWPDocumentRuntimeAnchorResolver: Sendable {
    let snapshot: HWPDocumentSnapshot

    func resolve(selection: TextSelection, contextRadius: Int = 2) -> HWPDocumentSelectionReference? {
        guard let runtimeContext = selection.runtimeContext else {
            return nil
        }

        let selectedText = normalize(selection.rawText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !selectedText.isEmpty else {
            return nil
        }

        let flattened = FlattenedSnapshot(snapshot: snapshot)
        let matches = flattened.occurrences(of: selectedText)
        guard !matches.isEmpty else {
            return nil
        }

        let scoredMatches = matches.map { match in
            ScoredMatch(
                range: match,
                score: score(match: match, in: flattened.text, runtimeContext: runtimeContext),
                positionDistance: positionDistance(
                    for: match,
                    documentLength: flattened.text.length,
                    runtimeContext: runtimeContext
                )
            )
        }

        let bestMatch: ScoredMatch?
        if matches.count == 1 {
            bestMatch = scoredMatches.first
        } else {
            let sorted = scoredMatches.sorted { lhs, rhs in
                if lhs.score != rhs.score {
                    return lhs.score > rhs.score
                }
                return lhs.positionDistance < rhs.positionDistance
            }
            guard let candidate = sorted.first else {
                return nil
            }

            if candidate.score == 0 && candidate.positionDistance >= 1 {
                return nil
            }
            bestMatch = candidate
        }

        guard let bestMatch else {
            return nil
        }

        return flattened.selectionReference(
            for: bestMatch.range,
            selectedText: selection.rawText,
            contextRadius: contextRadius
        )
    }

    private func score(
        match: NSRange,
        in text: NSString,
        runtimeContext: TextSelectionRuntimeContext
    ) -> Int {
        let leadingContext = normalize(runtimeContext.leadingContext)
        let trailingContext = normalize(runtimeContext.trailingContext)

        let leadingRange = NSRange(
            location: max(0, match.location - leadingContext.utf16.count),
            length: min(leadingContext.utf16.count, match.location)
        )
        let trailingRange = NSRange(
            location: NSMaxRange(match),
            length: min(trailingContext.utf16.count, max(0, text.length - NSMaxRange(match)))
        )

        let candidateLeading = normalize(text.substring(with: leadingRange))
        let candidateTrailing = normalize(text.substring(with: trailingRange))

        return commonSuffixLength(candidateLeading, leadingContext)
            + commonPrefixLength(candidateTrailing, trailingContext)
    }

    private func positionDistance(
        for match: NSRange,
        documentLength: Int,
        runtimeContext: TextSelectionRuntimeContext
    ) -> Double {
        guard let sourceRange = runtimeContext.utf16Range,
              let sourceLength = runtimeContext.containerUTF16Length,
              sourceLength > 0,
              documentLength > 0 else {
            return 1
        }

        let sourceRatio = Double(sourceRange.location) / Double(sourceLength)
        let documentRatio = Double(match.location) / Double(documentLength)
        return abs(sourceRatio - documentRatio)
    }

    private func commonPrefixLength(_ lhs: String, _ rhs: String) -> Int {
        zip(lhs, rhs).prefix(while: { $0 == $1 }).count
    }

    private func commonSuffixLength(_ lhs: String, _ rhs: String) -> Int {
        zip(lhs.reversed(), rhs.reversed()).prefix(while: { $0 == $1 }).count
    }

    private func normalize(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }
}

private struct ScoredMatch {
    let range: NSRange
    let score: Int
    let positionDistance: Double
}

private struct FlattenedSnapshot {
    private struct FlattenedBlockRange {
        let block: HWPDocumentBlock
        let range: NSRange
    }

    let snapshot: HWPDocumentSnapshot
    let text: NSString
    private let blockRanges: [FlattenedBlockRange]

    init(snapshot: HWPDocumentSnapshot) {
        self.snapshot = snapshot

        var combined = ""
        var blockRanges: [FlattenedBlockRange] = []
        var currentLocation = 0

        for (index, block) in snapshot.blocks.enumerated() {
            let normalizedText = Self.normalize(block.text)
            let nsText = normalizedText as NSString
            let range = NSRange(location: currentLocation, length: nsText.length)
            blockRanges.append(FlattenedBlockRange(block: block, range: range))
            combined += normalizedText
            currentLocation += nsText.length

            if index < snapshot.blocks.count - 1 {
                combined += "\n\n"
                currentLocation += 2
            }
        }

        self.text = combined as NSString
        self.blockRanges = blockRanges
    }

    func occurrences(of selectedText: String) -> [NSRange] {
        let nsNeedle = selectedText as NSString
        guard nsNeedle.length > 0 else { return [] }

        var results: [NSRange] = []
        var searchRange = NSRange(location: 0, length: text.length)

        while true {
            let found = text.range(of: selectedText, options: [], range: searchRange)
            guard found.location != NSNotFound else {
                break
            }
            results.append(found)

            let nextLocation = found.location + max(found.length, 1)
            guard nextLocation < text.length else {
                break
            }
            searchRange = NSRange(location: nextLocation, length: text.length - nextLocation)
        }

        return results
    }

    func selectionReference(
        for selectionRange: NSRange,
        selectedText: String,
        contextRadius: Int
    ) -> HWPDocumentSelectionReference? {
        let overlappingBlocks = blockRanges.filter {
            NSIntersectionRange($0.range, selectionRange).length > 0
        }

        let matchedBlocks = overlappingBlocks.isEmpty
            ? nearestBlocks(for: selectionRange)
            : overlappingBlocks

        guard let first = matchedBlocks.first?.block,
              let last = matchedBlocks.last?.block else {
            return nil
        }

        let index = snapshot.makeIndex()
        let sectionPath = index.context(for: first.id, radius: contextRadius)?.sectionPath ?? first.headingPath

        if matchedBlocks.count > 1 {
            return HWPDocumentSelectionReference(
                range: HWPDocumentAnchorRange(start: first.anchor, end: last.anchor),
                selectedText: selectedText,
                preferredSectionPath: sectionPath,
                contextRadius: contextRadius
            )
        }

        return HWPDocumentSelectionReference(
            preferredBlockID: first.id,
            anchor: first.anchor,
            selectedText: selectedText,
            preferredSectionPath: sectionPath,
            contextRadius: contextRadius
        )
    }

    private func nearestBlocks(for selectionRange: NSRange) -> [FlattenedBlockRange] {
        guard let closest = blockRanges.min(by: { lhs, rhs in
            distance(from: selectionRange.location, to: lhs.range) < distance(from: selectionRange.location, to: rhs.range)
        }) else {
            return []
        }

        return [closest]
    }

    private func distance(from location: Int, to range: NSRange) -> Int {
        if NSLocationInRange(location, range) {
            return 0
        }
        if location < range.location {
            return range.location - location
        }
        return location - NSMaxRange(range)
    }

    private static func normalize(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }
}
