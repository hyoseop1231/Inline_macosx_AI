import Foundation

struct StructuredEditAuditRecord: Sendable, Equatable, Identifiable, Codable {
    enum Outcome: String, Sendable, Equatable, Codable {
        case applied
        case failed
        case undone
        case undoFailed
    }

    let id: UUID
    let timestamp: Date
    let outcome: Outcome
    let intent: HWPDocumentEditIntent
    let taskMode: TransformationTaskMode?
    let templateID: String?
    let documentTitle: String?
    let sectionPath: [String]
    let anchorText: String
    let referenceFocusQuery: String?
    let referenceFocusPresetName: String?
    let referenceBindings: [ReferenceFocusPreset.ReferenceBinding]
    let previewText: String?
    let detailMessage: String?

    private enum CodingKeys: String, CodingKey {
        case id
        case timestamp
        case outcome
        case intent
        case taskMode
        case templateID
        case documentTitle
        case sectionPath
        case anchorText
        case referenceFocusQuery
        case referenceFocusPresetName
        case referenceBindings
        case previewText
        case detailMessage
    }

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        outcome: Outcome,
        intent: HWPDocumentEditIntent,
        taskMode: TransformationTaskMode? = nil,
        templateID: String? = nil,
        documentTitle: String? = nil,
        sectionPath: [String] = [],
        anchorText: String,
        referenceFocusQuery: String? = nil,
        referenceFocusPresetName: String? = nil,
        referenceBindings: [ReferenceFocusPreset.ReferenceBinding] = [],
        previewText: String? = nil,
        detailMessage: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.outcome = outcome
        self.intent = intent
        self.taskMode = taskMode
        self.templateID = Self.normalizedIdentifier(templateID)
        self.documentTitle = Self.normalizedOptional(documentTitle)
        self.sectionPath = sectionPath
        self.anchorText = Self.truncate(anchorText)
        self.referenceFocusQuery = Self.normalizedOptional(referenceFocusQuery)
        self.referenceFocusPresetName = Self.normalizedOptional(referenceFocusPresetName)
        self.referenceBindings = Array(referenceBindings.prefix(3))
        self.previewText = Self.normalizedOptional(previewText)
        self.detailMessage = Self.normalizedOptional(detailMessage)
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.timestamp = try container.decode(Date.self, forKey: .timestamp)
        self.outcome = try container.decode(Outcome.self, forKey: .outcome)
        let intentRawValue = try container.decode(String.self, forKey: .intent)
        self.intent = HWPDocumentEditIntent(rawValue: intentRawValue) ?? .replaceSelection
        self.taskMode = try container.decodeIfPresent(TransformationTaskMode.self, forKey: .taskMode)
        self.templateID = try container.decodeIfPresent(String.self, forKey: .templateID)
        self.documentTitle = try container.decodeIfPresent(String.self, forKey: .documentTitle)
        self.sectionPath = try container.decodeIfPresent([String].self, forKey: .sectionPath) ?? []
        self.anchorText = try container.decode(String.self, forKey: .anchorText)
        self.referenceFocusQuery = try container.decodeIfPresent(String.self, forKey: .referenceFocusQuery)
        self.referenceFocusPresetName = try container.decodeIfPresent(String.self, forKey: .referenceFocusPresetName)
        self.referenceBindings = try container.decodeIfPresent(
            [ReferenceFocusPreset.ReferenceBinding].self,
            forKey: .referenceBindings
        ) ?? []
        self.previewText = try container.decodeIfPresent(String.self, forKey: .previewText)
        self.detailMessage = try container.decodeIfPresent(String.self, forKey: .detailMessage)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(timestamp, forKey: .timestamp)
        try container.encode(outcome, forKey: .outcome)
        try container.encode(intent.rawValue, forKey: .intent)
        try container.encodeIfPresent(taskMode, forKey: .taskMode)
        try container.encodeIfPresent(templateID, forKey: .templateID)
        try container.encodeIfPresent(documentTitle, forKey: .documentTitle)
        try container.encode(sectionPath, forKey: .sectionPath)
        try container.encode(anchorText, forKey: .anchorText)
        try container.encodeIfPresent(referenceFocusQuery, forKey: .referenceFocusQuery)
        try container.encodeIfPresent(referenceFocusPresetName, forKey: .referenceFocusPresetName)
        try container.encode(referenceBindings, forKey: .referenceBindings)
        try container.encodeIfPresent(previewText, forKey: .previewText)
        try container.encodeIfPresent(detailMessage, forKey: .detailMessage)
    }

    private static func truncate(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 120 else { return trimmed }
        let index = trimmed.index(trimmed.startIndex, offsetBy: 120)
        return String(trimmed[..<index])
    }

    private static func normalizedOptional(_ text: String?) -> String? {
        guard let text else { return nil }
        let truncated = truncate(text)
        return truncated.isEmpty ? nil : truncated
    }

    private static func normalizedIdentifier(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
