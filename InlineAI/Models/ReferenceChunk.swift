import Foundation

// @MX:NOTE: ReferenceChunk is the unit of reusable document context attached to a prompt
// @MX:REASON: Reference-aware requests should target short, explicit excerpts rather than whole documents

struct ReferenceChunk: Sendable, Equatable, Codable, Identifiable {
    let id: UUID
    let title: String
    let text: String
    let sectionPath: [String]
    let order: Int

    init(
        id: UUID = UUID(),
        title: String,
        text: String,
        sectionPath: [String] = [],
        order: Int
    ) {
        self.id = id
        self.title = title
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.sectionPath = sectionPath
        self.order = order
    }
}
