import AppKit
import Foundation
import SwiftUI
import OSLog

// @MX:ANCHOR: InlinePopupViewModel coordinates the capture-transform-inject flow
// @MX:REASON: Central state machine for the inline AI workflow; 3+ UI components depend on it
// @MX:SPEC: SPEC-INLINE-001

/// Popup state machine
enum PopupState: Sendable, Equatable {
    case idle
    case capturing
    case ready(TextSelection)
    case streaming(String)  // Accumulated text
    case completed(TextTransformResult)
    case applied(AppliedDocumentEditState)
    case error(PopupErrorType)

    static func == (lhs: PopupState, rhs: PopupState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.capturing, .capturing):
            return true
        case (.ready(let a), .ready(let b)):
            return a.rawText == b.rawText
        case (.streaming(let a), .streaming(let b)):
            return a == b
        case (.completed(let a), .completed(let b)):
            return a.transformedText == b.transformedText
        case (.applied(let a), .applied(let b)):
            return a == b
        case (.error(let a), .error(let b)):
            return a == b
        default:
            return false
        }
    }
}

/// User-facing error types
/// REQ-E-010, REQ-E-011, REQ-E-012
enum PopupErrorType: Sendable, Equatable {
    case noSelection
    case permissionDenied
    case networkError
    case rateLimited
    case invalidAPIKey
    case serverError
    case noAPIKey

    var userMessage: String {
        switch self {
        case .noSelection:
            return "No text selected."
        case .permissionDenied:
            return "Accessibility permission required."
        case .networkError:
            return "Connection failed. Check your internet connection."
        case .rateLimited:
            return "Rate limit reached. Please wait and retry."
        case .invalidAPIKey:
            return "Invalid API key. Check Settings."
        case .serverError:
            return "Server error. Please try again."
        case .noAPIKey:
            return "No API key configured. Open Settings to add one."
        }
    }
}

/// ViewModel for the inline AI popup
/// REQ-E-005: Prompt template selection
/// REQ-E-006: AI text transformation coordination
/// REQ-E-007: Streaming response accumulation
/// REQ-E-013: Popup dismissal with cancellation
@MainActor
@Observable
final class InlinePopupViewModel {
    static let logger = Logger(subsystem: "com.hyoseopkim.inline-ai", category: "PopupViewModel")
    private static let promptBuilder = InlinePopupPromptBuilder()

    enum InjectionOutcome: Sendable, Equatable {
        case hwpxStructured
        case accessibility
        case clipboard
        case failed
    }

    enum StructuredAuditReplayMode: Sendable, Equatable {
        case fullContext
        case currentSelectionOnly
    }

    struct PreparedReferenceSummary: Identifiable, Equatable {
        let id: UUID
        let title: String
        let handle: String
    }

    // MARK: - Published State

    var state: PopupState = .idle
    var accumulatedText: String = ""
    var selectedTemplate: PromptTemplate = .rewrite
    var selectedTaskMode: TransformationTaskMode = .rewrite
    var selectedEditIntent: HWPDocumentEditIntent = .replaceSelection
    var isVisible: Bool = false
    var isResolvingDocumentContext: Bool = false
    var isApplyingDocumentEdit: Bool = false
    var isImportingReference: Bool = false
    var resolvedSectionPath: [String] = []
    var resolvedDocumentTitle: String?
    var currentEditPreview: HWPDocumentEditPreview?
    var attachedReferences: [ReferenceDocument] = []
    var selectedReferenceChunkIDs: Set<UUID> = []
    var previewingReferenceID: UUID?
    var referenceFocusQuery: String = ""
    var referenceFocusPresetName: String = ""
    var recentReferenceFocusQueries: [String]
    var savedReferenceFocusPresets: [ReferenceFocusPreset]
    var referenceImportErrorMessage: String?
    var structuredEditFailureMessage: String?
    var exportStatusMessage: String?
    var recentStructuredEditAudits: [StructuredEditAuditRecord] = []
    var restoredStructuredAuditLabel: String?
    var restoredStructuredAuditID: UUID?

    /// Current application status for menu bar indicator
    /// REQ-S-001: Menu bar status indicator
    var appStatus: AppStatus = .idle

    /// Shows checkmark confirmation after copy
    var copyConfirmVisible: Bool = false
    var exportConfirmVisible: Bool = false
    var preparedReferenceHandoffLabel: String?

    var pendingReferenceBindings: [ReferenceFocusPreset.ReferenceBinding] = []
    var pendingReferenceFocusQuery: String = ""
    var pendingReferencePresetName: String = ""
    var pendingReferenceTaskMode: TransformationTaskMode?

    /// Whether streaming animation is enabled (reads from UserDefaults)
    /// REQ-E-015: AC-E015-3 - animation can be disabled in Settings
    var streamingAnimationEnabled: Bool {
        UserDefaults.standard.object(forKey: SettingsStorageKey.streamingAnimationEnabled.rawValue) as? Bool ?? true
    }

    /// Whether Accept should require a final confirmation dialog before injection.
    var showInsertConfirmationEnabled: Bool {
        UserDefaults.standard.object(forKey: SettingsStorageKey.showInsertConfirmation.rawValue) as? Bool ?? false
    }

    /// Whether completed results should be copied automatically to the clipboard.
    var autoCopyToClipboardEnabled: Bool {
        UserDefaults.standard.object(forKey: SettingsStorageKey.autoCopyToClipboard.rawValue) as? Bool ?? true
    }

    /// Current popup phase for button state management
    /// REQ-U-003: Button row visibility with state-adaptive buttons
    var currentPhase: PopupPhase {
        switch state {
        case .idle, .capturing:
            return .idle
        case .ready:
            return .idle
        case .streaming:
            return .streaming
        case .completed:
            return .completed
        case .applied:
            return .applied
        case .error:
            return .error
        }
    }

    var canUndoAppliedEdit: Bool {
        if case .applied = state {
            return !isApplyingDocumentEdit
        }
        return false
    }

    var popupAnchorRect: CGRect? {
        currentSelection?.runtimeContext?.effectivePopupAnchorRect
    }

    var supportsStructuredEditing: Bool {
        guard let currentSelection else { return false }
        return formatMode(for: currentSelection.sourceApp) == .hwpxDirect
    }

    var availableEditIntents: [HWPDocumentEditIntent] {
        supportsStructuredEditing
            ? [.replaceSelection, .insertBefore, .insertAfter, .appendToSection]
            : [.replaceSelection]
    }

    var availableTaskModes: [TransformationTaskMode] {
        var modes: [TransformationTaskMode] = [.rewrite, .translate, .summarize, .expand, .polish]
        if hasReferenceContext {
            modes.append(.referenceAwareRewrite)
        }
        return modes
    }

    var availableTemplates: [PromptTemplate] {
        switch effectiveEditIntent {
        case .replaceSelection, .deleteSelection:
            return PromptTemplate.allPredefined
        case .insertBefore, .insertAfter, .appendToSection:
            return [.rewrite, .summarize, .expand]
        }
    }

    var effectiveEditIntent: HWPDocumentEditIntent {
        supportsStructuredEditing ? selectedEditIntent : .replaceSelection
    }

    var canDeleteSelection: Bool {
        supportsStructuredEditing && currentEditPreview != nil
    }

    var canReplayStructuredAudits: Bool {
        guard supportsStructuredEditing, currentSelection != nil, !isApplyingDocumentEdit else {
            return false
        }

        switch state {
        case .capturing, .streaming:
            return false
        default:
            return true
        }
    }

    var canExportCurrentResult: Bool {
        currentExportPayload != nil
    }

    var hasReferenceContext: Bool {
        !attachedReferences.isEmpty
    }

    var selectedReferenceChunks: [ReferenceChunk] {
        let chunks = attachedReferences.flatMap(\.chunks)
        if selectedReferenceChunkIDs.isEmpty {
            return chunks.filter { $0.order == 0 }
        }
        return chunks.filter { selectedReferenceChunkIDs.contains($0.id) }
    }

    var previewedReference: ReferenceDocument? {
        guard let previewingReferenceID else { return nil }
        return attachedReferences.first(where: { $0.id == previewingReferenceID })
    }

    var referenceFocusSuggestions: [ReferenceDocument] {
        guard let fragment = currentReferenceHandleFragment() else {
            return attachedReferences
        }
        guard !fragment.isEmpty else {
            return attachedReferences
        }
        return attachedReferences.filter { reference in
            referenceHandle(for: reference).contains(fragment.lowercased())
        }
    }

    var activeReferenceHandles: [String] {
        referenceFocusQuery
            .split(separator: " ")
            .filter { $0.hasPrefix("@") }
            .map(String.init)
    }

    var preparedReferenceSummaries: [PreparedReferenceSummary] {
        pendingReferenceBindings.map {
            PreparedReferenceSummary(
                id: $0.id,
                title: $0.title,
                handle: "@\($0.handle)"
            )
        }
    }

    var effectiveTaskMode: TransformationTaskMode {
        if selectedTaskMode.requiresReferenceContext && !hasReferenceContext {
            return .rewrite
        }
        return selectedTaskMode
    }

    var activeDocumentTitle: String? {
        resolvedDocumentTitle ?? currentDocumentSnapshot?.documentTitle ?? currentSelection?.sourceApp.windowTitle
    }

    var acceptButtonTitle: String {
        switch effectiveEditIntent {
        case .replaceSelection:
            return "Apply"
        case .insertBefore:
            return "Insert Before"
        case .insertAfter:
            return "Insert After"
        case .appendToSection:
            return "Append"
        case .deleteSelection:
            return "Delete"
        }
    }

    var acceptButtonIcon: String {
        switch effectiveEditIntent {
        case .replaceSelection:
            return "checkmark"
        case .insertBefore:
            return "arrow.up.to.line"
        case .insertAfter:
            return "arrow.down.to.line"
        case .appendToSection:
            return "text.append"
        case .deleteSelection:
            return "trash"
        }
    }

    // MARK: - Dependencies

    let environment: AppEnvironment
    let alertPresenter: any PopupAlertPresenting
    var currentTask: Task<Void, Never>?
    var selectionContextTask: Task<Void, Never>?
    var currentSelection: TextSelection?
    var currentSelectionReference: HWPDocumentSelectionReference?
    var currentDocumentSnapshot: HWPDocumentSnapshot?
    var currentFormatMode: FormatMode = .textOnly
    var suppressAutomaticReferenceTaskModePromotion = false

    init(
        environment: AppEnvironment,
        alertPresenter: any PopupAlertPresenting = SystemPopupAlertPresenter()
    ) {
        self.environment = environment
        self.alertPresenter = alertPresenter
        self.recentReferenceFocusQueries = Self.loadRecentReferenceFocusQueries()
        self.savedReferenceFocusPresets = Self.loadSavedReferenceFocusPresets()
        Task { @MainActor in
            await refreshStructuredEditAudits()
        }
    }

    // MARK: - Actions

    /// Select a prompt template and start transformation
    /// REQ-E-005: AC-E005-3 - selecting template initiates AI transformation
    func selectTemplate(_ template: PromptTemplate) {
        guard availableTemplates.contains(template) else { return }
        selectedTemplate = template
        selectedTaskMode = TransformationTaskMode.infer(from: template, hasReferences: hasReferenceContext)

        guard case .ready(let selection) = state else { return }

        // REQ-C-002: Warn for long text
        if selection.isLong {
            // Long text warning is handled by the view
            Self.logger.info("Long text warning: \(selection.characterCount) characters")
        }

        startTransformation(selection: selection, template: template)
    }

    func selectEditIntent(_ intent: HWPDocumentEditIntent) {
        guard availableEditIntents.contains(intent) else { return }
        selectedEditIntent = intent
        restoredStructuredAuditLabel = nil
        restoredStructuredAuditID = nil

        if !availableTemplates.contains(selectedTemplate) {
            selectedTemplate = defaultTemplate(for: intent)
        }

        updateCurrentEditPreview()
    }

    func selectTaskMode(_ taskMode: TransformationTaskMode) {
        guard availableTaskModes.contains(taskMode) else { return }

        selectedTaskMode = taskMode
        switch taskMode {
        case .translate:
            selectedTemplate = translationTemplateForCurrentLanguage()
        default:
            selectedTemplate = taskMode.defaultTemplate
        }
    }

    /// Confirm and inject the transformed text
    /// REQ-E-008: Inject transformed text back into source application
    /// Delegates to accept() which also records transformation history
    func confirmAndInject() {
        accept()
    }

    /// Retry the last transformation
    /// REQ-E-010, REQ-E-012: Retry available after completion or error
    func retry() {
        guard let selection = currentSelection else { return }

        switch state {
        case .error, .completed:
            startTransformation(selection: selection, template: selectedTemplate)
        default:
            break
        }
    }

    /// Reject AI result: dismiss without injection or history recording
    /// REQ-E-009: Reject discards result without injection
    func reject() {
        // Do NOT record in history -- user explicitly discarded the result
        dismiss()
    }

    /// Copy result to clipboard
    /// REQ-E-011: Copy-to-clipboard button with visual confirmation
    func copyToClipboard() {
        switch state {
        case .completed(let result):
            copyResultToClipboard(result.transformedText, showConfirmation: true)
        case .applied(let appliedState):
            guard let text = appliedState.edit.appliedText else { return }
            copyResultToClipboard(text, showConfirmation: true)
        default:
            return
        }
    }

    func exportCurrentResult() {
        guard let payload = currentExportPayload else { return }
        exportStatusMessage = nil

        Task { @MainActor in
            do {
                let exportedURL = try await environment.popupResultExportService.export(
                    text: payload.text,
                    suggestedFileName: payload.suggestedFileName
                )
                guard let exportedURL else { return }
                exportStatusMessage = "Exported \(exportedURL.lastPathComponent)"
                exportConfirmVisible = true
                Task {
                    try? await Task.sleep(for: .seconds(1))
                    exportConfirmVisible = false
                }
            } catch {
                exportStatusMessage = error.localizedDescription
                exportConfirmVisible = false
            }
        }
    }

    /// Builds the prompt template used for the actual API request.
    /// Translation templates honor the preferred target language setting.
    func requestTemplate(from template: PromptTemplate) -> PromptTemplate {
        Self.promptBuilder.requestTemplate(
            from: template,
            preferredLanguageCode: preferredLanguageCode()
        )
    }

    func requestTemplate(
        from template: PromptTemplate,
        intent: HWPDocumentEditIntent,
        sectionPath: [String]
    ) -> PromptTemplate {
        Self.promptBuilder.requestTemplate(
            from: template,
            intent: intent,
            sectionPath: sectionPath,
            preferredLanguageCode: preferredLanguageCode()
        )
    }

    func requestInputText(
        for selection: TextSelection,
        intent: HWPDocumentEditIntent,
        taskMode: TransformationTaskMode
    ) -> String {
        Self.promptBuilder.requestInputText(
            for: selection,
            intent: intent,
            taskMode: taskMode,
            context: .init(
                preferredLanguageCode: preferredLanguageCode(),
                activeDocumentTitle: activeDocumentTitle,
                referenceFocusQuery: referenceFocusQuery,
                attachedReferences: attachedReferences,
                selectedReferenceChunkIDs: selectedReferenceChunkIDs,
                currentEditPreview: currentEditPreview
            )
        )
    }

    private func preferredLanguageCode() -> String {
        UserDefaults.standard.string(forKey: SettingsStorageKey.preferredLanguage.rawValue) ?? "en"
    }

    private func preferredLanguageName() -> String {
        Self.promptBuilder.preferredLanguageName(from: preferredLanguageCode())
    }

    private var currentExportPayload: (text: String, suggestedFileName: String)? {
        let text: String
        switch state {
        case .completed(let result):
            text = result.transformedText
        case .applied(let appliedState):
            guard let appliedText = appliedState.edit.appliedText else { return nil }
            text = appliedText
        default:
            return nil
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return (trimmed, suggestedExportFileName())
    }

    private func suggestedExportFileName() -> String {
        let base = activeDocumentTitle?
            .replacingOccurrences(of: #"\.[A-Za-z0-9]+$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let documentPart = sanitizeFileComponent(base ?? "inline-ai")
        let taskPart = sanitizeFileComponent(effectiveTaskMode.displayName.lowercased())
        return "\(documentPart)-\(taskPart).txt"
    }

    private func sanitizeFileComponent(_ text: String) -> String {
        let normalized = text
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: #"[^a-z0-9\-_]+"#, with: "-", options: .regularExpression)
            .replacingOccurrences(of: #"-{2,}"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return normalized.isEmpty ? "inline-ai" : normalized
    }

    func defaultTemplate(for intent: HWPDocumentEditIntent) -> PromptTemplate {
        switch intent {
        case .replaceSelection, .insertBefore:
            return defaultTemplate()
        case .insertAfter, .appendToSection:
            return .expand
        case .deleteSelection:
            return defaultTemplate()
        }
    }

    func defaultTemplate() -> PromptTemplate {
        let templateID = UserDefaults.standard.string(forKey: SettingsStorageKey.defaultTemplateId.rawValue)
        return PromptTemplate.fromId(templateID ?? "") ?? .rewrite
    }

    func defaultTaskMode() -> TransformationTaskMode {
        TransformationTaskMode.infer(from: defaultTemplate(), hasReferences: false)
    }

    func translationTemplateForCurrentLanguage() -> PromptTemplate {
        switch preferredLanguageName() {
        case "Korean":
            return .translateEnToKo
        default:
            return .translateKoToEn
        }
    }

    func updateCurrentEditPreview() {
        guard let snapshot = currentDocumentSnapshot,
              let reference = currentSelectionReference else {
            currentEditPreview = nil
            return
        }

        let builder = HWPDocumentEditPreviewBuilder(snapshot: snapshot)
        currentEditPreview = builder.preview(intent: effectiveEditIntent, reference: reference)
    }

    func buildAppliedEdit(
        intent: HWPDocumentEditIntent,
        selection: TextSelection,
        appliedText: String?
    ) -> HWPDocumentAppliedEdit {
        let preview = currentEditPreview ?? HWPDocumentEditPreview(
            intent: intent,
            operation: fallbackOperation(for: intent),
            matchSource: .textSearch,
            sectionPath: resolvedSectionPath,
            anchorText: selection.rawText,
            targetText: selection.rawText,
            previousText: nil,
            nextText: nil,
            targetBlockIDs: []
        )

        return HWPDocumentAppliedEdit(
            preview: preview,
            appliedText: appliedText
        )
    }

    private func editIntentPromptLabel(_ intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "Replace Selection"
        case .insertBefore:
            return "Insert Before Selection"
        case .insertAfter:
            return "Insert After Selection"
        case .appendToSection:
            return "Append To Current Section"
        case .deleteSelection:
            return "Delete Selection"
        }
    }

    private func fallbackOperation(for intent: HWPDocumentEditIntent) -> HWPDocumentEditOperation {
        switch intent {
        case .replaceSelection:
            return .replaceBlocks
        case .insertBefore:
            return .insertBeforeBlock
        case .insertAfter:
            return .insertAfterBlock
        case .deleteSelection:
            return .deleteBlocks
        case .appendToSection:
            return .appendAfterBlock
        }
    }

}
