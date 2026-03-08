import Foundation

struct HWPDocumentPatchDiff: Sendable, Equatable {
    let unchangedPrefix: String
    let removedText: String
    let insertedText: String
    let unchangedSuffix: String

    var hasChanges: Bool {
        !removedText.isEmpty || !insertedText.isEmpty
    }

    static func between(original: String, updated: String) -> HWPDocumentPatchDiff {
        let originalScalars = Array(original)
        let updatedScalars = Array(updated)
        let sharedLength = min(originalScalars.count, updatedScalars.count)

        var prefixLength = 0
        while prefixLength < sharedLength,
              originalScalars[prefixLength] == updatedScalars[prefixLength] {
            prefixLength += 1
        }

        var suffixLength = 0
        while suffixLength < (sharedLength - prefixLength),
              originalScalars[originalScalars.count - 1 - suffixLength] == updatedScalars[updatedScalars.count - 1 - suffixLength] {
            suffixLength += 1
        }

        let prefix = String(originalScalars.prefix(prefixLength))
        let suffix = suffixLength > 0 ? String(originalScalars.suffix(suffixLength)) : ""

        let originalChangeStart = prefixLength
        let originalChangeEnd = max(originalScalars.count - suffixLength, originalChangeStart)
        let updatedChangeStart = prefixLength
        let updatedChangeEnd = max(updatedScalars.count - suffixLength, updatedChangeStart)

        let removed = String(originalScalars[originalChangeStart..<originalChangeEnd])
        let inserted = String(updatedScalars[updatedChangeStart..<updatedChangeEnd])

        return HWPDocumentPatchDiff(
            unchangedPrefix: prefix,
            removedText: removed,
            insertedText: inserted,
            unchangedSuffix: suffix
        )
    }
}
