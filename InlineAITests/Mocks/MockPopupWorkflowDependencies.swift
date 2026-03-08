import Foundation
@testable import InlineAI

@MainActor
final class MockPopupResultExportService: PopupResultExporting {
    private(set) var exportCallCount = 0
    private(set) var lastText: String?
    private(set) var lastSuggestedFileName: String?
    var exportedURL: URL?
    var error: Error?

    func export(text: String, suggestedFileName: String) async throws -> URL? {
        exportCallCount += 1
        lastText = text
        lastSuggestedFileName = suggestedFileName
        if let error {
            throw error
        }
        return exportedURL
    }
}

final class MockAITransforming: AITransforming, @unchecked Sendable {
    private(set) var transformCallCount = 0
    private(set) var lastRequest: TextTransformRequest?
    private let deltas: [String]

    init(deltas: [String] = ["Mock result"]) {
        self.deltas = deltas
    }

    func transform(request: TextTransformRequest) -> AsyncThrowingStream<String, any Error> {
        transformCallCount += 1
        lastRequest = request

        return AsyncThrowingStream { continuation in
            for delta in deltas {
                continuation.yield(delta)
            }
            continuation.finish()
        }
    }
}

@MainActor
final class MockTextCapturing: TextCapturing {
    private var results: [Result<TextSelection?, Error>]

    init(results: [Result<TextSelection?, Error>] = []) {
        self.results = results
    }

    func captureSelectedText() async throws -> TextSelection? {
        guard !results.isEmpty else { return nil }
        return try results.removeFirst().get()
    }
}

@MainActor
final class MockTextInjecting: TextInjecting {
    private(set) var injectCallCount = 0
    private(set) var injectedTexts: [String] = []
    private(set) var injectedContexts: [AppContext] = []
    private var results: [Bool]

    init(results: [Bool] = [true]) {
        self.results = results
    }

    func inject(text: String, into context: AppContext) async throws -> Bool {
        injectCallCount += 1
        injectedTexts.append(text)
        injectedContexts.append(context)
        guard !results.isEmpty else { return true }
        return results.removeFirst()
    }
}

actor MockHWPXDirectEditing: HWPXDirectEditing {
    private(set) var replaceCallCount = 0
    private(set) var applyEditCallCount = 0
    private(set) var undoCallCount = 0
    private(set) var scanCallCount = 0
    private(set) var lastContext: AppContext?
    private(set) var lastScanOptions: HWPDocumentScanOptions?
    private(set) var lastEditIntent: HWPDocumentEditIntent?
    private(set) var lastEditReference: HWPDocumentSelectionReference?
    private(set) var lastEditText: String?
    private var replaceResults: [Bool]
    private var editResults: [Bool]
    private var undoResults: [Bool]
    private let documentSnapshot: HWPDocumentSnapshot?
    var failureMessage: String?

    init(
        replaceResults: [Bool] = [false],
        editResults: [Bool] = [false],
        undoResults: [Bool] = [true],
        failureMessage: String? = "mock failure",
        documentSnapshot: HWPDocumentSnapshot? = nil
    ) {
        self.replaceResults = replaceResults
        self.editResults = editResults
        self.undoResults = undoResults
        self.failureMessage = failureMessage
        self.documentSnapshot = documentSnapshot
    }

    func replaceSelection(originalText: String, with transformedText: String, context: AppContext) async -> Bool {
        replaceCallCount += 1
        lastContext = context
        guard !replaceResults.isEmpty else { return false }
        return replaceResults.removeFirst()
    }

    func applyEdit(
        intent: HWPDocumentEditIntent,
        reference: HWPDocumentSelectionReference,
        text: String?,
        context: AppContext
    ) async -> Bool {
        applyEditCallCount += 1
        lastContext = context
        lastEditIntent = intent
        lastEditReference = reference
        lastEditText = text
        guard !editResults.isEmpty else { return false }
        return editResults.removeFirst()
    }

    func undoLastEdit() async -> Bool {
        undoCallCount += 1
        guard !undoResults.isEmpty else { return false }
        return undoResults.removeFirst()
    }

    func scanDocument(context: AppContext, options: HWPDocumentScanOptions) async -> HWPDocumentSnapshot? {
        scanCallCount += 1
        lastContext = context
        lastScanOptions = options
        return documentSnapshot
    }

    func shutdown() async {}

    func lastFailureMessage() async -> String? {
        failureMessage
    }

    func recordedLastEditIntent() async -> HWPDocumentEditIntent? {
        lastEditIntent
    }
}

@MainActor
final class MockReferenceDocumentImportService: ReferenceDocumentImporting {
    var pickedURL: URL?
    var importResult: Result<ImportedReferenceDocument, Error>?
    private(set) var pickCallCount = 0
    private(set) var importCallCount = 0

    func pickDocumentURL() -> URL? {
        pickCallCount += 1
        return pickedURL
    }

    func importDocument(at fileURL: URL) async throws -> ImportedReferenceDocument {
        importCallCount += 1
        if let importResult {
            return try importResult.get()
        }
        return ImportedReferenceDocument(
            title: fileURL.lastPathComponent,
            fileURL: fileURL,
            format: .plainText,
            extractedText: "Mock imported text"
        )
    }
}

@MainActor
final class MockPopupAlertPresenter: PopupAlertPresenting {
    var confirmResult = true
    private(set) var confirmedEdits: [(intent: HWPDocumentEditIntent, previewText: String?)] = []
    private(set) var editFailureIntents: [HWPDocumentEditIntent] = []
    private(set) var undoFailureCount = 0

    func confirmEdit(intent: HWPDocumentEditIntent, previewText: String?) -> Bool {
        confirmedEdits.append((intent: intent, previewText: previewText))
        return confirmResult
    }

    func presentEditFailure(intent: HWPDocumentEditIntent) {
        editFailureIntents.append(intent)
    }

    func presentUndoFailure() {
        undoFailureCount += 1
    }
}
