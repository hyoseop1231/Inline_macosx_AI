import XCTest
@testable import InlineAI

final class ReferenceRankingServiceTests: XCTestCase {
    func testRankingPrefersChunkWithMostTokenOverlap() {
        let service = ReferenceRankingService()
        let chunks = [
            ReferenceChunk(title: "ref", text: "General introduction and setup", sectionPath: ["Intro"], order: 0),
            ReferenceChunk(title: "ref", text: "Korean market expansion strategy with partner roadmap", sectionPath: ["Strategy"], order: 1),
            ReferenceChunk(title: "ref", text: "Closing appendix", sectionPath: ["Appendix"], order: 2)
        ]

        let rankedIDs = service.rankChunkIDs(
            from: chunks,
            query: "Need a Korean market strategy roadmap",
            limit: 2
        )

        XCTAssertEqual(rankedIDs.first, chunks[1].id)
    }

    func testRankingReturnsEmptyForNonOverlappingQuery() {
        let service = ReferenceRankingService()
        let chunks = [
            ReferenceChunk(title: "ref", text: "Hardware benchmark results only", sectionPath: [], order: 0)
        ]

        let rankedIDs = service.rankChunkIDs(
            from: chunks,
            query: "poetry translation style",
            limit: 3
        )

        XCTAssertTrue(rankedIDs.isEmpty)
    }
}
