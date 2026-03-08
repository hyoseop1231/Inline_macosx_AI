import Foundation

struct ReferenceFocusPreset: Sendable, Equatable, Codable, Identifiable {
    struct ReferenceBinding: Sendable, Equatable, Codable, Identifiable {
        let id: UUID
        var title: String
        var handle: String
        var filePathHint: String?
        var sourceAppBundleID: String

        init(reference: ReferenceDocument, handle: String) {
            self.id = reference.id
            self.title = reference.displayTitle
            self.handle = handle
            self.filePathHint = reference.filePathHint
            self.sourceAppBundleID = reference.sourceAppBundleID
        }

        func matches(_ document: ReferenceDocument) -> Bool {
            if document.id == id {
                return true
            }
            if let filePathHint, document.filePathHint == filePathHint {
                return true
            }
            return document.sourceAppBundleID == sourceAppBundleID &&
                document.displayTitle.caseInsensitiveCompare(title) == .orderedSame
        }
    }

    let id: UUID
    var name: String
    var query: String
    var references: [ReferenceBinding]
    var createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case query
        case references
        case createdAt
    }

    init(
        id: UUID = UUID(),
        name: String,
        query: String,
        references: [ReferenceBinding] = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        self.references = references
        self.createdAt = createdAt
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.query = try container.decode(String.self, forKey: .query)
        self.references = try container.decodeIfPresent([ReferenceBinding].self, forKey: .references) ?? []
        self.createdAt = try container.decode(Date.self, forKey: .createdAt)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(query, forKey: .query)
        try container.encode(references, forKey: .references)
        try container.encode(createdAt, forKey: .createdAt)
    }
}
