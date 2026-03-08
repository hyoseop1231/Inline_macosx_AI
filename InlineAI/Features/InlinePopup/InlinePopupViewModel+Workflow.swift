import AppKit
import Foundation

extension InlinePopupViewModel {
    func activate() {
        cancelCurrentTask()
        cancelSelectionContextTask()

        resetWorkflowStateForActivation()
        Task { @MainActor in
            await refreshStructuredEditAudits()
        }

        Task {
            await captureText()
        }
    }

    func dismiss() {
        cancelCurrentTask()
        cancelSelectionContextTask()
        resetWorkflowStateForDismiss()
        Self.logger.info("Popup dismissed")
    }

    func accept() {
        guard case .completed(let result) = state,
              let selection = currentSelection else { return }

        let editIntent = effectiveEditIntent
        let selectionReference = currentSelectionReference ?? defaultSelectionReference(for: selection)

        if showInsertConfirmationEnabled && !alertPresenter.confirmEdit(intent: editIntent, previewText: result.transformedText) {
            return
        }

        isApplyingDocumentEdit = true
        appStatus = .processing
        structuredEditFailureMessage = nil
        Task {
            let injectionOutcome = await injectText(
                result.transformedText,
                selectionReference: selectionReference,
                editIntent: editIntent,
                context: selection.sourceApp,
                formatMode: currentFormatMode
            )

            isApplyingDocumentEdit = false

            guard injectionOutcome != .failed else {
                if currentFormatMode == .hwpxDirect {
                    await recordStructuredEditAudit(
                        outcome: .failed,
                        preview: buildAppliedEdit(intent: editIntent, selection: selection, appliedText: result.transformedText).preview,
                        detailMessage: structuredEditFailureMessage
                    )
                }
                appStatus = .error
                alertPresenter.presentEditFailure(intent: editIntent)
                return
            }

            let record = TransformationRecord.fromTransformation(
                originalText: result.originalText,
                resultText: result.transformedText,
                promptTemplate: result.promptTemplate,
                taskMode: effectiveTaskMode,
                sourceApp: selection.sourceApp,
                documentTitle: activeDocumentTitle,
                referenceTitles: attachedReferences.map(\.displayTitle)
            )
            await environment.historyService().add(record)

            if injectionOutcome == .hwpxStructured {
                structuredEditFailureMessage = nil
                let appliedState = AppliedDocumentEditState(
                    edit: buildAppliedEdit(
                        intent: editIntent,
                        selection: selection,
                        appliedText: result.transformedText
                    ),
                    result: result
                )
                await recordStructuredEditAudit(
                    outcome: .applied,
                    preview: appliedState.edit.preview,
                    detailMessage: result.transformedText
                )
                state = .applied(appliedState)
                appStatus = .idle
                return
            }

            dismiss()
        }
    }

    func deleteSelection() {
        guard supportsStructuredEditing, let selection = currentSelection else { return }
        let reference = currentSelectionReference ?? defaultSelectionReference(for: selection)

        if showInsertConfirmationEnabled &&
            !alertPresenter.confirmEdit(intent: .deleteSelection, previewText: selection.rawText) {
            return
        }

        isApplyingDocumentEdit = true
        appStatus = .processing
        structuredEditFailureMessage = nil

        Task {
            let deleted = await environment.hwpxMCPBridgeService.applyEdit(
                intent: .deleteSelection,
                reference: reference,
                text: nil,
                context: selection.sourceApp
            )

            isApplyingDocumentEdit = false

            guard deleted else {
                structuredEditFailureMessage = await environment.hwpxMCPBridgeService.lastFailureMessage()
                await recordStructuredEditAudit(
                    outcome: .failed,
                    preview: buildAppliedEdit(intent: .deleteSelection, selection: selection, appliedText: nil).preview,
                    detailMessage: structuredEditFailureMessage
                )
                appStatus = .error
                alertPresenter.presentEditFailure(intent: .deleteSelection)
                return
            }

            structuredEditFailureMessage = nil
            let appliedState = AppliedDocumentEditState(
                edit: buildAppliedEdit(
                    intent: .deleteSelection,
                    selection: selection,
                    appliedText: nil
                ),
                result: nil
            )
            await recordStructuredEditAudit(
                outcome: .applied,
                preview: appliedState.edit.preview,
                detailMessage: nil
            )
            state = .applied(appliedState)
            appStatus = .idle
        }
    }

    func undoLastAppliedEdit() {
        guard case .applied(let appliedState) = state else { return }

        isApplyingDocumentEdit = true
        appStatus = .processing
        structuredEditFailureMessage = nil

        Task {
            let undone = await environment.hwpxMCPBridgeService.undoLastEdit()
            isApplyingDocumentEdit = false

            guard undone else {
                structuredEditFailureMessage = await environment.hwpxMCPBridgeService.lastFailureMessage()
                await recordStructuredEditAudit(
                    outcome: .undoFailed,
                    preview: appliedState.edit.preview,
                    detailMessage: structuredEditFailureMessage
                )
                appStatus = .error
                alertPresenter.presentUndoFailure()
                return
            }

            structuredEditFailureMessage = nil
            await recordStructuredEditAudit(
                outcome: .undone,
                preview: appliedState.edit.preview,
                detailMessage: nil
            )
            appStatus = .idle
            if let result = appliedState.result {
                state = .completed(result)
            } else if let selection = currentSelection {
                state = .ready(selection)
            } else {
                dismiss()
            }
        }
    }

    func startTransformation(selection: TextSelection, template: PromptTemplate) {
        cancelCurrentTask()
        state = .streaming("")
        accumulatedText = ""
        appStatus = .processing
        structuredEditFailureMessage = nil
        currentFormatMode = formatMode(for: selection.sourceApp)

        currentTask = Task {
            guard let client = await environment.claudeAPIClient() else {
                state = .error(.noAPIKey)
                appStatus = .error
                return
            }

            let requestTemplate = requestTemplate(
                from: template,
                intent: effectiveEditIntent,
                sectionPath: resolvedSectionPath
            )
            let request = TextTransformRequest(
                selectedText: requestInputText(
                    for: selection,
                    intent: effectiveEditIntent,
                    taskMode: effectiveTaskMode
                ),
                promptTemplate: requestTemplate,
                formatMode: currentFormatMode
            )

            do {
                let stream = client.transform(request: request)
                for try await delta in stream {
                    guard !Task.isCancelled else { break }
                    accumulatedText += delta
                    state = .streaming(accumulatedText)
                }

                guard !Task.isCancelled else { return }

                let result = TextTransformResult(
                    transformedText: accumulatedText,
                    originalText: selection.rawText,
                    promptTemplate: template
                )
                state = .completed(result)
                appStatus = .idle

                if autoCopyToClipboardEnabled {
                    copyResultToClipboard(result.transformedText, showConfirmation: false)
                }

                Self.logger.info("Transformation completed")

            } catch let error as APIError {
                guard !Task.isCancelled else { return }
                state = .error(mapAPIError(error))
                appStatus = .error
            } catch {
                guard !Task.isCancelled else { return }
                state = .error(.networkError)
                appStatus = .error
            }
        }
    }

    func formatMode(for context: AppContext) -> FormatMode {
        guard context.isLikelyHWPDocumentContext else { return .textOnly }
        let enabled = UserDefaults.standard.object(forKey: SettingsStorageKey.hwpxDirectEditingEnabled.rawValue) as? Bool ?? true
        return enabled ? .hwpxDirect : .textOnly
    }

    func cancelCurrentTask() {
        currentTask?.cancel()
        currentTask = nil
    }

    func cancelSelectionContextTask() {
        selectionContextTask?.cancel()
        selectionContextTask = nil
    }

    func mapAPIError(_ error: APIError) -> PopupErrorType {
        switch error {
        case .invalidAPIKey:
            return .invalidAPIKey
        case .rateLimited:
            return .rateLimited
        case .serverError:
            return .serverError
        case .networkError:
            return .networkError
        case .invalidResponse:
            return .serverError
        case .noAPIKey:
            return .noAPIKey
        }
    }

    func copyResultToClipboard(_ text: String, showConfirmation: Bool) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)

        guard showConfirmation else { return }
        copyConfirmVisible = true
        Task {
            try? await Task.sleep(for: .seconds(1))
            copyConfirmVisible = false
        }
    }

    func captureText() async {
        do {
            if let selection = try await environment.accessibilityService.captureSelectedText() {
                prepareCapturedSelection(selection)
                currentSelection = selection
                state = .ready(selection)
                Self.logger.info("Text captured via AXUIElement")
                return
            }

            if let selection = try await environment.clipboardCaptureService.captureSelectedText() {
                prepareCapturedSelection(selection)
                currentSelection = selection
                state = .ready(selection)
                Self.logger.info("Text captured via clipboard fallback")
                return
            }

            currentSelection = nil
            currentFormatMode = .textOnly
            state = .error(.noSelection)
            Self.logger.info("No text selected")

        } catch let error as AccessibilityError {
            currentSelection = nil
            currentFormatMode = .textOnly
            switch error {
            case .permissionDenied:
                state = .error(.permissionDenied)
            default:
                state = .error(.noSelection)
            }
        } catch {
            currentSelection = nil
            currentFormatMode = .textOnly
            state = .error(.noSelection)
        }
    }

    func injectText(
        _ text: String,
        selectionReference: HWPDocumentSelectionReference,
        editIntent: HWPDocumentEditIntent,
        context: AppContext,
        formatMode: FormatMode
    ) async -> InjectionOutcome {
        if formatMode == .hwpxDirect {
            let hwpxSuccess = await environment.hwpxMCPBridgeService.applyEdit(
                intent: editIntent,
                reference: selectionReference,
                text: text,
                context: context
            )
            if hwpxSuccess {
                structuredEditFailureMessage = nil
                Self.logger.info("Text injected via HWPX MCP bridge with intent \(editIntent.rawValue, privacy: .public)")
                return .hwpxStructured
            }
            let reason = await environment.hwpxMCPBridgeService.lastFailureMessage() ?? "unknown"
            structuredEditFailureMessage = reason
            Self.logger.error("HWPX MCP bridge failed; falling back to AX/clipboard: \(reason, privacy: .public)")

            guard editIntent == .replaceSelection else {
                return .failed
            }
        }

        let axSuccess = try? await environment.textInjectionService.inject(text: text, into: context)
        if axSuccess == true {
            Self.logger.info("Text injected via AXUIElement")
            return .accessibility
        }

        let clipboardSuccess = (try? await environment.clipboardInjectionService.inject(text: text, into: context)) == true
        if clipboardSuccess {
            Self.logger.info("Text injected via clipboard fallback")
            return .clipboard
        }

        Self.logger.error("All text injection paths failed")
        return .failed
    }

    func prepareCapturedSelection(_ selection: TextSelection) {
        currentSelection = selection
        currentFormatMode = formatMode(for: selection.sourceApp)
        currentSelectionReference = defaultSelectionReference(for: selection)
        selectedEditIntent = .replaceSelection
        selectedTemplate = defaultTemplate()
        selectedTaskMode = TransformationTaskMode.infer(from: selectedTemplate, hasReferences: false)
        resolvedSectionPath = []
        resolvedDocumentTitle = nil
        isApplyingDocumentEdit = false
        isImportingReference = false
        currentEditPreview = nil
        currentDocumentSnapshot = nil
        attachedReferences = []
        selectedReferenceChunkIDs = []
        previewingReferenceID = nil
        referenceFocusQuery = ""
        referenceFocusPresetName = ""
        referenceImportErrorMessage = nil
        structuredEditFailureMessage = nil
        restoredStructuredAuditLabel = nil
        restoredStructuredAuditID = nil
        suppressAutomaticReferenceTaskModePromotion = false
        preparedReferenceHandoffLabel = nil
        pendingReferenceBindings = []
        pendingReferenceFocusQuery = ""
        pendingReferencePresetName = ""
        pendingReferenceTaskMode = nil
        refreshAttachedReferences(for: selection)
        prepareDocumentContext(for: selection)
        consumePendingReferenceHandoff(for: selection)
    }

    func prepareDocumentContext(for selection: TextSelection) {
        cancelSelectionContextTask()
        guard currentFormatMode == .hwpxDirect else {
            isResolvingDocumentContext = false
            return
        }

        isResolvingDocumentContext = true
        let expectedSelection = selection

        selectionContextTask = Task {
            let snapshot = await environment.hwpxMCPBridgeService.scanDocument(
                context: expectedSelection.sourceApp,
                options: .default
            )

            guard !Task.isCancelled,
                  currentSelection?.rawText == expectedSelection.rawText,
                  currentSelection?.sourceApp == expectedSelection.sourceApp else {
                return
            }

            currentDocumentSnapshot = snapshot
            resolvedDocumentTitle = snapshot?.documentTitle
            if let snapshot {
                let enrichedReference = enrichedSelectionReference(for: expectedSelection, snapshot: snapshot)
                currentSelectionReference = enrichedReference
                resolvedSectionPath = enrichedReference.preferredSectionPath
                refreshAttachedReferences(
                    for: expectedSelection,
                    documentTitle: snapshot.documentTitle,
                    filePathHint: snapshot.documentPath,
                    snapshot: snapshot
                )
            }
            updateCurrentEditPreview()
            isResolvingDocumentContext = false
        }
    }

    func defaultSelectionReference(for selection: TextSelection) -> HWPDocumentSelectionReference {
        HWPDocumentSelectionReference(
            selectedText: selection.rawText,
            contextRadius: 2
        )
    }

    func enrichedSelectionReference(
        for selection: TextSelection,
        snapshot: HWPDocumentSnapshot
    ) -> HWPDocumentSelectionReference {
        let runtimeResolver = HWPDocumentRuntimeAnchorResolver(snapshot: snapshot)
        if let runtimeReference = runtimeResolver.resolve(selection: selection, contextRadius: 2) {
            return runtimeReference
        }

        let baseReference = defaultSelectionReference(for: selection)
        let index = snapshot.makeIndex()
        let resolver = HWPDocumentSelectionResolver(index: index)

        guard let resolved = resolver.resolve(reference: baseReference) else {
            return baseReference
        }

        if resolved.matchedBlocks.count > 1,
           let first = resolved.matchedBlocks.first,
           let last = resolved.matchedBlocks.last {
            return HWPDocumentSelectionReference(
                range: HWPDocumentAnchorRange(start: first.anchor, end: last.anchor),
                selectedText: selection.rawText,
                preferredSectionPath: resolved.context.sectionPath,
                contextRadius: baseReference.contextRadius
            )
        }

        return HWPDocumentSelectionReference(
            preferredBlockID: resolved.primaryBlock.id,
            anchor: resolved.primaryBlock.anchor,
            selectedText: selection.rawText,
            preferredSectionPath: resolved.context.sectionPath,
            contextRadius: baseReference.contextRadius
        )
    }

    private func resetWorkflowStateForActivation() {
        state = .capturing
        isVisible = true
        accumulatedText = ""
        appStatus = .idle
        currentSelection = nil
        currentSelectionReference = nil
        currentFormatMode = .textOnly
        selectedTaskMode = defaultTaskMode()
        selectedEditIntent = .replaceSelection
        isResolvingDocumentContext = false
        isApplyingDocumentEdit = false
        isImportingReference = false
        resolvedSectionPath = []
        resolvedDocumentTitle = nil
        currentEditPreview = nil
        currentDocumentSnapshot = nil
        attachedReferences = []
        selectedReferenceChunkIDs = []
        previewingReferenceID = nil
        referenceFocusQuery = ""
        referenceFocusPresetName = ""
        referenceImportErrorMessage = nil
        structuredEditFailureMessage = nil
        exportStatusMessage = nil
        restoredStructuredAuditLabel = nil
        restoredStructuredAuditID = nil
        suppressAutomaticReferenceTaskModePromotion = false
        exportConfirmVisible = false
        preparedReferenceHandoffLabel = nil
    }

    private func resetWorkflowStateForDismiss() {
        state = .idle
        isVisible = false
        accumulatedText = ""
        copyConfirmVisible = false
        exportConfirmVisible = false
        currentSelection = nil
        currentSelectionReference = nil
        currentFormatMode = .textOnly
        selectedTaskMode = defaultTaskMode()
        appStatus = .idle
        selectedEditIntent = .replaceSelection
        isResolvingDocumentContext = false
        isApplyingDocumentEdit = false
        isImportingReference = false
        resolvedSectionPath = []
        resolvedDocumentTitle = nil
        currentEditPreview = nil
        currentDocumentSnapshot = nil
        attachedReferences = []
        selectedReferenceChunkIDs = []
        previewingReferenceID = nil
        referenceFocusQuery = ""
        referenceFocusPresetName = ""
        referenceImportErrorMessage = nil
        structuredEditFailureMessage = nil
        exportStatusMessage = nil
        restoredStructuredAuditLabel = nil
        restoredStructuredAuditID = nil
        suppressAutomaticReferenceTaskModePromotion = false
        preparedReferenceHandoffLabel = nil
    }
}
