import Foundation

struct PendingReferenceHandoff: Sendable, Equatable {
    var references: [ReferenceFocusPreset.ReferenceBinding]
    var focusQuery: String
    var presetName: String
    var taskMode: TransformationTaskMode?

    init(
        references: [ReferenceFocusPreset.ReferenceBinding],
        focusQuery: String = "",
        presetName: String = "",
        taskMode: TransformationTaskMode? = nil
    ) {
        self.references = references
        self.focusQuery = focusQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        self.presetName = presetName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.taskMode = taskMode
    }
}

protocol PendingReferenceHandoffProviding: Sendable {
    func set(_ handoff: PendingReferenceHandoff) async
    func consume() async -> PendingReferenceHandoff?
    func peek() async -> PendingReferenceHandoff?
    func clear() async
}

actor PendingReferenceHandoffService: PendingReferenceHandoffProviding {
    private var pending: PendingReferenceHandoff?

    func set(_ handoff: PendingReferenceHandoff) async {
        pending = handoff
    }

    func consume() async -> PendingReferenceHandoff? {
        let handoff = pending
        pending = nil
        return handoff
    }

    func peek() async -> PendingReferenceHandoff? {
        pending
    }

    func clear() async {
        pending = nil
    }
}
