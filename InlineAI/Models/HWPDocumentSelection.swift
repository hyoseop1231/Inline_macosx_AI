import Foundation

struct HWPDocumentAnchorRange: Sendable, Equatable {
    let start: HWPDocumentAnchor
    let end: HWPDocumentAnchor
}

struct HWPDocumentSelectionReference: Sendable, Equatable {
    let preferredBlockID: String?
    let anchor: HWPDocumentAnchor?
    let range: HWPDocumentAnchorRange?
    let selectedText: String?
    let preferredSectionPath: [String]
    let contextRadius: Int

    init(
        preferredBlockID: String? = nil,
        anchor: HWPDocumentAnchor? = nil,
        range: HWPDocumentAnchorRange? = nil,
        selectedText: String? = nil,
        preferredSectionPath: [String] = [],
        contextRadius: Int = 2
    ) {
        self.preferredBlockID = preferredBlockID
        self.anchor = anchor
        self.range = range
        self.selectedText = selectedText
        self.preferredSectionPath = preferredSectionPath
        self.contextRadius = contextRadius
    }
}

enum HWPDocumentSelectionMatchSource: String, Sendable, Equatable {
    case preferredBlock
    case anchorRange
    case anchor
    case textSearch
    case sectionPathFallback
}

struct HWPDocumentResolvedSelection: Sendable, Equatable {
    let primaryBlock: HWPDocumentBlock
    let matchedBlocks: [HWPDocumentBlock]
    let context: HWPDocumentBlockContext
    let matchSource: HWPDocumentSelectionMatchSource
    let selectedText: String?
}

enum HWPDocumentEditIntent: String, Sendable, Equatable {
    case replaceSelection
    case insertBefore
    case insertAfter
    case deleteSelection
    case appendToSection
}

enum HWPDocumentEditOperation: String, Sendable, Equatable {
    case replaceBlocks
    case insertBeforeBlock
    case insertAfterBlock
    case deleteBlocks
    case appendAfterBlock
}

struct HWPDocumentEditPlan: Sendable, Equatable {
    let intent: HWPDocumentEditIntent
    let operation: HWPDocumentEditOperation
    let primaryBlockID: String
    let anchorBlockID: String
    let targetBlockIDs: [String]
    let sectionPath: [String]
    let contextBlockIDs: [String]
    let originalText: String?
}
