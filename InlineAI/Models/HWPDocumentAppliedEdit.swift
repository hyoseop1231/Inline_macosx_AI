import Foundation

struct HWPDocumentAppliedEdit: Sendable, Equatable {
    let preview: HWPDocumentEditPreview
    let appliedText: String?
}

struct AppliedDocumentEditState: Sendable, Equatable {
    let edit: HWPDocumentAppliedEdit
    let result: TextTransformResult?

    static func == (lhs: AppliedDocumentEditState, rhs: AppliedDocumentEditState) -> Bool {
        lhs.edit == rhs.edit
            && lhs.result?.transformedText == rhs.result?.transformedText
            && lhs.result?.originalText == rhs.result?.originalText
            && lhs.result?.promptTemplate == rhs.result?.promptTemplate
    }
}
