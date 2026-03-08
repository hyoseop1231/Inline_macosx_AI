import Foundation

extension InlinePopupViewModel {
    func restoreStructuredEditAudit(_ recordID: UUID) {
        guard supportsStructuredEditing,
              let record = recentStructuredEditAudits.first(where: { $0.id == recordID }),
              record.intent == .deleteSelection || availableEditIntents.contains(record.intent) else {
            return
        }

        Task { @MainActor in
            await applyStructuredEditAudit(record, replayMode: .fullContext)
        }
    }

    func replayStructuredEditAudit(
        _ recordID: UUID,
        replayMode: StructuredAuditReplayMode = .fullContext
    ) {
        guard supportsStructuredEditing,
              canReplayStructuredAudits,
              let record = recentStructuredEditAudits.first(where: { $0.id == recordID }),
              record.intent == .deleteSelection || availableEditIntents.contains(record.intent) else {
            return
        }

        Task { @MainActor in
            await applyStructuredEditAudit(record, replayMode: replayMode)

            guard currentSelection != nil else { return }
            if record.intent == .deleteSelection {
                deleteSelection()
                return
            }

            guard let selection = currentSelection else { return }
            startTransformation(selection: selection, template: selectedTemplate)
        }
    }

    func refreshStructuredEditAudits() async {
        recentStructuredEditAudits = await environment.structuredEditAuditService().getRecent(limit: 5)
    }

    func applyStructuredEditAudit(
        _ record: StructuredEditAuditRecord,
        replayMode: StructuredAuditReplayMode
    ) async {
        structuredEditFailureMessage = nil
        restoredStructuredAuditID = record.id
        restoredStructuredAuditLabel = record.documentTitle.map {
            "Restored from audit: \($0)"
        } ?? "Restored from audit"
        suppressAutomaticReferenceTaskModePromotion = (replayMode == .currentSelectionOnly)

        if record.intent != .deleteSelection {
            selectedEditIntent = record.intent
        }

        if replayMode == .fullContext, !record.referenceBindings.isEmpty {
            let resolvedReferences = await resolveAttachedReferences(for: record.referenceBindings)
            if !resolvedReferences.isEmpty {
                var merged: [ReferenceDocument] = []
                for reference in resolvedReferences where !merged.contains(where: { $0.id == reference.id }) {
                    merged.append(reference)
                }
                for reference in attachedReferences
                where reference.kind != .importedFile && !merged.contains(where: { $0.id == reference.id }) {
                    merged.append(reference)
                }
                attachedReferences = Array(merged.prefix(3))
            }
        } else if replayMode == .currentSelectionOnly, !record.referenceBindings.isEmpty {
            attachedReferences.removeAll { reference in
                reference.kind == .importedFile ||
                    record.referenceBindings.contains { binding in
                        binding.matches(reference) || referenceHandle(for: reference) == binding.handle
                    }
            }
        }

        if replayMode == .fullContext {
            referenceFocusQuery = record.referenceFocusQuery ?? ""
            referenceFocusPresetName = record.referenceFocusPresetName ?? ""
        } else {
            referenceFocusQuery = ""
            referenceFocusPresetName = ""
        }

        if let taskMode = record.taskMode {
            let resolvedTaskMode: TransformationTaskMode
            if replayMode == .currentSelectionOnly && taskMode.requiresReferenceContext {
                resolvedTaskMode = .rewrite
            } else if taskMode.requiresReferenceContext && !hasReferenceContext {
                resolvedTaskMode = .rewrite
            } else {
                resolvedTaskMode = taskMode
            }
            selectTaskMode(resolvedTaskMode)
        } else if replayMode == .fullContext && hasReferenceContext && selectedTaskMode == .rewrite {
            selectedTaskMode = .referenceAwareRewrite
        }

        if let template = PromptTemplate.fromId(record.templateID ?? ""),
           availableTemplates.contains(template) {
            selectedTemplate = template
        } else if !availableTemplates.contains(selectedTemplate) {
            selectedTemplate = defaultTemplate(for: record.intent)
        }

        let trimmedFocusQuery = referenceFocusQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedFocusQuery.isEmpty {
            reselectDefaultReferenceChunks()
        } else {
            applyReferenceFocusQuery(trimmedFocusQuery, persistHistory: false)
        }

        updateCurrentEditPreview()
    }

    func recordStructuredEditAudit(
        outcome: StructuredEditAuditRecord.Outcome,
        preview: HWPDocumentEditPreview,
        detailMessage: String?
    ) async {
        let record = StructuredEditAuditRecord(
            outcome: outcome,
            intent: preview.intent,
            taskMode: effectiveTaskMode,
            templateID: selectedTemplate.id,
            documentTitle: activeDocumentTitle,
            sectionPath: preview.sectionPath,
            anchorText: preview.targetText ?? preview.anchorText,
            referenceFocusQuery: referenceFocusQuery,
            referenceFocusPresetName: referenceFocusPresetName,
            referenceBindings: referenceBindingsForCurrentPreset(),
            previewText: detailMessage ?? preview.targetText ?? preview.anchorText,
            detailMessage: detailMessage
        )
        await environment.structuredEditAuditService().add(record)
        await refreshStructuredEditAudits()
    }
}
