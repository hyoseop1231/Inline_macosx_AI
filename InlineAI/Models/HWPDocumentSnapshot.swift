import Foundation

// @MX:NOTE: HWPDocumentSnapshot models a scanned HWP/HWPX document as ordered blocks.

struct HWPDocumentScanOptions: Sendable, Equatable {
    let includeTables: Bool
    let includeCaptions: Bool
    let includeEmptyBlocks: Bool
    let maxBlocks: Int?

    static let `default` = HWPDocumentScanOptions(
        includeTables: true,
        includeCaptions: true,
        includeEmptyBlocks: false,
        maxBlocks: 400
    )
}

enum HWPDocumentBlockKind: String, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case heading
    case paragraph
    case table
    case tableRow
    case tableCell
    case listItem
    case caption
    case unknown
}

struct HWPDocumentAnchor: Sendable, Codable, Equatable, Hashable {
    let sectionIndex: Int?
    let paragraphIndex: Int?
    let runIndex: Int?
    let blockIndex: Int?

    init(
        sectionIndex: Int? = nil,
        paragraphIndex: Int? = nil,
        runIndex: Int? = nil,
        blockIndex: Int? = nil
    ) {
        self.sectionIndex = sectionIndex
        self.paragraphIndex = paragraphIndex
        self.runIndex = runIndex
        self.blockIndex = blockIndex
    }
}

struct HWPDocumentBlock: Sendable, Codable, Equatable, Identifiable {
    let id: String
    let kind: HWPDocumentBlockKind
    let text: String
    let headingPath: [String]
    let anchor: HWPDocumentAnchor
    let parentID: String?
    let order: Int
    let metadata: [String: String]

    var isEmpty: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct HWPDocumentSnapshot: Sendable, Codable, Equatable {
    let documentPath: String
    let documentTitle: String
    let scannedAt: Date
    let blocks: [HWPDocumentBlock]

    var plainText: String {
        blocks
            .map(\.text)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
    }

    func block(id: String) -> HWPDocumentBlock? {
        blocks.first { $0.id == id }
    }

    func contextWindow(around blockID: String, radius: Int) -> [HWPDocumentBlock] {
        guard let index = blocks.firstIndex(where: { $0.id == blockID }) else { return [] }
        let safeRadius = max(radius, 0)
        let lowerBound = max(0, index - safeRadius)
        let upperBound = min(blocks.count - 1, index + safeRadius)
        return Array(blocks[lowerBound...upperBound])
    }

    func firstBlock(containing text: String) -> HWPDocumentBlock? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }
        return blocks.first {
            $0.text.localizedCaseInsensitiveContains(normalized)
        }
    }
}
