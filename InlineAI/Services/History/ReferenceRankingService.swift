import Foundation

protocol ReferenceRanking: Sendable {
    func rankChunkIDs(
        from chunks: [ReferenceChunk],
        query: String,
        limit: Int
    ) -> [UUID]
}

struct ReferenceRankingService: ReferenceRanking {
    func rankChunkIDs(
        from chunks: [ReferenceChunk],
        query: String,
        limit: Int = 3
    ) -> [UUID] {
        let queryTokens = normalizedTokens(from: query)
        guard !queryTokens.isEmpty else { return [] }

        let ranked = chunks.compactMap { chunk -> (id: UUID, score: Double, order: Int)? in
            let score = score(chunk: chunk, query: query, queryTokens: queryTokens)
            guard score > 0 else { return nil }
            return (chunk.id, score, chunk.order)
        }

        return ranked
            .sorted { lhs, rhs in
                if lhs.score == rhs.score {
                    return lhs.order < rhs.order
                }
                return lhs.score > rhs.score
            }
            .prefix(max(limit, 0))
            .map(\.id)
    }

    private func score(chunk: ReferenceChunk, query: String, queryTokens: Set<String>) -> Double {
        let chunkTokens = normalizedTokens(from: chunk.text)
        guard !chunkTokens.isEmpty else { return 0 }

        let overlap = queryTokens.intersection(chunkTokens)
        var score = Double(overlap.count) * 3.0

        let loweredQuery = query.lowercased()
        let loweredChunk = chunk.text.lowercased()
        if loweredChunk.contains(loweredQuery), loweredQuery.count >= 8 {
            score += 12.0
        }

        let sectionText = chunk.sectionPath.joined(separator: " ").lowercased()
        if !sectionText.isEmpty {
            let sectionTokens = normalizedTokens(from: sectionText)
            score += Double(queryTokens.intersection(sectionTokens).count) * 1.5
        }

        let coverage = Double(overlap.count) / Double(max(queryTokens.count, 1))
        score += coverage * 4.0

        return score
    }

    private func normalizedTokens(from text: String) -> Set<String> {
        let separators = CharacterSet.alphanumerics.inverted
        return Set(
            text.lowercased()
                .components(separatedBy: separators)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { $0.count >= 2 }
        )
    }
}
