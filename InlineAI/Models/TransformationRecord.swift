import Foundation

// @MX:NOTE: TransformationRecord represents a single transformation history entry
// @MX:REASON: Text is truncated to 100 chars for memory efficiency and privacy - full text is never persisted
// @MX:SPEC: SPEC-INLINE-002

/// Represents a single text transformation in history
/// SECURITY: Text is truncated to 100 characters at creation time.
/// Full user text is never stored to protect privacy and minimize memory usage.
struct TransformationRecord: Sendable, Equatable, Identifiable, Codable {
    let id: UUID
    let timestamp: Date

    /// Truncated original text (max 100 characters)
    let originalText: String

    /// Truncated result text (max 100 characters)
    let resultText: String

    /// Name of the prompt template used
    let promptTemplateName: String
    let taskMode: TransformationTaskMode
    let sourceAppBundleID: String?
    let documentTitle: String?
    let referenceTitles: [String]

    // MARK: - Constants

    /// Maximum character length for text storage
    static let maxTextLength = 100

    // MARK: - Initialization

    /// Creates a new transformation record
    /// Text is automatically truncated to maxTextLength characters
    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        originalText: String,
        resultText: String,
        promptTemplateName: String,
        taskMode: TransformationTaskMode = .rewrite,
        sourceAppBundleID: String? = nil,
        documentTitle: String? = nil,
        referenceTitles: [String] = []
    ) {
        self.id = id
        self.timestamp = timestamp
        self.originalText = Self.truncate(originalText)
        self.resultText = Self.truncate(resultText)
        self.promptTemplateName = promptTemplateName
        self.taskMode = taskMode
        self.sourceAppBundleID = sourceAppBundleID
        self.documentTitle = Self.normalizedOptional(documentTitle)
        self.referenceTitles = referenceTitles
            .map(Self.truncate)
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    // MARK: - Private Methods

    /// Truncates text to maxTextLength characters
    private static func truncate(_ text: String) -> String {
        if text.count <= maxTextLength {
            return text
        }
        let index = text.index(text.startIndex, offsetBy: maxTextLength)
        return String(text[..<index])
    }

    private static func normalizedOptional(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : truncate(trimmed)
    }
}

// MARK: - Extensions

extension TransformationRecord {
    /// Create a record with full text (for display purposes, will be truncated)
    static func fromTransformation(
        originalText: String,
        resultText: String,
        promptTemplate: PromptTemplate,
        taskMode: TransformationTaskMode,
        sourceApp: AppContext? = nil,
        documentTitle: String? = nil,
        referenceTitles: [String] = []
    ) -> TransformationRecord {
        TransformationRecord(
            originalText: originalText,
            resultText: resultText,
            promptTemplateName: promptTemplate.displayName,
            taskMode: taskMode,
            sourceAppBundleID: sourceApp?.bundleID,
            documentTitle: documentTitle,
            referenceTitles: referenceTitles
        )
    }
}
