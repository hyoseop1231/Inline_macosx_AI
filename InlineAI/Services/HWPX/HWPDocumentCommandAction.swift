import Foundation

enum HWPDocumentCommandAction: Sendable, Equatable {
    case insertParagraph(sectionIndex: Int, afterIndex: Int, text: String)
    case deleteParagraph(sectionIndex: Int, paragraphIndex: Int)
    case updateParagraph(sectionIndex: Int, paragraphIndex: Int, runIndex: Int, text: String)
    case updateParagraphPreservingStyles(sectionIndex: Int, paragraphIndex: Int, text: String)
    case replaceText(oldText: String, newText: String)
}

struct HWPDocumentUndoRecord: Sendable, Equatable {
    let documentPath: String
    let actions: [HWPDocumentCommandAction]
}
