import AppKit
import SwiftUI

// @MX:NOTE: InlinePopupView is the SwiftUI root view for the floating popup
// REQ-E-005: Prompt template list with keyboard navigation
// REQ-E-007: Streaming response display with auto-scroll
// REQ-E-008: Accept, REQ-E-009: Reject, REQ-E-012: Character count

/// Main popup view displayed in InlinePopupWindow
/// REQ-E-005, REQ-E-007, REQ-E-008, REQ-E-009, REQ-E-010, REQ-E-012, REQ-E-013, REQ-E-015
struct InlinePopupView: View {
    @Bindable var viewModel: InlinePopupViewModel
    @State private var referencePreviewSearchText = ""

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    var body: some View {
        VStack(spacing: 14) {
            popupHeader
            popupContent
        }
        .padding(16)
        .frame(width: 500)
        .frame(minHeight: 260)
        .background(popupBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 28, x: 0, y: 18)
        .sheet(
            isPresented: Binding(
                get: { viewModel.previewedReference != nil },
                set: { isPresented in
                    if !isPresented {
                        referencePreviewSearchText = ""
                        viewModel.closeReferencePreview()
                    }
                }
            )
        ) {
            if let reference = viewModel.previewedReference {
                referencePreviewSheet(reference: reference)
            }
        }
        .onKeyPress(.escape) {
            viewModel.dismiss()
            return .handled
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var popupContent: some View {
        switch viewModel.state {
        case .idle, .capturing:
            captureProgressView
        case .ready(let selection):
            readyView(selection: selection)
        case .streaming(let text):
            streamingView(text: text)
        case .completed(let result):
            completedView(result: result)
        case .applied(let appliedState):
            appliedView(appliedState: appliedState)
        case .error(let errorType):
            errorView(errorType: errorType)
        }
    }

    private var popupHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("Inline AI")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    popupPill(
                        text: stateDescriptor.label,
                        icon: stateDescriptor.icon,
                        tint: stateDescriptor.tint
                    )
                }

                Text(stateDescriptor.title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)

                Text(stateDescriptor.subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 8) {
                shortcutHint(key: "Esc", label: "Dismiss")

                if viewModel.isApplyingDocumentEdit {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Applying document edit")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                } else if case .ready = viewModel.state {
                    Text("Choose a command to start")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var captureProgressView: some View {
        sectionCard(
            title: "Capturing text",
            subtitle: "Reading the current selection from the active macOS app.",
            accent: Color(red: 0.16, green: 0.53, blue: 0.61)
        ) {
            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: 74, height: 74)

                    ProgressView()
                        .controlSize(.large)
                }

                VStack(spacing: 6) {
                    Text("Capturing text...")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))

                    Text("Accessibility first, clipboard fallback if needed.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 180)
        }
    }

    private func readyView(selection: TextSelection) -> some View {
        VStack(spacing: 12) {
            sectionCard(
                title: "Context",
                subtitle: "This is where the transformed text will be written back.",
                accent: Color(red: 0.19, green: 0.50, blue: 0.73)
            ) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        popupPill(
                            text: sourceAppLabel(for: selection.sourceApp),
                            icon: "app.badge",
                            tint: Color(red: 0.20, green: 0.47, blue: 0.71)
                        )
                        popupPill(
                            text: formatModeLabel(for: selection.sourceApp),
                            icon: formatModeIcon(for: selection.sourceApp),
                            tint: formatModeTint(for: selection.sourceApp)
                        )
                    }

                    if let title = sanitizedWindowTitle(selection.sourceApp.windowTitle) {
                        popupPill(
                            text: title,
                            icon: "macwindow",
                            tint: Color(red: 0.66, green: 0.45, blue: 0.21)
                        )
                    }

                    if let title = sanitizedWindowTitle(viewModel.resolvedDocumentTitle),
                       title != sanitizedWindowTitle(selection.sourceApp.windowTitle) {
                        popupPill(
                            text: title,
                            icon: "doc.text",
                            tint: Color(red: 0.21, green: 0.54, blue: 0.33)
                        )
                    }
                }
            }

            if viewModel.supportsStructuredEditing {
                structuredEditingView
                targetPreviewView
                structuredEditAuditTrailSection
            }

            taskModeView

            referenceContextView

            sectionCard(
                title: "Selected Text",
                subtitle: "Review the source before sending it to the model.",
                accent: Color(red: 0.16, green: 0.53, blue: 0.61),
                accessory: AnyView(CharacterCountLabel(characterCount: selection.characterCount))
            ) {
                ScrollView {
                    Text(selection.rawText)
                        .font(.system(size: 14, weight: .regular, design: .rounded))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .lineSpacing(4)
                }
                .frame(maxHeight: 120)

                if selection.isLong {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.orange)
                        Text("Long text may take longer and cost more tokens.")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.orange)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.orange.opacity(0.12))
                    )
                }
            }

            sectionCard(
                title: "Actions",
                subtitle: actionSubtitle,
                accent: Color(red: 0.72, green: 0.43, blue: 0.21)
            ) {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(viewModel.availableTemplates, id: \.id) { template in
                        templateButton(template)
                    }
                }
            }
        }
    }

    private func streamingView(text: String) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                popupPill(
                    text: viewModel.effectiveTaskMode.displayName,
                    icon: taskModeIcon(for: viewModel.effectiveTaskMode),
                    tint: taskModeTint(for: viewModel.effectiveTaskMode)
                )
                popupPill(
                    text: viewModel.selectedTemplate.displayName,
                    icon: templateIcon(for: viewModel.selectedTemplate),
                    tint: templateTint(for: viewModel.selectedTemplate)
                )
                if viewModel.supportsStructuredEditing {
                    popupPill(
                        text: editIntentLabel(for: viewModel.effectiveEditIntent),
                        icon: editIntentIcon(for: viewModel.effectiveEditIntent),
                        tint: editIntentTint(for: viewModel.effectiveEditIntent)
                    )
                }
                popupPill(
                    text: viewModel.streamingAnimationEnabled ? "Animated Stream" : "Instant Stream",
                    icon: viewModel.streamingAnimationEnabled ? "sparkles" : "text.append",
                    tint: Color(red: 0.17, green: 0.52, blue: 0.58)
                )
                Spacer()
                shortcutHint(key: "Esc", label: "Cancel")
            }

            sectionCard(
                title: "Streaming Result",
                subtitle: "The response is still arriving. You can stop at any time.",
                accent: templateTint(for: viewModel.selectedTemplate)
            ) {
                if text.isEmpty {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Waiting for response...")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }

                StreamingResultView(
                    text: text,
                    isAnimationEnabled: viewModel.streamingAnimationEnabled
                )
                .frame(minHeight: 150)
            }

            ButtonRowView(
                phase: .streaming,
                onAccept: {},
                onReject: {},
                onCancel: { viewModel.dismiss() },
                onCopy: {},
                onRetry: {}
            )
        }
    }

    private func completedView(result: TextTransformResult) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                popupPill(
                    text: viewModel.effectiveTaskMode.displayName,
                    icon: taskModeIcon(for: viewModel.effectiveTaskMode),
                    tint: taskModeTint(for: viewModel.effectiveTaskMode)
                )
                popupPill(
                    text: result.promptTemplate.displayName,
                    icon: templateIcon(for: result.promptTemplate),
                    tint: templateTint(for: result.promptTemplate)
                )
                if viewModel.supportsStructuredEditing {
                    popupPill(
                        text: editIntentLabel(for: viewModel.effectiveEditIntent),
                        icon: editIntentIcon(for: viewModel.effectiveEditIntent),
                        tint: editIntentTint(for: viewModel.effectiveEditIntent)
                    )
                }
                if viewModel.autoCopyToClipboardEnabled {
                    popupPill(
                        text: "Auto Copy On",
                        icon: "doc.on.clipboard",
                        tint: Color(red: 0.58, green: 0.39, blue: 0.20)
                    )
                }
                Spacer()
                shortcutHint(key: "Return", label: viewModel.acceptButtonTitle)
            }

            HStack(alignment: .top, spacing: 12) {
                comparisonCard(
                    title: "Original",
                    subtitle: "Captured source text",
                    accent: Color(red: 0.16, green: 0.47, blue: 0.60),
                    text: result.originalText
                )

                comparisonCard(
                    title: "Result",
                    subtitle: "Ready to inject back",
                    accent: templateTint(for: result.promptTemplate),
                    text: result.transformedText,
                    emphasis: true
                )
            }

            if let preview = viewModel.currentEditPreview, viewModel.supportsStructuredEditing {
                documentPatchReviewSection(
                    title: "Pending Document Patch",
                    subtitle: pendingPatchSubtitle(for: preview),
                    preview: preview,
                    appliedText: result.transformedText,
                    accent: Color(red: 0.21, green: 0.54, blue: 0.33),
                    failureMessage: viewModel.structuredEditFailureMessage
                )

                structuredEditAuditTrailSection
            }

            if let exportStatusMessage = viewModel.exportStatusMessage {
                popupInlineStatusRow(
                    title: "Export",
                    message: exportStatusMessage,
                    tint: viewModel.exportConfirmVisible
                        ? Color(red: 0.21, green: 0.54, blue: 0.33)
                        : Color(red: 0.73, green: 0.29, blue: 0.24)
                )
            }

            ButtonRowView(
                phase: .completed,
                onAccept: { viewModel.accept() },
                onReject: { viewModel.reject() },
                onCancel: { viewModel.dismiss() },
                onCopy: { viewModel.copyToClipboard() },
                onExport: { viewModel.exportCurrentResult() },
                onRetry: { viewModel.retry() },
                acceptButtonTitle: viewModel.acceptButtonTitle,
                acceptButtonIcon: viewModel.acceptButtonIcon,
                showsExportButton: viewModel.canExportCurrentResult,
                copyConfirmVisible: viewModel.copyConfirmVisible,
                exportConfirmVisible: viewModel.exportConfirmVisible
            )
        }
    }

    private func appliedView(appliedState: AppliedDocumentEditState) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                popupPill(
                    text: editIntentLabel(for: appliedState.edit.preview.intent),
                    icon: editIntentIcon(for: appliedState.edit.preview.intent),
                    tint: editIntentTint(for: appliedState.edit.preview.intent)
                )
                popupPill(
                    text: "Undo Ready",
                    icon: "arrow.uturn.backward",
                    tint: Color(red: 0.58, green: 0.39, blue: 0.20)
                )
                Spacer()
                shortcutHint(key: "Cmd+U", label: "Undo")
            }

            sectionCard(
                title: "Document Updated",
                subtitle: appliedMessage(for: appliedState.edit.preview.intent),
                accent: Color(red: 0.21, green: 0.54, blue: 0.33)
            ) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        popupPill(
                            text: appliedState.edit.preview.sectionPath.isEmpty
                                ? "Current Selection"
                                : appliedState.edit.preview.sectionPath.joined(separator: " > "),
                            icon: "point.3.connected.trianglepath.dotted",
                            tint: Color(red: 0.21, green: 0.54, blue: 0.33)
                        )
                        popupPill(
                            text: matchSourceLabel(for: appliedState.edit.preview.matchSource),
                            icon: matchSourceIcon(for: appliedState.edit.preview.matchSource),
                            tint: matchSourceTint(for: appliedState.edit.preview.matchSource)
                        )
                        popupPill(
                            text: rollbackScopeLabel(for: appliedState.edit.preview),
                            icon: "arrow.uturn.backward.circle",
                            tint: Color(red: 0.58, green: 0.39, blue: 0.20)
                        )
                    }

                    Text(appliedSummary(for: appliedState.edit))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            documentPatchReviewSection(
                title: "Applied Document Patch",
                subtitle: appliedPatchSubtitle(for: appliedState.edit.preview),
                preview: appliedState.edit.preview,
                appliedText: appliedState.edit.appliedText,
                accent: Color(red: 0.19, green: 0.47, blue: 0.73),
                failureMessage: viewModel.structuredEditFailureMessage
            )

            structuredEditAuditTrailSection

            if let exportStatusMessage = viewModel.exportStatusMessage {
                popupInlineStatusRow(
                    title: "Export",
                    message: exportStatusMessage,
                    tint: viewModel.exportConfirmVisible
                        ? Color(red: 0.21, green: 0.54, blue: 0.33)
                        : Color(red: 0.73, green: 0.29, blue: 0.24)
                )
            }

            ButtonRowView(
                phase: .applied,
                onAccept: {},
                onReject: {},
                onCancel: { viewModel.dismiss() },
                onCopy: { viewModel.copyToClipboard() },
                onExport: { viewModel.exportCurrentResult() },
                onRetry: {},
                onUndo: { viewModel.undoLastAppliedEdit() },
                showsCopyButton: appliedState.edit.appliedText != nil,
                showsExportButton: viewModel.canExportCurrentResult,
                copyConfirmVisible: viewModel.copyConfirmVisible,
                exportConfirmVisible: viewModel.exportConfirmVisible
            )
        }
    }

    private func errorView(errorType: PopupErrorType) -> some View {
        VStack(spacing: 12) {
            sectionCard(
                title: "Action Blocked",
                subtitle: "The workflow stopped before a result could be completed.",
                accent: Color(red: 0.73, green: 0.29, blue: 0.24)
            ) {
                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Color.red.opacity(0.12))
                            .frame(width: 74, height: 74)
                        Image(systemName: errorIcon(for: errorType))
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(Color.red)
                    }

                    VStack(spacing: 6) {
                        Text(errorType.userMessage)
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                            .multilineTextAlignment(.center)

                        Text(errorGuidance(for: errorType))
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    if errorType == .permissionDenied {
                        Button("Open System Settings") {
                            AccessibilityService.openAccessibilitySettings()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 180)
            }

            ButtonRowView(
                phase: .error,
                onAccept: {},
                onReject: {},
                onCancel: { viewModel.dismiss() },
                onCopy: {},
                onRetry: { viewModel.retry() }
            )
        }
    }

    // MARK: - Reusable UI

    private func popupInlineStatusRow(
        title: String,
        message: String,
        tint: Color
    ) -> some View {
        HStack(spacing: 8) {
            popupPill(
                text: title,
                icon: "square.and.arrow.down",
                tint: tint
            )
            Text(message)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
    }

    private var structuredEditingView: some View {
        sectionCard(
            title: "Document Command",
            subtitle: "Choose how the generated text should modify the HWP document structure.",
            accent: Color(red: 0.21, green: 0.54, blue: 0.33)
        ) {
            VStack(alignment: .leading, spacing: 10) {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(viewModel.availableEditIntents, id: \.rawValue) { intent in
                        editIntentButton(intent)
                    }
                }

                if viewModel.isResolvingDocumentContext {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Scanning HWP structure to anchor the current selection.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }

                if !viewModel.resolvedSectionPath.isEmpty {
                    popupPill(
                        text: viewModel.resolvedSectionPath.joined(separator: " > "),
                        icon: "point.3.connected.trianglepath.dotted",
                        tint: Color(red: 0.21, green: 0.54, blue: 0.33)
                    )
                }

                if let restoredStructuredAuditLabel = viewModel.restoredStructuredAuditLabel {
                    popupPill(
                        text: restoredStructuredAuditLabel,
                        icon: "clock.arrow.trianglehead.counterclockwise.rotate.90",
                        tint: Color(red: 0.58, green: 0.39, blue: 0.20)
                    )
                }

                if viewModel.canDeleteSelection {
                    Button(role: .destructive) {
                        viewModel.deleteSelection()
                    } label: {
                        Label("Delete Selection", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isApplyingDocumentEdit)
                }
            }
        }
    }

    private var taskModeView: some View {
        sectionCard(
            title: "Task Mode",
            subtitle: "Set the high-level writing objective before choosing a concrete prompt.",
            accent: Color(red: 0.58, green: 0.39, blue: 0.20)
        ) {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(viewModel.availableTaskModes, id: \.id) { taskMode in
                    taskModeButton(taskMode)
                }
            }
        }
    }

    private var referenceContextView: some View {
        sectionCard(
            title: "Reference Context",
            subtitle: "Attach files or choose specific chunks from the active document to ground the rewrite.",
            accent: Color(red: 0.21, green: 0.54, blue: 0.33)
        ) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Button {
                        viewModel.importReferenceDocument()
                    } label: {
                        Label(viewModel.isImportingReference ? "Importing..." : "Attach File", systemImage: "paperclip")
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isImportingReference || viewModel.isApplyingDocumentEdit)

                    if viewModel.isImportingReference {
                        ProgressView()
                            .controlSize(.small)
                    }

                    Spacer(minLength: 0)
                }

                HStack(spacing: 8) {
                    TextField("@reference keyword", text: $viewModel.referenceFocusQuery)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            viewModel.applyReferenceFocusQuery()
                        }

                    Button("Apply Focus") {
                        viewModel.applyReferenceFocusQuery()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.attachedReferences.isEmpty)

                    Button("Reset") {
                        viewModel.clearReferenceFocusQuery()
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.attachedReferences.isEmpty && viewModel.referenceFocusQuery.isEmpty)
                }

                Text("Use `@reference-name` plus keywords to explicitly narrow the active context.")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)

                if let preparedLabel = viewModel.preparedReferenceHandoffLabel {
                    HStack(spacing: 8) {
                        popupPill(
                            text: preparedLabel,
                            icon: "tray.and.arrow.down.fill",
                            tint: Color(red: 0.28, green: 0.36, blue: 0.18)
                        )
                        Button {
                            viewModel.clearPreparedReferenceHandoff()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        Spacer(minLength: 0)
                    }
                }

                if !viewModel.preparedReferenceSummaries.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(viewModel.preparedReferenceSummaries) { reference in
                                HStack(spacing: 6) {
                                    popupPill(
                                        text: "\(reference.handle) \(reference.title)",
                                        icon: "bookmark.fill",
                                        tint: Color(red: 0.41, green: 0.45, blue: 0.18)
                                    )
                                    Button {
                                        viewModel.removePreparedReference(reference.id)
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                if !viewModel.attachedReferences.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Reference handles")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)

                        ReferenceHandleSuggestionsRow(
                            suggestions: viewModel.referenceFocusSuggestions,
                            activeHandles: Set(viewModel.activeReferenceHandles),
                            handleProvider: { viewModel.referenceHandle(for: $0) },
                            onToggle: { viewModel.toggleReferenceHandle(for: $0) }
                        )
                    }
                }

                if !viewModel.recentReferenceFocusQueries.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Recent focus")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(viewModel.recentReferenceFocusQueries, id: \.self) { query in
                                    Button(query) {
                                        viewModel.applyRecentReferenceFocusQuery(query)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    TextField("Preset name", text: $viewModel.referenceFocusPresetName)
                        .textFieldStyle(.roundedBorder)

                    Button("Save Preset") {
                        viewModel.saveCurrentReferenceFocusPreset()
                    }
                    .buttonStyle(.bordered)
                    .disabled(
                        viewModel.referenceFocusQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                        viewModel.referenceFocusPresetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }

                if !viewModel.savedReferenceFocusPresets.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Saved presets")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(viewModel.savedReferenceFocusPresets, id: \.id) { preset in
                                    HStack(spacing: 4) {
                                        Button(preset.references.isEmpty ? preset.name : "\(preset.name) (\(preset.references.count))") {
                                            viewModel.applyReferenceFocusPreset(preset.id)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button(role: .destructive) {
                                            viewModel.deleteReferenceFocusPreset(preset.id)
                                        } label: {
                                            Image(systemName: "xmark")
                                        }
                                        .buttonStyle(.borderless)
                                        .controlSize(.small)
                                    }
                                    .padding(4)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(Color.white.opacity(0.05))
                                    )
                                }
                            }
                        }
                    }
                }

                if let error = viewModel.referenceImportErrorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.orange)
                        Text(error)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.orange)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.orange.opacity(0.12))
                    )
                }

                if viewModel.attachedReferences.isEmpty {
                    Text("No imported references yet. The active window is still used as lightweight context.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                ForEach(viewModel.attachedReferences, id: \.id) { reference in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            popupPill(
                                text: reference.displayTitle,
                                icon: referenceIcon(for: reference),
                                tint: Color(red: 0.21, green: 0.54, blue: 0.33)
                            )
                            if !reference.sectionPath.isEmpty {
                                popupPill(
                                    text: reference.sectionPath.joined(separator: " > "),
                                    icon: "point.3.connected.trianglepath.dotted",
                                    tint: Color(red: 0.19, green: 0.47, blue: 0.73)
                                )
                            }
                            Spacer(minLength: 0)
                            if !reference.chunks.isEmpty {
                                Text("\(viewModel.selectedReferenceChunkCount(for: reference.id))/\(reference.chunks.count) selected")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }
                            Button("Preview") {
                                viewModel.openReferencePreview(reference.id)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        if let excerpt = reference.excerpt {
                            Text(excerpt)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                                .lineLimit(4)
                                .textSelection(.enabled)
                        }

                        if !reference.chunks.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Selected chunks are injected into the next request.")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.secondary)

                                ForEach(reference.chunks.prefix(3), id: \.id) { chunk in
                                    referenceChunkButton(reference: reference, chunk: chunk)
                                }

                                if reference.chunks.count > 3 {
                                    Button("Browse all \(reference.chunks.count) chunks") {
                                        viewModel.openReferencePreview(reference.id)
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Color(red: 0.19, green: 0.47, blue: 0.73))
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var targetPreviewView: some View {
        sectionCard(
            title: "Target Preview",
            subtitle: targetPreviewSubtitle,
            accent: Color(red: 0.19, green: 0.47, blue: 0.73)
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if let failureMessage = viewModel.structuredEditFailureMessage,
                   !failureMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    structuredEditFailureBanner(message: failureMessage)
                }

                if let preview = viewModel.currentEditPreview {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            popupPill(
                                text: preview.sectionPath.isEmpty ? "Unscoped" : preview.sectionPath.joined(separator: " > "),
                                icon: "point.3.connected.trianglepath.dotted",
                                tint: Color(red: 0.19, green: 0.47, blue: 0.73)
                            )
                            popupPill(
                                text: matchSourceLabel(for: preview.matchSource),
                                icon: matchSourceIcon(for: preview.matchSource),
                                tint: matchSourceTint(for: preview.matchSource)
                            )
                        }

                        if let previousText = preview.previousText,
                           !previousText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            targetContextRow(
                                label: "Before",
                                text: previousText,
                                tint: Color.secondary.opacity(0.65)
                            )
                        }

                        targetContextRow(
                            label: "Anchor",
                            text: preview.anchorText,
                            tint: Color(red: 0.19, green: 0.47, blue: 0.73)
                        )

                        if let nextText = preview.nextText,
                           !nextText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            targetContextRow(
                                label: "After",
                                text: nextText,
                                tint: Color.secondary.opacity(0.65)
                            )
                        }
                    }
                } else if viewModel.isResolvingDocumentContext {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Resolving the exact destination block from the live document context.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.orange)
                        Text("Precise target matching is not ready yet. Replace mode is safest until the target is resolved.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.orange.opacity(0.12))
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var structuredEditAuditTrailSection: some View {
            if !viewModel.recentStructuredEditAudits.isEmpty {
                sectionCard(
                    title: "Recent HWP Actions",
                    subtitle: "The latest structured edit attempts, failures, and undo results.",
                    accent: Color(red: 0.58, green: 0.39, blue: 0.20)
            ) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(viewModel.recentStructuredEditAudits) { record in
                        structuredEditAuditRow(record)
                    }
                }
            }
        }
    }

    private func sectionCard<Content: View>(
        title: String,
        subtitle: String,
        accent: Color,
        accessory: AnyView? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(accent)
                            .frame(width: 4, height: 22)
                            .clipShape(Capsule())

                        Text(title)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                    }

                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                if let accessory {
                    accessory
                }
            }

            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground(accent: accent))
    }

    private func comparisonCard(
        title: String,
        subtitle: String,
        accent: Color,
        text: String,
        emphasis: Bool = false
    ) -> some View {
        sectionCard(
            title: title,
            subtitle: subtitle,
            accent: accent
        ) {
            ScrollView {
                Text(text)
                    .font(.system(size: 14, weight: emphasis ? .medium : .regular, design: .rounded))
                    .foregroundStyle(emphasis ? .primary : .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .lineSpacing(4)
            }
            .frame(minHeight: 150, maxHeight: 190)
        }
    }

    private func templateButton(_ template: PromptTemplate) -> some View {
        let tint = templateTint(for: template)
        return Button {
            viewModel.selectTemplate(template)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: templateIcon(for: template))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(tint.opacity(0.14))
                        )

                    Spacer(minLength: 0)

                    if viewModel.selectedTemplate == template {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(tint)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(template.displayName)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(templateSubtitle(for: template, intent: viewModel.effectiveEditIntent))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint.opacity(0.11))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(tint.opacity(0.24), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(templateSelectionDisabled)
    }

    private func taskModeButton(_ taskMode: TransformationTaskMode) -> some View {
        let tint = taskModeTint(for: taskMode)
        let isSelected = viewModel.selectedTaskMode == taskMode

        return Button {
            viewModel.selectTaskMode(taskMode)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: taskModeIcon(for: taskMode))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(tint.opacity(0.14))
                        )

                    Spacer(minLength: 0)

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(tint)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(taskMode.displayName)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(taskMode.subtitle)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint.opacity(isSelected ? 0.16 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(tint.opacity(isSelected ? 0.32 : 0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isApplyingDocumentEdit)
    }

    private func editIntentButton(_ intent: HWPDocumentEditIntent) -> some View {
        let tint = editIntentTint(for: intent)
        let isSelected = viewModel.selectedEditIntent == intent

        return Button {
            viewModel.selectEditIntent(intent)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: editIntentIcon(for: intent))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(tint.opacity(0.14))
                        )

                    Spacer(minLength: 0)

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(tint)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(editIntentLabel(for: intent))
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(editIntentSubtitle(for: intent))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint.opacity(isSelected ? 0.16 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(tint.opacity(isSelected ? 0.32 : 0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isApplyingDocumentEdit)
    }

    private func popupPill(text: String, icon: String, tint: Color) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: icon)
        }
        .font(.system(size: 11, weight: .semibold, design: .rounded))
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(tint.opacity(0.12))
        )
    }

    private func shortcutHint(key: String, label: String) -> some View {
        HStack(spacing: 6) {
            Text(key)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.white.opacity(0.12))
                )

            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    private func targetContextRow(label: String, text: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
            Text(text)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.primary)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
    }

    private func structuredEditAuditRow(_ record: StructuredEditAuditRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                popupPill(
                    text: structuredEditOutcomeLabel(record.outcome),
                    icon: structuredEditOutcomeIcon(record.outcome),
                    tint: structuredEditOutcomeTint(record.outcome)
                )
                popupPill(
                    text: editIntentLabel(for: record.intent),
                    icon: editIntentIcon(for: record.intent),
                    tint: editIntentTint(for: record.intent)
                )
                if let taskMode = record.taskMode {
                    popupPill(
                        text: taskMode.displayName,
                        icon: taskModeIcon(for: taskMode),
                        tint: taskModeTint(for: taskMode)
                    )
                }
                if !record.referenceBindings.isEmpty {
                    popupPill(
                        text: "Refs \(record.referenceBindings.count)",
                        icon: "books.vertical.fill",
                        tint: Color(red: 0.54, green: 0.42, blue: 0.2)
                    )
                }
                Spacer(minLength: 0)
                Button("Use Again") {
                    viewModel.restoreStructuredEditAudit(record.id)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.isApplyingDocumentEdit || !viewModel.supportsStructuredEditing)

                Button(record.intent == .deleteSelection ? "Replay Delete" : "Replay Full") {
                    viewModel.replayStructuredEditAudit(record.id, replayMode: .fullContext)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(!viewModel.canReplayStructuredAudits)

                if record.intent != .deleteSelection {
                    Button("Replay Current") {
                        viewModel.replayStructuredEditAudit(record.id, replayMode: .currentSelectionOnly)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(!viewModel.canReplayStructuredAudits)
                }

                Text(record.timestamp.formatted(.dateTime.hour().minute()))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            if viewModel.restoredStructuredAuditID == record.id {
                popupPill(
                    text: "Current setup source",
                    icon: "checkmark.circle.fill",
                    tint: Color(red: 0.21, green: 0.54, blue: 0.33)
                )
            }

            if let documentTitle = record.documentTitle {
                Text(documentTitle)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
            }

            let contextLine = record.sectionPath.isEmpty
                ? record.anchorText
                : "\(record.sectionPath.joined(separator: " > "))  |  \(record.anchorText)"
            Text(contextLine)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let detailMessage = record.detailMessage {
                Text(detailMessage)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(structuredEditOutcomeTint(record.outcome))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let previewText = record.previewText, !previewText.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Last Output")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text(previewText)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let referenceFocusQuery = record.referenceFocusQuery, !referenceFocusQuery.isEmpty {
                Text("Focus: \(referenceFocusQuery)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
    }

    private func documentPatchReviewSection(
        title: String,
        subtitle: String,
        preview: HWPDocumentEditPreview,
        appliedText: String?,
        accent: Color,
        failureMessage: String?
    ) -> some View {
        sectionCard(
            title: title,
            subtitle: subtitle,
            accent: accent
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    popupPill(
                        text: operationLabel(for: preview.operation),
                        icon: operationIcon(for: preview.operation),
                        tint: accent
                    )
                    popupPill(
                        text: patchDeltaLabel(preview: preview, appliedText: appliedText),
                        icon: "arrow.left.arrow.right",
                        tint: Color(red: 0.58, green: 0.39, blue: 0.20)
                    )
                    popupPill(
                        text: affectedBlocksLabel(for: preview),
                        icon: "square.stack.3d.down.right.fill",
                        tint: Color(red: 0.19, green: 0.47, blue: 0.73)
                    )
                }

                switch preview.intent {
                case .replaceSelection:
                    comparisonCard(
                        title: "Current Target",
                        subtitle: "Matched document content",
                        accent: Color.secondary.opacity(0.7),
                        text: preview.targetText ?? preview.anchorText
                    )

                    if let appliedText, !appliedText.isEmpty {
                        comparisonCard(
                            title: "Written Result",
                            subtitle: "Text that will be written into HWP",
                            accent: accent,
                            text: appliedText,
                            emphasis: true
                        )

                        patchDiffHighlights(
                            diff: HWPDocumentPatchDiff.between(
                                original: preview.targetText ?? preview.anchorText,
                                updated: appliedText
                            ),
                            accent: accent
                        )
                    }

                case .insertBefore, .insertAfter, .appendToSection:
                    targetContextRow(
                        label: "Anchor",
                        text: preview.anchorText,
                        tint: accent
                    )

                    if let appliedText, !appliedText.isEmpty {
                        comparisonCard(
                            title: "Inserted Text",
                            subtitle: "New paragraph content",
                            accent: accent,
                            text: appliedText,
                            emphasis: true
                        )
                    }

                case .deleteSelection:
                    comparisonCard(
                        title: "Removed Content",
                        subtitle: "Matched paragraph block(s)",
                        accent: Color.red.opacity(0.85),
                        text: preview.targetText ?? preview.anchorText
                    )
                }

                if let failureMessage,
                   !failureMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    structuredEditFailureBanner(message: failureMessage)
                }
            }
        }
    }

    @ViewBuilder
    private func patchDiffHighlights(diff: HWPDocumentPatchDiff, accent: Color) -> some View {
        if diff.hasChanges {
            VStack(alignment: .leading, spacing: 8) {
                Text("Changed fragment")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)

                if !diff.removedText.isEmpty {
                    targetContextRow(
                        label: "Removed",
                        text: diff.removedText,
                        tint: Color.red.opacity(0.85)
                    )
                }

                if !diff.insertedText.isEmpty {
                    targetContextRow(
                        label: "Inserted",
                        text: diff.insertedText,
                        tint: accent
                    )
                }
            }
        } else {
            popupPill(
                text: "No textual delta",
                icon: "equal.circle",
                tint: Color.secondary.opacity(0.75)
            )
        }
    }

    private func structuredEditFailureBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)

            VStack(alignment: .leading, spacing: 4) {
                Text("Structured edit failed")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.orange)

                Text(message)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.orange.opacity(0.12))
        )
    }

    private func cardBackground(accent: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.84))

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            accent.opacity(0.12),
                            Color.white.opacity(0.02),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    private var popupBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.ultraThinMaterial)

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.10, green: 0.22, blue: 0.24).opacity(0.18),
                            Color(red: 0.74, green: 0.57, blue: 0.26).opacity(0.14),
                            Color(red: 0.16, green: 0.43, blue: 0.58).opacity(0.14),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }

    // MARK: - Presentation Metadata

    private var stateDescriptor: (label: String, title: String, subtitle: String, icon: String, tint: Color) {
        if viewModel.isApplyingDocumentEdit {
            return (
                label: "Applying",
                title: "Writing the document change back to HWP",
                subtitle: "The structured edit is being applied to the target document.",
                icon: "arrow.triangle.2.circlepath.circle",
                tint: Color(red: 0.21, green: 0.54, blue: 0.33)
            )
        }

        switch viewModel.state {
        case .idle, .capturing:
            return (
                label: "Capturing",
                title: "Preparing inline transformation",
                subtitle: "Gathering the current selection before the command palette appears.",
                icon: "waveform.and.magnifyingglass",
                tint: Color(red: 0.19, green: 0.50, blue: 0.73)
            )

        case .ready:
            return (
                label: "Ready",
                title: "Choose how to transform the selected text",
                subtitle: "Review the source, confirm the destination context, and run a template.",
                icon: "sparkles.rectangle.stack",
                tint: Color(red: 0.16, green: 0.53, blue: 0.61)
            )

        case .streaming:
            return (
                label: "Streaming",
                title: "Generating the next version of the text",
                subtitle: "The response is live. You can monitor progress and cancel immediately.",
                icon: "bolt.horizontal.circle",
                tint: Color(red: 0.72, green: 0.43, blue: 0.21)
            )

        case .completed:
            return (
                label: "Review",
                title: "Compare the original and the result before insertion",
                subtitle: "Accept writes back to the source app. Reject discards the generated text.",
                icon: "checkmark.seal",
                tint: Color(red: 0.21, green: 0.54, blue: 0.33)
            )

        case .applied:
            return (
                label: "Applied",
                title: "The document change was written successfully",
                subtitle: "Review the exact patch and undo it immediately if the target was wrong.",
                icon: "checkmark.seal.fill",
                tint: Color(red: 0.21, green: 0.54, blue: 0.33)
            )

        case .error:
            return (
                label: "Error",
                title: "The inline workflow could not continue",
                subtitle: "Review the cause, retry if possible, or dismiss and return to the source app.",
                icon: "exclamationmark.octagon",
                tint: Color(red: 0.73, green: 0.29, blue: 0.24)
            )
        }
    }

    private var actionSubtitle: String {
        if viewModel.supportsStructuredEditing,
           viewModel.effectiveEditIntent != .replaceSelection,
           viewModel.currentEditPreview == nil {
            return "Structured insert commands unlock after the destination block is resolved."
        }

        if viewModel.effectiveTaskMode == .referenceAwareRewrite {
            return "Use the active document title and recent anchors to keep terminology and tone aligned."
        }

        if viewModel.effectiveEditIntent == .replaceSelection {
            return "Templates run immediately. Pick the transformation that matches your intent."
        }

        return "Templates generate new text that will be \(editIntentActionSummary(for: viewModel.effectiveEditIntent))."
    }

    private func pendingPatchSubtitle(for preview: HWPDocumentEditPreview) -> String {
        switch preview.intent {
        case .replaceSelection:
            return "This exact HWP target will be replaced if you apply the result."
        case .insertBefore:
            return "The generated text will be inserted immediately before this anchor paragraph."
        case .insertAfter:
            return "The generated text will be inserted immediately after this anchor paragraph."
        case .appendToSection:
            return "The generated text will be appended after the last block in this section."
        case .deleteSelection:
            return "The matched paragraph blocks will be removed."
        }
    }

    private func appliedPatchSubtitle(for preview: HWPDocumentEditPreview) -> String {
        switch preview.intent {
        case .replaceSelection:
            return "The matched HWP paragraph content was replaced. Undo is still available."
        case .insertBefore, .insertAfter, .appendToSection:
            return "The generated paragraph was written into the document. Undo is still available."
        case .deleteSelection:
            return "The matched paragraph block was removed from the document. Undo is still available."
        }
    }

    private func appliedMessage(for intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "The generated result has been written back to the matched HWP paragraph."
        case .insertBefore:
            return "A new paragraph was inserted before the matched HWP anchor."
        case .insertAfter:
            return "A new paragraph was inserted after the matched HWP anchor."
        case .appendToSection:
            return "A new paragraph was appended to the matched HWP section."
        case .deleteSelection:
            return "The matched HWP paragraph block was removed from the document."
        }
    }

    private func appliedSummary(for edit: HWPDocumentAppliedEdit) -> String {
        switch edit.preview.intent {
        case .replaceSelection:
            return "Target paragraph: \(edit.preview.anchorText)"
        case .insertBefore:
            return "Inserted before anchor: \(edit.preview.anchorText)"
        case .insertAfter:
            return "Inserted after anchor: \(edit.preview.anchorText)"
        case .appendToSection:
            return "Appended after the last block in the resolved section."
        case .deleteSelection:
            return "Deleted paragraph content: \(edit.preview.targetText ?? edit.preview.anchorText)"
        }
    }

    private func affectedBlocksLabel(for preview: HWPDocumentEditPreview) -> String {
        let count = max(preview.targetBlockIDs.count, 1)
        return count == 1 ? "1 block" : "\(count) blocks"
    }

    private func rollbackScopeLabel(for preview: HWPDocumentEditPreview) -> String {
        "Undo restores \(affectedBlocksLabel(for: preview))"
    }

    private func structuredEditOutcomeLabel(_ outcome: StructuredEditAuditRecord.Outcome) -> String {
        switch outcome {
        case .applied:
            return "Applied"
        case .failed:
            return "Failed"
        case .undone:
            return "Undone"
        case .undoFailed:
            return "Undo Failed"
        }
    }

    private func structuredEditOutcomeIcon(_ outcome: StructuredEditAuditRecord.Outcome) -> String {
        switch outcome {
        case .applied:
            return "checkmark.seal.fill"
        case .failed:
            return "xmark.octagon.fill"
        case .undone:
            return "arrow.uturn.backward.circle.fill"
        case .undoFailed:
            return "exclamationmark.arrow.trianglehead.2.clockwise.rotate.90"
        }
    }

    private func structuredEditOutcomeTint(_ outcome: StructuredEditAuditRecord.Outcome) -> Color {
        switch outcome {
        case .applied:
            return Color(red: 0.21, green: 0.54, blue: 0.33)
        case .failed:
            return Color(red: 0.73, green: 0.29, blue: 0.24)
        case .undone:
            return Color(red: 0.58, green: 0.39, blue: 0.20)
        case .undoFailed:
            return Color.orange
        }
    }

    private func operationLabel(for operation: HWPDocumentEditOperation) -> String {
        switch operation {
        case .replaceBlocks:
            return "Replace Blocks"
        case .insertBeforeBlock:
            return "Insert Before"
        case .insertAfterBlock:
            return "Insert After"
        case .deleteBlocks:
            return "Delete Blocks"
        case .appendAfterBlock:
            return "Append Section"
        }
    }

    private func operationIcon(for operation: HWPDocumentEditOperation) -> String {
        switch operation {
        case .replaceBlocks:
            return "rectangle.and.pencil.and.ellipsis"
        case .insertBeforeBlock:
            return "arrow.up.to.line"
        case .insertAfterBlock:
            return "arrow.down.to.line"
        case .deleteBlocks:
            return "trash"
        case .appendAfterBlock:
            return "text.append"
        }
    }

    private func patchDeltaLabel(preview: HWPDocumentEditPreview, appliedText: String?) -> String {
        let currentLength = (preview.targetText ?? preview.anchorText).count
        let newLength = (appliedText ?? "").count

        switch preview.intent {
        case .replaceSelection:
            let delta = newLength - currentLength
            if delta == 0 {
                return "Length unchanged"
            }
            return delta > 0 ? "+\(delta) chars" : "\(delta) chars"
        case .insertBefore, .insertAfter, .appendToSection:
            return "+\(newLength) chars"
        case .deleteSelection:
            return "-\(currentLength) chars"
        }
    }

    private func templateIcon(for template: PromptTemplate) -> String {
        switch template {
        case .rewrite:
            return "wand.and.stars"
        case .translateKoToEn, .translateEnToKo:
            return "globe"
        case .summarize:
            return "text.alignleft"
        case .expand:
            return "arrow.up.left.and.arrow.down.right"
        case .fixGrammar:
            return "checkmark.bubble"
        case .custom:
            return "slider.horizontal.3"
        }
    }

    private func taskModeIcon(for taskMode: TransformationTaskMode) -> String {
        switch taskMode {
        case .rewrite:
            return "wand.and.stars"
        case .translate:
            return "globe"
        case .summarize:
            return "text.alignleft"
        case .expand:
            return "arrow.up.left.and.arrow.down.right"
        case .polish:
            return "checkmark.bubble"
        case .referenceAwareRewrite:
            return "doc.text.magnifyingglass"
        }
    }

    private func taskModeTint(for taskMode: TransformationTaskMode) -> Color {
        switch taskMode {
        case .rewrite:
            return Color(red: 0.16, green: 0.53, blue: 0.61)
        case .translate:
            return Color(red: 0.74, green: 0.57, blue: 0.26)
        case .summarize:
            return Color(red: 0.19, green: 0.47, blue: 0.73)
        case .expand:
            return Color(red: 0.21, green: 0.54, blue: 0.33)
        case .polish:
            return Color(red: 0.73, green: 0.29, blue: 0.24)
        case .referenceAwareRewrite:
            return Color(red: 0.58, green: 0.39, blue: 0.20)
        }
    }

    private func referenceIcon(for reference: ReferenceDocument) -> String {
        switch reference.kind {
        case .activeDocument:
            return "doc.text"
        case .windowContext:
            return "macwindow"
        case .importedFile:
            return "paperclip"
        }
    }

    private func templateTint(for template: PromptTemplate) -> Color {
        switch template {
        case .rewrite:
            return Color(red: 0.16, green: 0.53, blue: 0.61)
        case .translateKoToEn:
            return Color(red: 0.74, green: 0.57, blue: 0.26)
        case .translateEnToKo:
            return Color(red: 0.63, green: 0.44, blue: 0.18)
        case .summarize:
            return Color(red: 0.19, green: 0.47, blue: 0.73)
        case .expand:
            return Color(red: 0.21, green: 0.54, blue: 0.33)
        case .fixGrammar:
            return Color(red: 0.73, green: 0.29, blue: 0.24)
        case .custom:
            return Color(red: 0.47, green: 0.49, blue: 0.52)
        }
    }

    private func templateSubtitle(for template: PromptTemplate, intent: HWPDocumentEditIntent) -> String {
        if intent != .replaceSelection {
            switch template {
            case .rewrite:
                return "Write new text that fits naturally at the insertion point."
            case .summarize:
                return "Add a compact summary or lead-in paragraph."
            case .expand:
                return "Add supporting detail or continuation text."
            case .translateKoToEn, .translateEnToKo:
                return "Translation is limited to replace mode."
            case .fixGrammar:
                return "Grammar-only fixes are limited to replace mode."
            case .custom:
                return "Run a custom prompt."
            }
        }

        switch template {
        case .rewrite:
            return "Improve clarity, flow, and readability."
        case .translateKoToEn:
            return "Translate Korean source into natural English."
        case .translateEnToKo:
            return "Translate English source into natural Korean."
        case .summarize:
            return "Compress the text while keeping key points."
        case .expand:
            return "Add detail, examples, and supporting context."
        case .fixGrammar:
            return "Correct spelling, punctuation, and grammar."
        case .custom:
            return "Run a custom prompt."
        }
    }

    private func editIntentLabel(for intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "Replace"
        case .insertBefore:
            return "Insert Before"
        case .insertAfter:
            return "Insert After"
        case .appendToSection:
            return "Append Section"
        case .deleteSelection:
            return "Delete"
        }
    }

    private func editIntentSubtitle(for intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "Overwrite the matched selection with the generated result."
        case .insertBefore:
            return "Keep the selection and add new text immediately above it."
        case .insertAfter:
            return "Keep the selection and add new text immediately below it."
        case .appendToSection:
            return "Add new text after the last block in the matched section."
        case .deleteSelection:
            return "Remove the matched paragraph blocks directly."
        }
    }

    private func editIntentIcon(for intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "arrow.left.arrow.right"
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

    private func editIntentTint(for intent: HWPDocumentEditIntent) -> Color {
        switch intent {
        case .replaceSelection:
            return Color(red: 0.16, green: 0.53, blue: 0.61)
        case .insertBefore:
            return Color(red: 0.19, green: 0.47, blue: 0.73)
        case .insertAfter:
            return Color(red: 0.72, green: 0.43, blue: 0.21)
        case .appendToSection:
            return Color(red: 0.21, green: 0.54, blue: 0.33)
        case .deleteSelection:
            return Color(red: 0.73, green: 0.29, blue: 0.24)
        }
    }

    private func editIntentActionSummary(for intent: HWPDocumentEditIntent) -> String {
        switch intent {
        case .replaceSelection:
            return "written over the current selection"
        case .insertBefore:
            return "inserted before the matched paragraph"
        case .insertAfter:
            return "inserted after the matched paragraph"
        case .appendToSection:
            return "appended to the matched section"
        case .deleteSelection:
            return "used to delete the matched paragraph"
        }
    }

    private var targetPreviewSubtitle: String {
        if viewModel.currentEditPreview != nil {
            return "This is the document block the current command will use as its anchor."
        }
        if viewModel.isResolvingDocumentContext {
            return "Scanning the HWP document to resolve a precise anchor."
        }
        return "No precise anchor is available yet. Non-replace commands stay conservative until this resolves."
    }

    private var templateSelectionDisabled: Bool {
        if viewModel.isApplyingDocumentEdit {
            return true
        }

        if viewModel.supportsStructuredEditing,
           viewModel.effectiveEditIntent != .replaceSelection,
           viewModel.currentEditPreview == nil {
            return true
        }

        return false
    }

    private func matchSourceLabel(for source: HWPDocumentSelectionMatchSource) -> String {
        switch source {
        case .preferredBlock:
            return "Block ID"
        case .anchorRange:
            return "Anchor Range"
        case .anchor:
            return "Anchor"
        case .textSearch:
            return "Text Match"
        case .sectionPathFallback:
            return "Section Fallback"
        }
    }

    private func matchSourceIcon(for source: HWPDocumentSelectionMatchSource) -> String {
        switch source {
        case .preferredBlock:
            return "number.square"
        case .anchorRange:
            return "text.append"
        case .anchor:
            return "location"
        case .textSearch:
            return "magnifyingglass"
        case .sectionPathFallback:
            return "list.bullet.indent"
        }
    }

    private func matchSourceTint(for source: HWPDocumentSelectionMatchSource) -> Color {
        switch source {
        case .preferredBlock, .anchor, .anchorRange:
            return Color(red: 0.21, green: 0.54, blue: 0.33)
        case .textSearch:
            return Color(red: 0.72, green: 0.43, blue: 0.21)
        case .sectionPathFallback:
            return Color.orange
        }
    }

    private func sourceAppLabel(for context: AppContext) -> String {
        let fallback = context.bundleID
            .split(separator: ".")
            .last
            .map(String.init) ?? context.bundleID
        return fallback.replacingOccurrences(of: "-", with: " ")
    }

    private func sanitizedWindowTitle(_ title: String?) -> String? {
        guard let title else { return nil }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func formatModeLabel(for context: AppContext) -> String {
        switch viewModel.formatMode(for: context) {
        case .textOnly:
            return "Text Injection"
        case .richText:
            return "Rich Text"
        case .hwpxDirect:
            return "HWPX Direct"
        }
    }

    private func formatModeIcon(for context: AppContext) -> String {
        switch viewModel.formatMode(for: context) {
        case .textOnly:
            return "text.cursor"
        case .richText:
            return "text.redaction"
        case .hwpxDirect:
            return "doc.text.magnifyingglass"
        }
    }

    private func formatModeTint(for context: AppContext) -> Color {
        switch viewModel.formatMode(for: context) {
        case .textOnly:
            return Color(red: 0.19, green: 0.47, blue: 0.73)
        case .richText:
            return Color(red: 0.58, green: 0.39, blue: 0.20)
        case .hwpxDirect:
            return Color(red: 0.21, green: 0.54, blue: 0.33)
        }
    }

    private func errorGuidance(for errorType: PopupErrorType) -> String {
        switch errorType {
        case .noSelection:
            return "Select a word, sentence, or paragraph in the source app and try again."
        case .permissionDenied:
            return "Accessibility access is required to capture and write text back into other apps."
        case .networkError:
            return "Check network connectivity before retrying the request."
        case .rateLimited:
            return "Wait a moment before retrying to avoid repeated request throttling."
        case .invalidAPIKey:
            return "Update the API key in Settings and rerun the command."
        case .serverError:
            return "The model backend returned an error. Retrying is usually safe."
        case .noAPIKey:
            return "Add a valid API key in Settings before using the inline workflow."
        }
    }

    /// Returns the appropriate SF Symbol for an error type
    private func errorIcon(for errorType: PopupErrorType) -> String {
        switch errorType {
        case .noSelection:
            return "text.cursor"
        case .permissionDenied:
            return "lock.shield"
        case .networkError, .serverError:
            return "wifi.exclamationmark"
        case .rateLimited:
            return "clock.arrow.circlepath"
        case .invalidAPIKey, .noAPIKey:
            return "key.slash"
        }
    }

    private func referencePreviewSheet(reference: ReferenceDocument) -> some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        popupPill(
                            text: reference.displayTitle,
                            icon: referenceIcon(for: reference),
                            tint: Color(red: 0.21, green: 0.54, blue: 0.33)
                        )
                        if !reference.sectionPath.isEmpty {
                            popupPill(
                                text: reference.sectionPath.joined(separator: " > "),
                                icon: "point.3.connected.trianglepath.dotted",
                                tint: Color(red: 0.19, green: 0.47, blue: 0.73)
                            )
                        }
                    }

                    Text("Review the imported or inferred context, then choose the exact chunks to inject into the next request.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 10) {
                    Button("Select All") {
                        viewModel.selectAllReferenceChunks(for: reference.id)
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Use First Only") {
                        viewModel.usePrimaryReferenceChunk(for: reference.id)
                    }
                    .buttonStyle(.bordered)

                    Spacer(minLength: 0)

                    Text("\(viewModel.selectedReferenceChunkCount(for: reference.id)) of \(reference.chunks.count) chunks selected")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                TextField("Search chunks", text: $referencePreviewSearchText)
                    .textFieldStyle(.roundedBorder)

                if let excerpt = reference.excerpt {
                    ScrollView {
                        Text(excerpt)
                            .font(.system(size: 13, weight: .regular, design: .rounded))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .lineSpacing(4)
                    }
                    .frame(maxHeight: 120)
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.06))
                    )
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(filteredReferenceChunks(for: reference), id: \.id) { chunk in
                            referenceChunkButton(reference: reference, chunk: chunk)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .padding(20)
            .frame(minWidth: 620, minHeight: 520, alignment: .topLeading)
            .navigationTitle("Reference Preview")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        referencePreviewSearchText = ""
                        viewModel.closeReferencePreview()
                    }
                }
            }
        }
    }

    private func filteredReferenceChunks(for reference: ReferenceDocument) -> [ReferenceChunk] {
        let query = referencePreviewSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return reference.chunks }

        return reference.chunks.filter { chunk in
            chunk.text.localizedCaseInsensitiveContains(query) ||
            chunk.sectionPath.joined(separator: " ").localizedCaseInsensitiveContains(query)
        }
    }

    private func referenceChunkButton(reference: ReferenceDocument, chunk: ReferenceChunk) -> some View {
        let isSelected = viewModel.isReferenceChunkSelected(chunk.id)

        return Button {
            viewModel.toggleReferenceChunk(chunk.id)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    popupPill(
                        text: "Chunk \(chunk.order + 1)",
                        icon: isSelected ? "checkmark.circle.fill" : "circle",
                        tint: isSelected ? Color(red: 0.21, green: 0.54, blue: 0.33) : Color.secondary
                    )
                    Spacer(minLength: 0)
                    if !chunk.sectionPath.isEmpty {
                        Text(chunk.sectionPath.joined(separator: " > "))
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Text(chunk.text)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill((isSelected ? Color(red: 0.21, green: 0.54, blue: 0.33) : Color.secondary).opacity(isSelected ? 0.14 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder((isSelected ? Color(red: 0.21, green: 0.54, blue: 0.33) : Color.secondary).opacity(0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .help("Toggle this chunk for reference-aware prompting")
    }
}

private struct ReferenceHandleSuggestionsRow: View {
    private struct SuggestionItem: Identifiable {
        let id: UUID
        let handle: String
        let icon: String
        let isActive: Bool
    }

    let suggestions: [ReferenceDocument]
    let activeHandles: Set<String>
    let handleProvider: (ReferenceDocument) -> String
    let onToggle: (UUID) -> Void

    var body: some View {
        let items = suggestions.map { reference in
            let handle = "@\(handleProvider(reference))"
            return SuggestionItem(
                id: reference.id,
                handle: handle,
                icon: referenceIcon(for: reference),
                isActive: activeHandles.contains(handle)
            )
        }

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items) { item in
                    if item.isActive {
                        Button {
                            onToggle(item.id)
                        } label: {
                            Label(item.handle, systemImage: item.icon)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                        }
                        .buttonStyle(BorderedProminentButtonStyle())
                        .controlSize(.small)
                    } else {
                        Button {
                            onToggle(item.id)
                        } label: {
                            Label(item.handle, systemImage: item.icon)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                        }
                        .buttonStyle(BorderedButtonStyle())
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    private func referenceIcon(for reference: ReferenceDocument) -> String {
        switch reference.kind {
        case .activeDocument:
            return "doc.text"
        case .windowContext:
            return "macwindow"
        case .importedFile:
            return "paperclip"
        }
    }
}
