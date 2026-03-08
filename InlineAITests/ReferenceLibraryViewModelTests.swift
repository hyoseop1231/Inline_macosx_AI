import XCTest
@testable import InlineAI

@MainActor
final class ReferenceLibraryViewModelTests: XCTestCase {
    func testReloadBuildsPinnedImportedAndRecentSections() async throws {
        let service = ReferenceVaultService(persistenceEnabled: false)
        let imported = await service.upsertImportedDocument(
            title: "strategy.md",
            fileURL: URL(fileURLWithPath: "/tmp/strategy.md"),
            excerpt: "Roadmap",
            chunks: []
        )
        await service.setPinned(true, for: imported.id)
        _ = await service.upsertImportedDocument(
            title: "pricing.md",
            fileURL: URL(fileURLWithPath: "/tmp/pricing.md"),
            excerpt: "Pricing",
            chunks: []
        )
        _ = await service.upsertInferredDocument(
            title: "proposal.hwpx",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 51, windowTitle: "proposal.hwpx"),
            sectionPath: ["Overview"],
            filePathHint: "/tmp/proposal.hwpx"
        )

        let viewModel = ReferenceLibraryViewModel(referenceVaultService: service)
        viewModel.reload()
        try await waitUntil { !viewModel.isLoading && viewModel.hasDocuments }

        XCTAssertEqual(viewModel.pinnedRows.count, 1)
        XCTAssertEqual(viewModel.importedRows.count, 1)
        XCTAssertEqual(viewModel.recentRows.count, 1)
        XCTAssertEqual(viewModel.pinnedRows.first?.handle, "@strategy")
    }

    func testTogglePinnedMovesRowBetweenSections() async throws {
        let service = ReferenceVaultService(persistenceEnabled: false)
        let imported = await service.upsertImportedDocument(
            title: "notes.md",
            fileURL: URL(fileURLWithPath: "/tmp/notes.md"),
            excerpt: "Notes",
            chunks: []
        )

        let viewModel = ReferenceLibraryViewModel(referenceVaultService: service)
        viewModel.reload()
        try await waitUntil { !viewModel.isLoading && viewModel.importedRows.count == 1 }

        viewModel.togglePinned(imported.id)
        try await waitUntil { !viewModel.isLoading && viewModel.pinnedRows.count == 1 }

        XCTAssertTrue(viewModel.importedRows.isEmpty)
        XCTAssertEqual(viewModel.pinnedRows.first?.title, "notes.md")
    }

    func testCopyHandlePublishesFeedbackMessage() async throws {
        let service = ReferenceVaultService(persistenceEnabled: false)
        _ = await service.upsertImportedDocument(
            title: "notes.md",
            fileURL: URL(fileURLWithPath: "/tmp/notes.md"),
            excerpt: "Notes",
            chunks: []
        )

        var copiedHandle: String?
        let viewModel = ReferenceLibraryViewModel(
            referenceVaultService: service,
            copyHandleAction: { copiedHandle = $0 }
        )
        viewModel.reload()
        try await waitUntil { !viewModel.isLoading && viewModel.importedRows.count == 1 }

        guard let row = viewModel.importedRows.first else {
            XCTFail("Expected imported row")
            return
        }

        viewModel.copyHandle(row.id)

        XCTAssertEqual(copiedHandle, "@notes")
        XCTAssertEqual(viewModel.actionMessage, "Copied @notes")
    }

    func testImportReferenceDocumentAddsImportedRowAndFeedback() async throws {
        let service = ReferenceVaultService(persistenceEnabled: false)
        let importService = MockReferenceDocumentImportService()
        let fileURL = URL(fileURLWithPath: "/tmp/reference.md")
        importService.pickedURL = fileURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "reference.md",
                fileURL: fileURL,
                format: .plainText,
                extractedText: "Imported body text",
                chunks: [
                    ReferenceChunk(title: "reference.md", text: "Imported body text", sectionPath: ["Overview"], order: 0)
                ]
            )
        )

        let viewModel = ReferenceLibraryViewModel(
            referenceVaultService: service,
            documentImportService: importService
        )
        viewModel.importReferenceDocument()
        try await waitUntil {
            !viewModel.isImporting &&
            viewModel.importedRows.count == 1 &&
            viewModel.actionMessage == "Imported reference.md"
        }

        XCTAssertEqual(viewModel.importedRows.first?.title, "reference.md")
    }

    func testPreparePopupHandoffQueuesSelectedReferences() async throws {
        let service = ReferenceVaultService(persistenceEnabled: false)
        _ = await service.upsertImportedDocument(
            title: "strategy.md",
            fileURL: URL(fileURLWithPath: "/tmp/strategy.md"),
            excerpt: "Roadmap",
            chunks: []
        )
        let handoffService = PendingReferenceHandoffService()
        let viewModel = ReferenceLibraryViewModel(
            referenceVaultService: service,
            pendingReferenceHandoffService: handoffService
        )
        viewModel.reload()
        try await waitUntil { !viewModel.isLoading && viewModel.importedRows.count == 1 }

        guard let row = viewModel.importedRows.first else {
            XCTFail("Expected imported row")
            return
        }

        viewModel.toggleSelection(row.id)
        viewModel.draftFocusQuery = "@strategy roadmap"
        viewModel.draftPresetName = "Strategy Kit"
        viewModel.preparePopupHandoff()

        let handoff = try await waitForHandoff(in: handoffService)
        XCTAssertEqual(handoff?.references.map(\.handle), ["strategy"])
        XCTAssertEqual(handoff?.focusQuery, "@strategy roadmap")
        XCTAssertEqual(handoff?.presetName, "Strategy Kit")
        XCTAssertEqual(viewModel.actionMessage, "Prepared 1 references for the next popup")
    }

    func testSaveSelectedAsPresetPersistsToUserDefaults() async throws {
        let suiteName = "ReferenceLibraryViewModelTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = ReferenceVaultService(persistenceEnabled: false)
        _ = await service.upsertImportedDocument(
            title: "market-plan.md",
            fileURL: URL(fileURLWithPath: "/tmp/market-plan.md"),
            excerpt: "Launch plan",
            chunks: []
        )
        let viewModel = ReferenceLibraryViewModel(
            referenceVaultService: service,
            userDefaults: defaults
        )
        viewModel.reload()
        try await waitUntil { !viewModel.isLoading && viewModel.importedRows.count == 1 }

        guard let row = viewModel.importedRows.first else {
            XCTFail("Expected imported row")
            return
        }

        viewModel.toggleSelection(row.id)
        viewModel.draftFocusQuery = "@market-plan launch"
        viewModel.draftPresetName = "Launch Pack"
        viewModel.saveSelectedAsPreset()

        let presets = ReferenceFocusPresetStore.load(from: defaults)
        XCTAssertEqual(presets.first?.name, "Launch Pack")
        XCTAssertEqual(presets.first?.query, "@market-plan launch")
        XCTAssertEqual(presets.first?.references.map(\.handle), ["market-plan"])
    }

    func testApplySavedPresetToDraftLoadsSelectionAndQuery() async throws {
        let suiteName = "ReferenceLibraryViewModelTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = ReferenceVaultService(persistenceEnabled: false)
        let document = await service.upsertImportedDocument(
            title: "market-plan.md",
            fileURL: URL(fileURLWithPath: "/tmp/market-plan.md"),
            excerpt: "Launch plan",
            chunks: []
        )
        _ = ReferenceFocusPresetStore.upsert(
            name: "Launch Pack",
            query: "@market-plan launch",
            references: [ReferenceFocusPreset.ReferenceBinding(reference: document, handle: "market-plan")],
            into: defaults
        )

        let viewModel = ReferenceLibraryViewModel(
            referenceVaultService: service,
            userDefaults: defaults
        )
        viewModel.reload()
        try await waitUntil {
            !viewModel.isLoading &&
            viewModel.importedRows.count == 1 &&
            viewModel.savedReferenceFocusPresets.count == 1
        }

        guard let preset = viewModel.savedReferenceFocusPresets.first,
              let row = viewModel.importedRows.first else {
            XCTFail("Expected preset and row")
            return
        }

        viewModel.applySavedPresetToDraft(preset.id)

        XCTAssertEqual(viewModel.draftFocusQuery, "@market-plan launch")
        XCTAssertEqual(viewModel.draftPresetName, "Launch Pack")
        XCTAssertTrue(viewModel.isSelected(row.id))
    }

    func testDeleteSavedPresetRemovesItFromStore() async throws {
        let suiteName = "ReferenceLibraryViewModelTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = ReferenceVaultService(persistenceEnabled: false)
        let document = await service.upsertImportedDocument(
            title: "strategy.md",
            fileURL: URL(fileURLWithPath: "/tmp/strategy.md"),
            excerpt: "Roadmap",
            chunks: []
        )
        _ = ReferenceFocusPresetStore.upsert(
            name: "Strategy Kit",
            query: "@strategy roadmap",
            references: [ReferenceFocusPreset.ReferenceBinding(reference: document, handle: "strategy")],
            into: defaults
        )

        let viewModel = ReferenceLibraryViewModel(
            referenceVaultService: service,
            userDefaults: defaults
        )
        viewModel.reload()
        try await waitUntil { !viewModel.isLoading && viewModel.savedReferenceFocusPresets.count == 1 }

        guard let preset = viewModel.savedReferenceFocusPresets.first else {
            XCTFail("Expected preset")
            return
        }

        viewModel.deleteSavedPreset(preset.id)

        XCTAssertTrue(viewModel.savedReferenceFocusPresets.isEmpty)
        XCTAssertTrue(ReferenceFocusPresetStore.load(from: defaults).isEmpty)
    }

    func testFilteredSavedPresetsRespectSearchAndSort() async throws {
        let suiteName = "ReferenceLibraryViewModelTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = ReferenceVaultService(persistenceEnabled: false)
        let alpha = await service.upsertImportedDocument(
            title: "alpha.md",
            fileURL: URL(fileURLWithPath: "/tmp/alpha.md"),
            excerpt: "Alpha",
            chunks: []
        )
        let beta = await service.upsertImportedDocument(
            title: "beta.md",
            fileURL: URL(fileURLWithPath: "/tmp/beta.md"),
            excerpt: "Beta",
            chunks: []
        )
        ReferenceFocusPresetStore.save(
            [
                ReferenceFocusPreset(
                    name: "Beta Pack",
                    query: "@beta launch",
                    references: [ReferenceFocusPreset.ReferenceBinding(reference: beta, handle: "beta")]
                ),
                ReferenceFocusPreset(
                    name: "Alpha Bundle",
                    query: "@alpha outline",
                    references: [
                        ReferenceFocusPreset.ReferenceBinding(reference: alpha, handle: "alpha"),
                        ReferenceFocusPreset.ReferenceBinding(reference: beta, handle: "beta")
                    ]
                )
            ],
            to: defaults
        )

        let viewModel = ReferenceLibraryViewModel(
            referenceVaultService: service,
            userDefaults: defaults
        )
        viewModel.reload()
        try await waitUntil { !viewModel.isLoading && viewModel.savedReferenceFocusPresets.count == 2 }

        viewModel.presetSearchText = "alpha"
        XCTAssertEqual(viewModel.filteredSavedReferenceFocusPresets.map(\.name), ["Alpha Bundle"])

        viewModel.presetSearchText = ""
        viewModel.presetSortOrder = .alphabetical
        XCTAssertEqual(viewModel.filteredSavedReferenceFocusPresets.map(\.name), ["Alpha Bundle", "Beta Pack"])

        viewModel.presetSortOrder = .referenceCount
        XCTAssertEqual(viewModel.filteredSavedReferenceFocusPresets.first?.name, "Alpha Bundle")
    }

    private func waitUntil(
        timeout: Duration = .seconds(1),
        pollInterval: Duration = .milliseconds(10),
        _ condition: @escaping @MainActor () -> Bool
    ) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)

        while !condition() {
            if clock.now >= deadline {
                XCTFail("Timed out waiting for condition")
                throw CancellationError()
            }
            try await Task.sleep(for: pollInterval)
        }
    }

    private func waitForHandoff(
        in service: PendingReferenceHandoffService,
        timeout: Duration = .seconds(1),
        pollInterval: Duration = .milliseconds(10)
    ) async throws -> PendingReferenceHandoff? {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)

        while clock.now < deadline {
            if let handoff = await service.peek() {
                return handoff
            }
            try await Task.sleep(for: pollInterval)
        }

        XCTFail("Timed out waiting for handoff")
        return nil
    }
}
