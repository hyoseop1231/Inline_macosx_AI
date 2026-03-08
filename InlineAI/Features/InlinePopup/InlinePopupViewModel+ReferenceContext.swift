import Foundation

extension InlinePopupViewModel {
    func toggleReferenceChunk(_ chunkID: UUID) {
        if selectedReferenceChunkIDs.contains(chunkID) {
            selectedReferenceChunkIDs.remove(chunkID)
        } else {
            selectedReferenceChunkIDs.insert(chunkID)
        }
    }

    func isReferenceChunkSelected(_ chunkID: UUID) -> Bool {
        selectedReferenceChunkIDs.contains(chunkID)
    }

    func openReferencePreview(_ referenceID: UUID) {
        guard attachedReferences.contains(where: { $0.id == referenceID }) else { return }
        previewingReferenceID = referenceID
    }

    func closeReferencePreview() {
        previewingReferenceID = nil
    }

    func selectAllReferenceChunks(for referenceID: UUID) {
        guard let reference = attachedReferences.first(where: { $0.id == referenceID }) else { return }
        selectedReferenceChunkIDs.formUnion(reference.chunks.map(\.id))
    }

    func usePrimaryReferenceChunk(for referenceID: UUID) {
        guard let reference = attachedReferences.first(where: { $0.id == referenceID }),
              let primaryChunkID = reference.chunks.sorted(by: { $0.order < $1.order }).first?.id else {
            return
        }

        let referenceChunkIDs = Set(reference.chunks.map(\.id))
        selectedReferenceChunkIDs.subtract(referenceChunkIDs)
        selectedReferenceChunkIDs.insert(primaryChunkID)
    }

    func selectedReferenceChunkCount(for referenceID: UUID) -> Int {
        guard let reference = attachedReferences.first(where: { $0.id == referenceID }) else { return 0 }
        return reference.chunks.filter { selectedReferenceChunkIDs.contains($0.id) }.count
    }

    func referenceHandle(for reference: ReferenceDocument) -> String {
        let base = reference.displayTitle
            .replacingOccurrences(of: #"\.[A-Za-z0-9]+$"#, with: "", options: .regularExpression)
            .lowercased()
        let slug = base.replacingOccurrences(
            of: #"[^a-z0-9가-힣]+"#,
            with: "-",
            options: .regularExpression
        )
        return slug.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }

    func insertReferenceHandle(for referenceID: UUID) {
        guard let reference = attachedReferences.first(where: { $0.id == referenceID }) else { return }
        let handle = "@\(referenceHandle(for: reference))"

        if let range = referenceFocusQuery.range(
            of: #"@[^\s]*$"#,
            options: .regularExpression
        ) {
            referenceFocusQuery.replaceSubrange(range, with: handle)
        } else {
            let trimmed = referenceFocusQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            referenceFocusQuery = trimmed.isEmpty ? handle : "\(trimmed) \(handle)"
        }
    }

    func toggleReferenceHandle(for referenceID: UUID) {
        guard let reference = attachedReferences.first(where: { $0.id == referenceID }) else { return }
        let handle = "@\(referenceHandle(for: reference))"
        var tokens = referenceFocusQuery
            .split(separator: " ")
            .map(String.init)
            .filter { !$0.isEmpty }

        if let index = tokens.firstIndex(of: handle) {
            tokens.remove(at: index)
        } else {
            tokens.append(handle)
        }

        referenceFocusQuery = tokens.joined(separator: " ")
    }

    func isReferenceHandleActive(for referenceID: UUID) -> Bool {
        guard let reference = attachedReferences.first(where: { $0.id == referenceID }) else { return false }
        let handle = "@\(referenceHandle(for: reference))"
        return activeReferenceHandles.contains(handle)
    }

    func applyReferenceFocusQuery() {
        let trimmed = referenceFocusQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        applyReferenceFocusQuery(trimmed, persistHistory: true)
    }

    func removePreparedReference(_ referenceID: UUID) {
        guard let removedBinding = pendingReferenceBindings.first(where: { $0.id == referenceID }) else { return }

        pendingReferenceBindings.removeAll { $0.id == referenceID }
        attachedReferences.removeAll {
            $0.id == referenceID || removedBinding.matches($0) || referenceHandle(for: $0) == removedBinding.handle
        }

        referenceFocusQuery = sanitizedReferenceFocusQuery(removingHandles: [removedBinding.handle])
        if pendingReferenceBindings.isEmpty {
            preparedReferenceHandoffLabel = nil
            pendingReferenceFocusQuery = ""
            pendingReferencePresetName = ""
            if let pendingReferenceTaskMode, selectedTaskMode == pendingReferenceTaskMode {
                selectedTaskMode = hasReferenceContext ? .referenceAwareRewrite : defaultTaskMode()
            }
            pendingReferenceTaskMode = nil
            referenceFocusPresetName = ""
        }

        reselectDefaultReferenceChunks()
        let trimmed = referenceFocusQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && hasReferenceContext {
            applyReferenceFocusQuery(trimmed, persistHistory: false)
        }
    }

    func clearReferenceFocusQuery() {
        referenceFocusQuery = ""
        selectedReferenceChunkIDs = Set(defaultReferenceChunkIDs())
    }

    func applyRecentReferenceFocusQuery(_ query: String) {
        referenceFocusQuery = query
        applyReferenceFocusQuery()
    }

    func clearPreparedReferenceHandoff() {
        let removedHandles = pendingReferenceBindings.map(\.handle)
        let hadPreparedBindings = !pendingReferenceBindings.isEmpty
        if hadPreparedBindings {
            attachedReferences.removeAll { reference in
                pendingReferenceBindings.contains { binding in
                    binding.matches(reference) || referenceHandle(for: reference) == binding.handle
                }
            }
            referenceFocusQuery = sanitizedReferenceFocusQuery(removingHandles: removedHandles)
        }

        preparedReferenceHandoffLabel = nil
        pendingReferenceBindings = []
        pendingReferenceFocusQuery = ""
        pendingReferencePresetName = ""
        if let pendingReferenceTaskMode, selectedTaskMode == pendingReferenceTaskMode {
            selectedTaskMode = hasReferenceContext ? .referenceAwareRewrite : defaultTaskMode()
        }
        pendingReferenceTaskMode = nil
        referenceFocusPresetName = ""
        reselectDefaultReferenceChunks()

        let trimmed = referenceFocusQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && hasReferenceContext {
            applyReferenceFocusQuery(trimmed, persistHistory: false)
        }
    }

    func saveCurrentReferenceFocusPreset() {
        let query = referenceFocusQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = referenceFocusPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, !name.isEmpty else { return }

        let preset = ReferenceFocusPreset(
            name: name,
            query: query,
            references: referenceBindingsForCurrentPreset()
        )
        var presets = savedReferenceFocusPresets.filter { $0.name.caseInsensitiveCompare(name) != .orderedSame }
        presets.insert(preset, at: 0)
        if presets.count > 8 {
            presets = Array(presets.prefix(8))
        }

        savedReferenceFocusPresets = presets
        referenceFocusPresetName = ""
        persistSavedReferenceFocusPresets()
    }

    func applyReferenceFocusPreset(_ presetID: UUID) {
        guard let preset = savedReferenceFocusPresets.first(where: { $0.id == presetID }) else { return }
        Task { @MainActor in
            if !preset.references.isEmpty {
                let resolvedReferences = await resolveAttachedReferences(for: preset.references)
                if !resolvedReferences.isEmpty {
                    attachedReferences = Array(resolvedReferences.prefix(3))
                    reselectDefaultReferenceChunks()
                }
            }

            referenceFocusQuery = preset.query
            applyReferenceFocusQuery()
        }
    }

    func deleteReferenceFocusPreset(_ presetID: UUID) {
        savedReferenceFocusPresets.removeAll { $0.id == presetID }
        persistSavedReferenceFocusPresets()
    }

    func importReferenceDocument() {
        guard case .ready = state else { return }
        referenceImportErrorMessage = nil
        isImportingReference = true

        Task {
            guard let url = environment.documentImportService.pickDocumentURL() else {
                isImportingReference = false
                return
            }

            do {
                let imported = try await environment.documentImportService.importDocument(at: url)
                let reference = await environment.referenceVaultService().upsertImportedDocument(
                    title: imported.title,
                    fileURL: imported.fileURL,
                    excerpt: imported.extractedText,
                    chunks: imported.chunks
                )
                mergeAttachedReference(reference)
                if selectedTaskMode == .rewrite {
                    selectedTaskMode = .referenceAwareRewrite
                }
            } catch {
                referenceImportErrorMessage = error.localizedDescription
            }

            isImportingReference = false
        }
    }

    func refreshAttachedReferences(
        for selection: TextSelection,
        documentTitle: String? = nil,
        filePathHint: String? = nil,
        snapshot: HWPDocumentSnapshot? = nil
    ) {
        let resolvedTitle = (documentTitle ?? resolvedDocumentTitle ?? selection.sourceApp.windowTitle)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let resolvedTitle, !resolvedTitle.isEmpty else {
            attachedReferences = []
            if selectedTaskMode.requiresReferenceContext {
                selectedTaskMode = .rewrite
            }
            return
        }

        Task {
            let baseReference = await environment.referenceVaultService().upsertInferredDocument(
                title: resolvedTitle,
                sourceApp: selection.sourceApp,
                sectionPath: resolvedSectionPath,
                filePathHint: filePathHint
            )
            let storedReference = enrichInferredReference(baseReference, snapshot: snapshot)
            let recentReferences = await environment.referenceVaultService().getRecentDocuments(limit: 3)
            let pendingReferences = pendingReferenceBindings.isEmpty
                ? []
                : await environment.referenceVaultService().resolveDocuments(
                    matching: pendingReferenceBindings,
                    limit: 3
                )
            guard currentSelection?.rawText == selection.rawText,
                  currentSelection?.sourceApp == selection.sourceApp else {
                return
            }

            if suppressAutomaticReferenceTaskModePromotion {
                attachedReferences.removeAll()
                selectedReferenceChunkIDs.removeAll()
                previewingReferenceID = nil
                return
            }

            var merged: [ReferenceDocument] = []
            for candidate in pendingReferences where !merged.contains(where: { $0.id == candidate.id }) {
                merged.append(candidate)
            }
            if !merged.contains(where: { $0.id == storedReference.id }) {
                merged.append(storedReference)
            }
            for candidate in recentReferences where !merged.contains(where: { $0.id == candidate.id }) {
                merged.append(candidate)
            }
            attachedReferences = Array(merged.prefix(3))
            reselectDefaultReferenceChunks()

            if !pendingReferenceFocusQuery.isEmpty {
                referenceFocusQuery = pendingReferenceFocusQuery
                applyReferenceFocusQuery()
            }
            if !pendingReferencePresetName.isEmpty {
                referenceFocusPresetName = pendingReferencePresetName
            }
            if let pendingReferenceTaskMode {
                selectedTaskMode = pendingReferenceTaskMode
            }

            if hasReferenceContext,
               selectedTaskMode == .rewrite,
               currentFormatMode == .hwpxDirect,
               !suppressAutomaticReferenceTaskModePromotion {
                selectedTaskMode = .referenceAwareRewrite
            }
        }
    }

    func mergeAttachedReference(_ reference: ReferenceDocument) {
        var merged = [reference]
        for candidate in attachedReferences where !merged.contains(where: { $0.id == candidate.id }) {
            merged.append(candidate)
        }
        attachedReferences = Array(merged.prefix(3))
        reselectDefaultReferenceChunks()
    }

    func reselectDefaultReferenceChunks() {
        let selectedIDs = Set(defaultReferenceChunkIDs())
        if selectedReferenceChunkIDs.isEmpty {
            selectedReferenceChunkIDs = selectedIDs
            return
        }

        let validIDs = Set(attachedReferences.flatMap(\.chunks).map(\.id))
        selectedReferenceChunkIDs = selectedReferenceChunkIDs.intersection(validIDs)
        if selectedReferenceChunkIDs.isEmpty {
            selectedReferenceChunkIDs = selectedIDs
        }

        if let previewingReferenceID,
           !attachedReferences.contains(where: { $0.id == previewingReferenceID }) {
            self.previewingReferenceID = nil
        }
    }

    func defaultReferenceChunkIDs() -> [UUID] {
        let allChunks = attachedReferences.flatMap(\.chunks)
        let fallbackIDs = attachedReferences.compactMap { reference in
            reference.chunks.sorted(by: { $0.order < $1.order }).first?.id
        }

        guard let query = currentSelection?.rawText,
              !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return fallbackIDs
        }

        let rankedIDs = environment.referenceRankingService.rankChunkIDs(
            from: allChunks,
            query: query,
            limit: min(max(allChunks.count, 1), 3)
        )
        return rankedIDs.isEmpty ? fallbackIDs : rankedIDs
    }

    func referenceBindingsForCurrentPreset() -> [ReferenceFocusPreset.ReferenceBinding] {
        let activeHandles = Set(activeReferenceHandles.map { String($0.dropFirst()) })
        let referencesToSave: [ReferenceDocument]
        if activeHandles.isEmpty {
            referencesToSave = attachedReferences
        } else {
            referencesToSave = attachedReferences.filter { activeHandles.contains(referenceHandle(for: $0)) }
        }

        return Array(referencesToSave.prefix(3)).map {
            ReferenceFocusPreset.ReferenceBinding(reference: $0, handle: referenceHandle(for: $0))
        }
    }

    func consumePendingReferenceHandoff(for selection: TextSelection) {
        Task { @MainActor in
            guard let handoff = await environment.pendingReferenceHandoffService().consume(),
                  currentSelection?.rawText == selection.rawText,
                  currentSelection?.sourceApp == selection.sourceApp else {
                return
            }

            pendingReferenceBindings = handoff.references
            pendingReferenceFocusQuery = handoff.focusQuery
            pendingReferencePresetName = handoff.presetName
            pendingReferenceTaskMode = handoff.taskMode
            preparedReferenceHandoffLabel = handoff.presetName.isEmpty
                ? "Prepared from Library (\(handoff.references.count))"
                : "Prepared from Library: \(handoff.presetName)"

            refreshAttachedReferences(
                for: selection,
                documentTitle: resolvedDocumentTitle,
                filePathHint: currentDocumentSnapshot?.documentPath,
                snapshot: currentDocumentSnapshot
            )
        }
    }

    func resolveAttachedReferences(
        for bindings: [ReferenceFocusPreset.ReferenceBinding]
    ) async -> [ReferenceDocument] {
        guard !bindings.isEmpty else { return [] }

        var resolved: [ReferenceDocument] = []
        var unresolved: [ReferenceFocusPreset.ReferenceBinding] = []

        for binding in bindings {
            if let localMatch = attachedReferences.first(where: {
                binding.matches($0) || referenceHandle(for: $0) == binding.handle
            }),
               !resolved.contains(where: { $0.id == localMatch.id }) {
                resolved.append(localMatch)
            } else {
                unresolved.append(binding)
            }
        }

        if !unresolved.isEmpty {
            let remoteMatches = await environment.referenceVaultService().resolveDocuments(
                matching: unresolved,
                limit: max(3 - resolved.count, 0)
            )
            for document in remoteMatches where !resolved.contains(where: { $0.id == document.id }) {
                resolved.append(document)
            }
        }

        return resolved
    }

    func currentReferenceHandleFragment() -> String? {
        guard let range = referenceFocusQuery.range(
            of: #"@[^\s]*$"#,
            options: .regularExpression
        ) else {
            return nil
        }
        return String(referenceFocusQuery[range]).dropFirst().lowercased()
    }

    func sanitizedReferenceFocusQuery(removingHandles handles: [String]) -> String {
        guard !handles.isEmpty else {
            return referenceFocusQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let handlesToRemove = Set(handles.map { "@\($0.lowercased())" })
        let filteredTokens = referenceFocusQuery
            .split(separator: " ")
            .map(String.init)
            .filter { token in
                !handlesToRemove.contains(token.lowercased())
            }

        return filteredTokens.joined(separator: " ")
    }

    func persistRecentReferenceFocusQuery(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var recent = recentReferenceFocusQueries.filter { $0 != trimmed }
        recent.insert(trimmed, at: 0)
        if recent.count > 5 {
            recent = Array(recent.prefix(5))
        }
        recentReferenceFocusQueries = recent
        UserDefaults.standard.set(recent, forKey: SettingsStorageKey.recentReferenceFocusQueries.rawValue)
    }

    static func loadRecentReferenceFocusQueries() -> [String] {
        let stored = UserDefaults.standard.stringArray(forKey: SettingsStorageKey.recentReferenceFocusQueries.rawValue) ?? []
        return stored.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    func persistSavedReferenceFocusPresets() {
        ReferenceFocusPresetStore.save(savedReferenceFocusPresets)
    }

    static func loadSavedReferenceFocusPresets() -> [ReferenceFocusPreset] {
        ReferenceFocusPresetStore.load()
    }

    func applyReferenceFocusQuery(_ trimmed: String, persistHistory: Bool) {
        guard !trimmed.isEmpty else {
            selectedReferenceChunkIDs = Set(defaultReferenceChunkIDs())
            return
        }

        let handles = trimmed
            .split(separator: " ")
            .filter { $0.hasPrefix("@") }
            .map { $0.dropFirst().lowercased() }
            .filter { !$0.isEmpty }
        let keywords = trimmed
            .split(separator: " ")
            .filter { !$0.hasPrefix("@") }
            .map(String.init)
        let keywordQuery = keywords.joined(separator: " ")

        let candidateReferences: [ReferenceDocument]
        if handles.isEmpty {
            candidateReferences = attachedReferences
        } else {
            candidateReferences = attachedReferences.filter { reference in
                let title = reference.displayTitle.lowercased()
                let referenceHandle = referenceHandle(for: reference)
                let section = reference.sectionPath.joined(separator: " ").lowercased()
                return handles.allSatisfy { token in
                    title.contains(token) || section.contains(token) || referenceHandle.contains(token)
                }
            }
        }

        let candidateChunks = candidateReferences.flatMap(\.chunks)
        guard !candidateChunks.isEmpty else { return }

        let selectedIDs: [UUID]
        if keywordQuery.isEmpty {
            selectedIDs = candidateReferences.compactMap { reference in
                reference.chunks.sorted(by: { $0.order < $1.order }).first?.id
            }
        } else {
            let ranked = environment.referenceRankingService.rankChunkIDs(
                from: candidateChunks,
                query: keywordQuery,
                limit: min(max(candidateChunks.count, 1), 3)
            )
            selectedIDs = ranked.isEmpty
                ? candidateReferences.compactMap { $0.chunks.sorted(by: { $0.order < $1.order }).first?.id }
                : ranked
        }

        selectedReferenceChunkIDs = Set(selectedIDs)
        if persistHistory {
            persistRecentReferenceFocusQuery(trimmed)
        }
    }

    func chunksForPrompt(from reference: ReferenceDocument) -> [ReferenceChunk] {
        let selected = reference.chunks.filter { selectedReferenceChunkIDs.contains($0.id) }
        if !selected.isEmpty {
            return selected.sorted { $0.order < $1.order }
        }
        if !reference.chunks.isEmpty {
            return [reference.chunks[0]]
        }
        if let excerpt = reference.excerpt {
            return [
                ReferenceChunk(
                    title: reference.displayTitle,
                    text: excerpt,
                    sectionPath: reference.sectionPath,
                    order: 0
                )
            ]
        }
        return []
    }

    func enrichInferredReference(
        _ reference: ReferenceDocument,
        snapshot: HWPDocumentSnapshot?
    ) -> ReferenceDocument {
        guard let snapshot else { return reference }
        let chunkingService = ReferenceChunkingService()
        let sourceText = inferredReferenceText(from: snapshot)
        guard !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return reference
        }

        var enriched = reference
        enriched.excerpt = sourceText
        enriched.chunks = chunkingService.makeChunks(
            from: sourceText,
            title: reference.displayTitle,
            preferredSectionPath: reference.sectionPath,
            maxChunkLength: 280
        )
        return enriched
    }

    func inferredReferenceText(from snapshot: HWPDocumentSnapshot) -> String {
        let sectionBlocks: [HWPDocumentBlock]
        if !resolvedSectionPath.isEmpty {
            sectionBlocks = snapshot.blocks.filter { block in
                block.headingPath == resolvedSectionPath || block.headingPath.starts(with: resolvedSectionPath)
            }
        } else {
            sectionBlocks = []
        }

        let candidateBlocks = sectionBlocks.isEmpty ? Array(snapshot.blocks.prefix(8)) : Array(sectionBlocks.prefix(8))
        let text = candidateBlocks
            .map(\.text)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n\n")
        return text.isEmpty ? snapshot.plainText : text
    }
}
