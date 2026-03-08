import Foundation

// @MX:NOTE: ReferenceDocument is the lightweight local metadata model for recent or pinned document context
// @MX:REASON: The app needs reusable document context without becoming a full document manager

struct ReferenceDocument: Sendable, Equatable, Codable, Identifiable {
    enum Kind: String, Sendable, Equatable, Codable {
        case activeDocument
        case windowContext
        case importedFile
    }

    let id: UUID
    var title: String
    var sourceAppBundleID: String
    var windowTitle: String?
    var kind: Kind
    var sectionPath: [String]
    var filePathHint: String?
    var sourceFileExtension: String?
    var excerpt: String?
    var chunks: [ReferenceChunk]
    var isPinned: Bool
    var createdAt: Date
    var lastUsedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        sourceAppBundleID: String,
        windowTitle: String? = nil,
        kind: Kind,
        sectionPath: [String] = [],
        filePathHint: String? = nil,
        sourceFileExtension: String? = nil,
        excerpt: String? = nil,
        chunks: [ReferenceChunk] = [],
        isPinned: Bool = false,
        createdAt: Date = Date(),
        lastUsedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.sourceAppBundleID = sourceAppBundleID
        self.windowTitle = windowTitle
        self.kind = kind
        self.sectionPath = sectionPath
        self.filePathHint = filePathHint
        self.sourceFileExtension = sourceFileExtension
        self.excerpt = Self.normalizedExcerpt(excerpt)
        self.chunks = chunks.filter { !$0.text.isEmpty }
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt
    }

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }

        let fallback = windowTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return fallback.isEmpty ? "Untitled Document" : fallback
    }

    private static func normalizedExcerpt(_ excerpt: String?) -> String? {
        guard let excerpt else { return nil }
        let trimmed = excerpt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.count <= 600 {
            return trimmed
        }
        let index = trimmed.index(trimmed.startIndex, offsetBy: 600)
        return String(trimmed[..<index])
    }
}
