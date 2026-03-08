import XCTest
@testable import InlineAI

@MainActor
final class InlinePopupViewModelWorkflowTests: XCTestCase {
    private let showInsertConfirmationKey = SettingsStorageKey.showInsertConfirmation.rawValue
    private let recentReferenceFocusQueriesKey = SettingsStorageKey.recentReferenceFocusQueries.rawValue
    private let savedReferenceFocusPresetsKey = SettingsStorageKey.savedReferenceFocusPresets.rawValue

    func testRetryDoesNothingAfterFailedRecaptureClearsPreviousSelection() async throws {
        let selection = TextSelection(
            rawText: "First selection",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 11, windowTitle: "draft.txt")
        )
        let accessibility = MockTextCapturing(results: [.success(selection), .success(nil)])
        let clipboard = MockTextCapturing(results: [.success(nil)])
        let environment = AppEnvironment(
            accessibilityService: accessibility,
            clipboardCaptureService: clipboard,
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            historyService: MockTransformationHistoryServiceActor()
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.activate()
        try await waitUntil {
            if case .error(.noSelection) = viewModel.state { return true }
            return false
        }

        viewModel.retry()
        try await Task.sleep(for: .milliseconds(50))

        if case .error(.noSelection) = viewModel.state {
            XCTAssertTrue(true)
        } else {
            XCTFail("Retry should not restart transformation after capture failed")
        }
    }

    func testAcceptDoesNotRecordHistoryOrDismissWhenInjectionFails() async throws {
        let originalValue = UserDefaults.standard.object(forKey: showInsertConfirmationKey)
        defer { restore(originalValue, forKey: showInsertConfirmationKey) }
        UserDefaults.standard.set(false, forKey: showInsertConfirmationKey)

        let selection = TextSelection(
            rawText: "Before",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 22, windowTitle: "note.hwpx")
        )
        let accessibility = MockTextCapturing(results: [.success(selection)])
        let primaryInjection = MockTextInjecting(results: [false])
        let clipboardInjection = MockTextInjecting(results: [false])
        let history = MockTransformationHistoryServiceActor()
        let alerts = MockPopupAlertPresenter()
        let hwpxBridge = MockHWPXDirectEditing(editResults: [false], failureMessage: "Bridge could not match the target paragraph.")
        let environment = AppEnvironment(
            accessibilityService: accessibility,
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: primaryInjection,
            clipboardInjectionService: clipboardInjection,
            hwpxMCPBridgeService: hwpxBridge,
            historyService: history
        )
        let viewModel = InlinePopupViewModel(environment: environment, alertPresenter: alerts)

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }
        viewModel.state = .completed(
            TextTransformResult(
                transformedText: "After",
                originalText: "Before",
                promptTemplate: .rewrite
            )
        )

        viewModel.accept()
        try await waitUntil {
            viewModel.appStatus == .error && alerts.editFailureIntents.count == 1
        }

        let records = await history.getAll()
        XCTAssertTrue(viewModel.isVisible)
        XCTAssertTrue(records.isEmpty)
        XCTAssertEqual(primaryInjection.injectCallCount, 1)
        XCTAssertEqual(clipboardInjection.injectCallCount, 1)
        XCTAssertEqual(alerts.editFailureIntents, [.replaceSelection])
        XCTAssertEqual(viewModel.structuredEditFailureMessage, "Bridge could not match the target paragraph.")
        XCTAssertEqual(viewModel.recentStructuredEditAudits.first?.outcome, .failed)
        if case .completed(let result) = viewModel.state {
            XCTAssertEqual(result.transformedText, "After")
        } else {
            XCTFail("Completed result should remain available after injection failure")
        }
    }

    func testAcceptRecordsHistoryAfterFallbackInjectionSucceeds() async throws {
        let originalValue = UserDefaults.standard.object(forKey: showInsertConfirmationKey)
        defer { restore(originalValue, forKey: showInsertConfirmationKey) }
        UserDefaults.standard.set(false, forKey: showInsertConfirmationKey)

        let selection = TextSelection(
            rawText: "Before",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 33, windowTitle: "note.txt")
        )
        let accessibility = MockTextCapturing(results: [.success(selection)])
        let primaryInjection = MockTextInjecting(results: [false])
        let clipboardInjection = MockTextInjecting(results: [true])
        let history = MockTransformationHistoryServiceActor()
        let environment = AppEnvironment(
            accessibilityService: accessibility,
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: primaryInjection,
            clipboardInjectionService: clipboardInjection,
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            historyService: history
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }
        viewModel.state = .completed(
            TextTransformResult(
                transformedText: "After",
                originalText: "Before",
                promptTemplate: .rewrite
            )
        )

        viewModel.accept()
        try await waitUntil { !viewModel.isVisible }

        let records = await history.getAll()
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.resultText, "After")
        XCTAssertEqual(primaryInjection.injectCallCount, 1)
        XCTAssertEqual(clipboardInjection.injectCallCount, 1)
    }

    func testAcceptUsesStructuredInsertIntentForHWPWithoutFallbackInjection() async throws {
        let originalValue = UserDefaults.standard.object(forKey: showInsertConfirmationKey)
        defer { restore(originalValue, forKey: showInsertConfirmationKey) }
        UserDefaults.standard.set(false, forKey: showInsertConfirmationKey)

        let selection = TextSelection(
            rawText: "기존 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 44, windowTitle: "proposal.hwpx")
        )
        let accessibility = MockTextCapturing(results: [.success(selection)])
        let primaryInjection = MockTextInjecting(results: [false])
        let clipboardInjection = MockTextInjecting(results: [false])
        let history = MockTransformationHistoryServiceActor()
        let hwpxBridge = MockHWPXDirectEditing(editResults: [true], failureMessage: "stale failure", documentSnapshot: nil)
        let environment = AppEnvironment(
            accessibilityService: accessibility,
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: primaryInjection,
            clipboardInjectionService: clipboardInjection,
            hwpxMCPBridgeService: hwpxBridge,
            historyService: history
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.selectEditIntent(.insertAfter)
        viewModel.state = .completed(
            TextTransformResult(
                transformedText: "추가 문단",
                originalText: selection.rawText,
                promptTemplate: .expand
            )
        )

        viewModel.accept()
        try await waitUntil {
            if case .applied = viewModel.state { return true }
            return false
        }

        let records = await history.getAll()
        let applyEditCallCount = await hwpxBridge.applyEditCallCount
        let replaceCallCount = await hwpxBridge.replaceCallCount
        let lastEditIntent = await hwpxBridge.lastEditIntent
        let lastEditText = await hwpxBridge.lastEditText

        XCTAssertEqual(applyEditCallCount, 1)
        XCTAssertEqual(replaceCallCount, 0)
        XCTAssertEqual(lastEditIntent, .insertAfter)
        XCTAssertEqual(lastEditText, "추가 문단")
        XCTAssertEqual(primaryInjection.injectCallCount, 0)
        XCTAssertEqual(clipboardInjection.injectCallCount, 0)
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.resultText, "추가 문단")
        XCTAssertTrue(viewModel.isVisible)
        XCTAssertNil(viewModel.structuredEditFailureMessage)
        XCTAssertEqual(viewModel.recentStructuredEditAudits.first?.outcome, .applied)
        if case .applied(let appliedState) = viewModel.state {
            XCTAssertEqual(appliedState.edit.preview.intent, .insertAfter)
            XCTAssertEqual(appliedState.edit.appliedText, "추가 문단")
        } else {
            XCTFail("Structured edit should remain visible in applied state")
        }
    }

    func testDeleteSelectionUsesStructuredDeleteIntentAndDoesNotRecordHistory() async throws {
        let originalValue = UserDefaults.standard.object(forKey: showInsertConfirmationKey)
        defer { restore(originalValue, forKey: showInsertConfirmationKey) }
        UserDefaults.standard.set(false, forKey: showInsertConfirmationKey)

        let selection = TextSelection(
            rawText: "삭제 대상 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 55, windowTitle: "report.hwpx")
        )
        let accessibility = MockTextCapturing(results: [.success(selection)])
        let primaryInjection = MockTextInjecting(results: [false])
        let clipboardInjection = MockTextInjecting(results: [false])
        let history = MockTransformationHistoryServiceActor()
        let hwpxBridge = MockHWPXDirectEditing(
            editResults: [false],
            failureMessage: "Delete failed because the resolved block no longer exists.",
            documentSnapshot: nil
        )
        let alerts = MockPopupAlertPresenter()
        let environment = AppEnvironment(
            accessibilityService: accessibility,
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: primaryInjection,
            clipboardInjectionService: clipboardInjection,
            hwpxMCPBridgeService: hwpxBridge,
            historyService: history
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: alerts
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.deleteSelection()
        try await waitUntil { viewModel.appStatus == .error }

        let records = await history.getAll()
        let applyEditCallCount = await hwpxBridge.applyEditCallCount
        let lastEditIntent = await hwpxBridge.lastEditIntent
        let lastEditText = await hwpxBridge.lastEditText

        XCTAssertEqual(applyEditCallCount, 1)
        XCTAssertEqual(lastEditIntent, .deleteSelection)
        XCTAssertNil(lastEditText)
        XCTAssertEqual(primaryInjection.injectCallCount, 0)
        XCTAssertEqual(clipboardInjection.injectCallCount, 0)
        XCTAssertTrue(records.isEmpty)
        XCTAssertEqual(viewModel.structuredEditFailureMessage, "Delete failed because the resolved block no longer exists.")
        XCTAssertEqual(alerts.editFailureIntents, [.deleteSelection])
        XCTAssertEqual(viewModel.recentStructuredEditAudits.first?.outcome, .failed)
        if case .ready = viewModel.state {
            XCTAssertTrue(true)
        } else {
            XCTFail("Structured delete failure should keep the popup in ready state")
        }
    }

    func testUndoLastAppliedEditReturnsCompletedResultAfterStructuredAccept() async throws {
        let originalValue = UserDefaults.standard.object(forKey: showInsertConfirmationKey)
        defer { restore(originalValue, forKey: showInsertConfirmationKey) }
        UserDefaults.standard.set(false, forKey: showInsertConfirmationKey)

        let selection = TextSelection(
            rawText: "기존 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 66, windowTitle: "proposal.hwpx")
        )
        let accessibility = MockTextCapturing(results: [.success(selection)])
        let history = MockTransformationHistoryServiceActor()
        let hwpxBridge = MockHWPXDirectEditing(editResults: [true], undoResults: [true])
        let environment = AppEnvironment(
            accessibilityService: accessibility,
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: hwpxBridge,
            historyService: history
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.state = .completed(
            TextTransformResult(
                transformedText: "수정 문단",
                originalText: selection.rawText,
                promptTemplate: .rewrite
            )
        )

        viewModel.accept()
        try await waitUntil {
            if case .applied = viewModel.state { return true }
            return false
        }

        viewModel.undoLastAppliedEdit()
        try await waitUntil {
            if case .completed = viewModel.state { return true }
            return false
        }

        let undoCallCount = await hwpxBridge.undoCallCount
        XCTAssertEqual(undoCallCount, 1)
        XCTAssertEqual(viewModel.recentStructuredEditAudits.first?.outcome, .undone)
        if case .completed(let result) = viewModel.state {
            XCTAssertEqual(result.transformedText, "수정 문단")
        } else {
            XCTFail("Undo should restore the generated result review state")
        }
    }

    func testUndoLastAppliedDeleteReturnsReadySelection() async throws {
        let originalValue = UserDefaults.standard.object(forKey: showInsertConfirmationKey)
        defer { restore(originalValue, forKey: showInsertConfirmationKey) }
        UserDefaults.standard.set(false, forKey: showInsertConfirmationKey)

        let selection = TextSelection(
            rawText: "삭제 대상 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 77, windowTitle: "report.hwpx")
        )
        let accessibility = MockTextCapturing(results: [.success(selection)])
        let alerts = MockPopupAlertPresenter()
        let hwpxBridge = MockHWPXDirectEditing(editResults: [true], undoResults: [true])
        let environment = AppEnvironment(
            accessibilityService: accessibility,
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: hwpxBridge,
            historyService: MockTransformationHistoryServiceActor()
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: alerts
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.deleteSelection()
        try await waitUntil {
            if case .applied = viewModel.state { return true }
            return false
        }

        viewModel.undoLastAppliedEdit()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        let undoCallCount = await hwpxBridge.undoCallCount
        XCTAssertEqual(undoCallCount, 1)
        XCTAssertEqual(alerts.undoFailureCount, 0)
    }

    func testUndoLastAppliedEditShowsErrorWhenUndoFails() async throws {
        let originalValue = UserDefaults.standard.object(forKey: showInsertConfirmationKey)
        defer { restore(originalValue, forKey: showInsertConfirmationKey) }
        UserDefaults.standard.set(false, forKey: showInsertConfirmationKey)

        let selection = TextSelection(
            rawText: "기존 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 88, windowTitle: "proposal.hwpx")
        )
        let accessibility = MockTextCapturing(results: [.success(selection)])
        let alerts = MockPopupAlertPresenter()
        let hwpxBridge = MockHWPXDirectEditing(
            editResults: [true],
            undoResults: [false],
            failureMessage: "Undo stack is empty for the current document."
        )
        let environment = AppEnvironment(
            accessibilityService: accessibility,
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: hwpxBridge,
            historyService: MockTransformationHistoryServiceActor()
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: alerts
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }
        viewModel.state = .completed(
            TextTransformResult(
                transformedText: "수정 문단",
                originalText: selection.rawText,
                promptTemplate: .rewrite
            )
        )

        viewModel.accept()
        try await waitUntil {
            if case .applied = viewModel.state { return true }
            return false
        }

        viewModel.undoLastAppliedEdit()
        try await waitUntil { viewModel.appStatus == .error }

        XCTAssertEqual(alerts.undoFailureCount, 1)
        XCTAssertEqual(viewModel.structuredEditFailureMessage, "Undo stack is empty for the current document.")
        XCTAssertEqual(viewModel.recentStructuredEditAudits.first?.outcome, .undoFailed)
        if case .applied = viewModel.state {
            XCTAssertTrue(true)
        } else {
            XCTFail("Failed undo should keep the applied state visible")
        }
    }

    func testRestoreStructuredAuditReusesEditIntentInPopup() async throws {
        let selection = TextSelection(
            rawText: "기존 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 89, windowTitle: "proposal.hwpx")
        )
        let auditService = StructuredEditAuditService(persistenceEnabled: false)
        let record = StructuredEditAuditRecord(
            outcome: .failed,
            intent: .insertAfter,
            documentTitle: "proposal.hwpx",
            sectionPath: ["본문"],
            anchorText: "기존 문단",
            detailMessage: "Previous insert failed."
        )
        await auditService.add(record)

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            historyService: MockTransformationHistoryServiceActor(),
            structuredEditAuditService: auditService
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state {
                return !viewModel.recentStructuredEditAudits.isEmpty
            }
            return false
        }

        viewModel.restoreStructuredEditAudit(record.id)
        try await waitUntil {
            viewModel.selectedEditIntent == .insertAfter &&
                viewModel.restoredStructuredAuditID == record.id &&
                viewModel.restoredStructuredAuditLabel == "Restored from audit: proposal.hwpx"
        }

        XCTAssertEqual(viewModel.selectedEditIntent, .insertAfter)
        XCTAssertEqual(viewModel.restoredStructuredAuditID, record.id)
        XCTAssertEqual(viewModel.restoredStructuredAuditLabel, "Restored from audit: proposal.hwpx")
        XCTAssertNil(viewModel.structuredEditFailureMessage)
    }

    func testRestoreStructuredAuditRehydratesTaskModeAndReferenceContext() async throws {
        let selection = TextSelection(
            rawText: "기존 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 90, windowTitle: "proposal.hwpx")
        )
        let auditService = StructuredEditAuditService(persistenceEnabled: false)
        let referenceVault = ReferenceVaultService(persistenceEnabled: false)
        let importedReference = await referenceVault.upsertImportedDocument(
            title: "Strategy Notes",
            fileURL: URL(fileURLWithPath: "/tmp/strategy-notes.md"),
            excerpt: "핵심 전략 문서입니다. 일정과 범위를 정리합니다.",
            chunks: [
                ReferenceChunk(
                    title: "Strategy Notes",
                    text: "핵심 전략 문서입니다. 일정과 범위를 정리합니다.",
                    sectionPath: ["전략"],
                    order: 0
                )
            ]
        )
        let record = StructuredEditAuditRecord(
            outcome: .applied,
            intent: .insertAfter,
            taskMode: .referenceAwareRewrite,
            templateID: PromptTemplate.rewrite.id,
            documentTitle: "proposal.hwpx",
            sectionPath: ["본문"],
            anchorText: "기존 문단",
            referenceFocusQuery: "@strategy-notes 핵심",
            referenceFocusPresetName: "Strategy preset",
            referenceBindings: [
                ReferenceFocusPreset.ReferenceBinding(reference: importedReference, handle: "strategy-notes")
            ],
            detailMessage: "Applied content"
        )
        await auditService.add(record)

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: referenceVault,
            structuredEditAuditService: auditService
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state {
                return !viewModel.recentStructuredEditAudits.isEmpty
            }
            return false
        }

        viewModel.restoreStructuredEditAudit(record.id)
        try await waitUntil {
            viewModel.selectedTaskMode == .referenceAwareRewrite &&
                viewModel.referenceFocusQuery == "@strategy-notes 핵심" &&
                viewModel.referenceFocusPresetName == "Strategy preset" &&
                viewModel.attachedReferences.contains(where: { $0.displayTitle == "Strategy Notes" })
        }

        XCTAssertEqual(viewModel.selectedEditIntent, .insertAfter)
        XCTAssertEqual(viewModel.selectedTemplate, .rewrite)
        XCTAssertEqual(viewModel.restoredStructuredAuditID, record.id)
        XCTAssertEqual(viewModel.referenceFocusPresetName, "Strategy preset")
        XCTAssertTrue(viewModel.selectedReferenceChunks.contains { $0.text.contains("핵심 전략 문서입니다") })
    }

    func testReplayStructuredAuditRunsTransformationWithRestoredContext() async throws {
        let selection = TextSelection(
            rawText: "기존 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 91, windowTitle: "proposal.hwpx")
        )
        let keychain = MockKeychainServicing()
        try await keychain.saveAPIKey("sk-ant-test")
        let auditService = StructuredEditAuditService(persistenceEnabled: false)
        let referenceVault = ReferenceVaultService(persistenceEnabled: false)
        let importedReference = await referenceVault.upsertImportedDocument(
            title: "Strategy Notes",
            fileURL: URL(fileURLWithPath: "/tmp/strategy-notes.md"),
            excerpt: "핵심 전략 문서입니다. 일정과 범위를 정리합니다.",
            chunks: [
                ReferenceChunk(
                    title: "Strategy Notes",
                    text: "핵심 전략 문서입니다. 일정과 범위를 정리합니다.",
                    sectionPath: ["전략"],
                    order: 0
                )
            ]
        )
        let record = StructuredEditAuditRecord(
            outcome: .applied,
            intent: .insertAfter,
            taskMode: .referenceAwareRewrite,
            templateID: PromptTemplate.rewrite.id,
            documentTitle: "proposal.hwpx",
            sectionPath: ["본문"],
            anchorText: "기존 문단",
            referenceFocusQuery: "@strategy-notes 핵심",
            referenceFocusPresetName: "Strategy preset",
            referenceBindings: [
                ReferenceFocusPreset.ReferenceBinding(reference: importedReference, handle: "strategy-notes")
            ],
            detailMessage: "Applied content"
        )
        await auditService.add(record)
        let aiClient = MockAITransforming(deltas: ["재", "실행"])

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: keychain,
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: referenceVault,
            structuredEditAuditService: auditService,
            claudeClientFactory: { _ in aiClient }
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state {
                return !viewModel.recentStructuredEditAudits.isEmpty
            }
            return false
        }

        viewModel.replayStructuredEditAudit(record.id)
        try await waitUntil {
            if case .completed(let result) = viewModel.state {
                return result.transformedText == "재실행"
            }
            return false
        }

        let lastRequest = aiClient.lastRequest
        let transformCallCount = aiClient.transformCallCount
        XCTAssertEqual(transformCallCount, 1)
        XCTAssertEqual(viewModel.selectedTaskMode, .referenceAwareRewrite)
        XCTAssertEqual(viewModel.referenceFocusQuery, "@strategy-notes 핵심")
        XCTAssertEqual(viewModel.referenceFocusPresetName, "Strategy preset")
        XCTAssertTrue(lastRequest?.selectedText.contains("Reference Focus Query: @strategy-notes 핵심") == true)
        XCTAssertTrue(lastRequest?.selectedText.contains("Strategy Notes") == true)
    }

    func testReplayStructuredAuditWithCurrentSelectionSkipsStoredReferenceContext() async throws {
        let selection = TextSelection(
            rawText: "기존 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 93, windowTitle: "proposal.hwpx")
        )
        let keychain = MockKeychainServicing()
        try await keychain.saveAPIKey("sk-ant-test")
        let auditService = StructuredEditAuditService(persistenceEnabled: false)
        let referenceVault = ReferenceVaultService(persistenceEnabled: false)
        let importedReference = await referenceVault.upsertImportedDocument(
            title: "Strategy Notes",
            fileURL: URL(fileURLWithPath: "/tmp/strategy-notes.md"),
            excerpt: "핵심 전략 문서입니다. 일정과 범위를 정리합니다.",
            chunks: [
                ReferenceChunk(
                    title: "Strategy Notes",
                    text: "핵심 전략 문서입니다. 일정과 범위를 정리합니다.",
                    sectionPath: ["전략"],
                    order: 0
                )
            ]
        )
        let record = StructuredEditAuditRecord(
            outcome: .applied,
            intent: .insertAfter,
            taskMode: .referenceAwareRewrite,
            templateID: PromptTemplate.rewrite.id,
            documentTitle: "proposal.hwpx",
            sectionPath: ["본문"],
            anchorText: "기존 문단",
            referenceFocusQuery: "@strategy-notes 핵심",
            referenceFocusPresetName: "Strategy preset",
            referenceBindings: [
                ReferenceFocusPreset.ReferenceBinding(reference: importedReference, handle: "strategy-notes")
            ],
            detailMessage: "Applied content"
        )
        await auditService.add(record)
        let aiClient = MockAITransforming(deltas: ["현", "재"])

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: keychain,
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: referenceVault,
            structuredEditAuditService: auditService,
            claudeClientFactory: { _ in aiClient }
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state {
                return !viewModel.recentStructuredEditAudits.isEmpty
            }
            return false
        }

        viewModel.replayStructuredEditAudit(record.id, replayMode: .currentSelectionOnly)
        try await waitUntil {
            if case .completed(let result) = viewModel.state {
                return result.transformedText == "현재"
            }
            return false
        }

        let lastRequest = aiClient.lastRequest
        XCTAssertEqual(viewModel.referenceFocusQuery, "")
        XCTAssertEqual(viewModel.referenceFocusPresetName, "")
        XCTAssertFalse(viewModel.attachedReferences.contains(where: { $0.displayTitle == "Strategy Notes" }))
        XCTAssertEqual(viewModel.selectedTaskMode, .rewrite)
        XCTAssertFalse(lastRequest?.selectedText.contains("Reference Focus Query: @strategy-notes 핵심") == true)
        XCTAssertFalse(lastRequest?.selectedText.contains("Strategy Notes") == true)
    }

    func testReplayStructuredDeleteAuditRunsDeleteImmediately() async throws {
        let selection = TextSelection(
            rawText: "삭제할 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 92, windowTitle: "proposal.hwpx")
        )
        let auditService = StructuredEditAuditService(persistenceEnabled: false)
        let hwpxBridge = MockHWPXDirectEditing(editResults: [true])
        let record = StructuredEditAuditRecord(
            outcome: .applied,
            intent: .deleteSelection,
            documentTitle: "proposal.hwpx",
            sectionPath: ["본문"],
            anchorText: "삭제할 문단",
            detailMessage: nil
        )
        await auditService.add(record)

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: hwpxBridge,
            historyService: MockTransformationHistoryServiceActor(),
            structuredEditAuditService: auditService
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state {
                return !viewModel.recentStructuredEditAudits.isEmpty
            }
            return false
        }

        viewModel.replayStructuredEditAudit(record.id)
        try await waitUntil {
            if case .applied(let appliedState) = viewModel.state {
                return appliedState.edit.preview.intent == .deleteSelection
            }
            return false
        }

        let lastEditIntent = await hwpxBridge.recordedLastEditIntent()
        XCTAssertEqual(lastEditIntent, .deleteSelection)
        XCTAssertEqual(viewModel.restoredStructuredAuditID, record.id)
    }

    func testExportCurrentCompletedResultUsesExportService() async throws {
        let selection = TextSelection(
            rawText: "원문",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 94, windowTitle: "draft.md")
        )
        let exportService = MockPopupResultExportService()
        exportService.exportedURL = URL(fileURLWithPath: "/tmp/draft-rewrite.txt")
        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            popupResultExportService: exportService,
            historyService: MockTransformationHistoryServiceActor()
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }
        viewModel.state = .completed(
            TextTransformResult(
                transformedText: "내보낼 결과",
                originalText: "원문",
                promptTemplate: .rewrite
            )
        )

        viewModel.exportCurrentResult()
        try await waitUntil {
            exportService.exportCallCount == 1 && viewModel.exportStatusMessage == "Exported draft-rewrite.txt"
        }

        XCTAssertEqual(exportService.lastText, "내보낼 결과")
        XCTAssertEqual(exportService.lastSuggestedFileName, "draft-rewrite.txt")
        XCTAssertTrue(viewModel.exportConfirmVisible)
    }

    func testExportCurrentAppliedResultUsesAppliedText() async throws {
        let selection = TextSelection(
            rawText: "원문",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 95, windowTitle: "proposal.hwpx")
        )
        let exportService = MockPopupResultExportService()
        exportService.exportedURL = URL(fileURLWithPath: "/tmp/proposal-reference-aware.txt")
        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            popupResultExportService: exportService,
            historyService: MockTransformationHistoryServiceActor()
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        let preview = HWPDocumentEditPreview(
            intent: .replaceSelection,
            operation: .replaceBlocks,
            matchSource: .textSearch,
            sectionPath: ["본문"],
            anchorText: "원문",
            targetText: "원문",
            previousText: nil,
            nextText: nil,
            targetBlockIDs: ["p1"]
        )
        viewModel.state = .applied(
            AppliedDocumentEditState(
                edit: HWPDocumentAppliedEdit(
                    preview: preview,
                    appliedText: "적용된 결과"
                ),
                result: TextTransformResult(
                    transformedText: "적용된 결과",
                    originalText: "원문",
                    promptTemplate: .rewrite
                )
            )
        )

        viewModel.exportCurrentResult()
        try await waitUntil {
            exportService.exportCallCount == 1 && (viewModel.exportStatusMessage?.hasPrefix("Exported proposal-") == true)
        }

        XCTAssertEqual(exportService.lastText, "적용된 결과")
        XCTAssertTrue(exportService.lastSuggestedFileName?.hasPrefix("proposal-") == true)
        XCTAssertTrue(exportService.lastSuggestedFileName?.hasSuffix(".txt") == true)
    }

    func testImportReferenceDocumentAttachesImportedReferenceAndPromotesTaskMode() async throws {
        let selection = TextSelection(
            rawText: "Draft paragraph",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 99, windowTitle: "draft.txt")
        )
        let importService = MockReferenceDocumentImportService()
        let importURL = URL(fileURLWithPath: "/tmp/reference.txt")
        importService.pickedURL = importURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "reference.txt",
                fileURL: importURL,
                format: .plainText,
                extractedText: "Imported context paragraph for the rewrite."
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            documentImportService: importService,
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: ReferenceVaultService(persistenceEnabled: false)
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.importReferenceDocument()
        try await waitUntil { !viewModel.isImportingReference && viewModel.attachedReferences.contains(where: { $0.displayTitle == "reference.txt" }) }

        XCTAssertEqual(viewModel.selectedTaskMode, .referenceAwareRewrite)
        XCTAssertNil(viewModel.referenceImportErrorMessage)
        XCTAssertTrue(viewModel.attachedReferences.contains { $0.excerpt?.contains("Imported context paragraph") == true })
        XCTAssertFalse(viewModel.selectedReferenceChunkIDs.isEmpty)
    }

    func testRequestInputUsesSelectedReferenceChunksOnly() async throws {
        let selection = TextSelection(
            rawText: "Rewrite this",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 101, windowTitle: "draft.txt")
        )
        let importService = MockReferenceDocumentImportService()
        let importURL = URL(fileURLWithPath: "/tmp/reference.txt")
        importService.pickedURL = importURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "reference.txt",
                fileURL: importURL,
                format: .plainText,
                extractedText: "First reference paragraph.\n\nSecond reference paragraph."
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            documentImportService: importService,
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: ReferenceVaultService(persistenceEnabled: false)
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.importReferenceDocument()
        try await waitUntil { !viewModel.isImportingReference && !viewModel.attachedReferences.isEmpty }

        guard let reference = viewModel.attachedReferences.first,
              reference.chunks.count >= 2 else {
            XCTFail("Expected imported reference chunks")
            return
        }

        viewModel.selectedReferenceChunkIDs = [reference.chunks[1].id]
        let input = viewModel.requestInputText(for: selection, intent: .replaceSelection, taskMode: .referenceAwareRewrite)

        XCTAssertTrue(input.contains("Second reference paragraph"))
        XCTAssertFalse(input.contains("First reference paragraph"))
    }

    func testImportReferenceAutoSelectsBestRankedChunkForSelection() async throws {
        let selection = TextSelection(
            rawText: "Please rewrite the market strategy roadmap section",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 111, windowTitle: "draft.txt")
        )
        let importService = MockReferenceDocumentImportService()
        let importURL = URL(fileURLWithPath: "/tmp/reference.txt")
        importService.pickedURL = importURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "reference.txt",
                fileURL: importURL,
                format: .plainText,
                extractedText: "General summary.\n\nMarket strategy roadmap with phased launch plan.",
                chunks: [
                    ReferenceChunk(title: "reference.txt", text: "General summary.", sectionPath: ["Overview"], order: 0),
                    ReferenceChunk(title: "reference.txt", text: "Market strategy roadmap with phased launch plan.", sectionPath: ["Strategy"], order: 1)
                ]
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            documentImportService: importService,
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: ReferenceVaultService(persistenceEnabled: false)
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.importReferenceDocument()
        try await waitUntil { !viewModel.isImportingReference && !viewModel.attachedReferences.isEmpty }

        guard let reference = viewModel.attachedReferences.first,
              reference.chunks.count == 2 else {
            XCTFail("Expected two imported chunks")
            return
        }

        XCTAssertEqual(viewModel.selectedReferenceChunkIDs, [reference.chunks[1].id])
    }

    func testReferenceFocusQueryNarrowsSelectionUsingReferenceHandleAndKeywords() async throws {
        let selection = TextSelection(
            rawText: "Rewrite this section",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 112, windowTitle: "draft.txt")
        )
        let importService = MockReferenceDocumentImportService()
        let importURL = URL(fileURLWithPath: "/tmp/strategy-notes.md")
        importService.pickedURL = importURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "strategy-notes.md",
                fileURL: importURL,
                format: .plainText,
                extractedText: "General overview.\n\nRoadmap for market launch and distribution.",
                chunks: [
                    ReferenceChunk(title: "strategy-notes.md", text: "General overview.", sectionPath: ["Overview"], order: 0),
                    ReferenceChunk(title: "strategy-notes.md", text: "Roadmap for market launch and distribution.", sectionPath: ["Plan"], order: 1)
                ]
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            documentImportService: importService,
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: ReferenceVaultService(persistenceEnabled: false)
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.importReferenceDocument()
        try await waitUntil { !viewModel.isImportingReference && !viewModel.attachedReferences.isEmpty }

        guard let reference = viewModel.attachedReferences.first,
              reference.chunks.count == 2 else {
            XCTFail("Expected imported strategy chunks")
            return
        }

        viewModel.referenceFocusQuery = "@strategy roadmap market"
        viewModel.applyReferenceFocusQuery()

        let input = viewModel.requestInputText(for: selection, intent: .replaceSelection, taskMode: .referenceAwareRewrite)

        XCTAssertEqual(viewModel.selectedReferenceChunkIDs, [reference.chunks[1].id])
        XCTAssertTrue(input.contains("Reference Focus Query: @strategy roadmap market"))
        XCTAssertTrue(input.contains("Roadmap for market launch"))
        XCTAssertFalse(input.contains("General overview."))
    }

    func testInsertReferenceHandleBuildsFocusQueryFromSuggestionChip() async throws {
        let selection = TextSelection(
            rawText: "Rewrite this section",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 113, windowTitle: "draft.txt")
        )
        let importService = MockReferenceDocumentImportService()
        let importURL = URL(fileURLWithPath: "/tmp/strategy-notes.md")
        importService.pickedURL = importURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "strategy-notes.md",
                fileURL: importURL,
                format: .plainText,
                extractedText: "General overview.\n\nRoadmap for market launch and distribution.",
                chunks: [
                    ReferenceChunk(title: "strategy-notes.md", text: "General overview.", sectionPath: ["Overview"], order: 0),
                    ReferenceChunk(title: "strategy-notes.md", text: "Roadmap for market launch and distribution.", sectionPath: ["Plan"], order: 1)
                ]
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            documentImportService: importService,
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: ReferenceVaultService(persistenceEnabled: false)
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.importReferenceDocument()
        try await waitUntil { !viewModel.isImportingReference && !viewModel.attachedReferences.isEmpty }

        guard let reference = viewModel.attachedReferences.first else {
            XCTFail("Expected imported reference")
            return
        }

        XCTAssertEqual(viewModel.referenceHandle(for: reference), "strategy-notes")
        viewModel.insertReferenceHandle(for: reference.id)
        XCTAssertEqual(viewModel.referenceFocusQuery, "@strategy-notes")

        viewModel.referenceFocusQuery += " roadmap"
        viewModel.applyReferenceFocusQuery()

        XCTAssertEqual(viewModel.selectedReferenceChunkIDs, [reference.chunks[1].id])
    }

    func testToggleReferenceHandleSupportsMultiSelectAndRecentFocusPersistence() async throws {
        let originalRecent = UserDefaults.standard.stringArray(forKey: recentReferenceFocusQueriesKey)
        defer { restore(originalRecent, forKey: recentReferenceFocusQueriesKey) }
        UserDefaults.standard.removeObject(forKey: recentReferenceFocusQueriesKey)

        let selection = TextSelection(
            rawText: "Rewrite this section",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 114, windowTitle: "draft.txt")
        )
        let importService = MockReferenceDocumentImportService()
        let strategyURL = URL(fileURLWithPath: "/tmp/strategy-notes.md")
        importService.pickedURL = strategyURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "strategy-notes.md",
                fileURL: strategyURL,
                format: .plainText,
                extractedText: "Overview.\n\nRoadmap for market launch.",
                chunks: [
                    ReferenceChunk(title: "strategy-notes.md", text: "Overview.", sectionPath: ["Overview"], order: 0),
                    ReferenceChunk(title: "strategy-notes.md", text: "Roadmap for market launch.", sectionPath: ["Plan"], order: 1)
                ]
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            documentImportService: importService,
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: ReferenceVaultService(persistenceEnabled: false)
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.importReferenceDocument()
        try await waitUntil { !viewModel.isImportingReference && !viewModel.attachedReferences.isEmpty }

        guard let reference = viewModel.attachedReferences.first else {
            XCTFail("Expected imported reference")
            return
        }

        XCTAssertFalse(viewModel.isReferenceHandleActive(for: reference.id))
        viewModel.toggleReferenceHandle(for: reference.id)
        XCTAssertTrue(viewModel.isReferenceHandleActive(for: reference.id))
        XCTAssertEqual(viewModel.referenceFocusQuery, "@strategy-notes")

        viewModel.referenceFocusQuery += " roadmap"
        viewModel.applyReferenceFocusQuery()

        XCTAssertEqual(viewModel.recentReferenceFocusQueries.first, "@strategy-notes roadmap")

        let reloaded = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )
        XCTAssertEqual(reloaded.recentReferenceFocusQueries.first, "@strategy-notes roadmap")
    }

    func testSaveAndApplyReferenceFocusPresetPersistsAcrossReload() async throws {
        let originalPresets = UserDefaults.standard.data(forKey: savedReferenceFocusPresetsKey)
        defer { restore(originalPresets, forKey: savedReferenceFocusPresetsKey) }
        UserDefaults.standard.removeObject(forKey: savedReferenceFocusPresetsKey)

        let selection = TextSelection(
            rawText: "Rewrite this section",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 115, windowTitle: "draft.txt")
        )
        let importService = MockReferenceDocumentImportService()
        let strategyURL = URL(fileURLWithPath: "/tmp/strategy-notes.md")
        let marketURL = URL(fileURLWithPath: "/tmp/market-plan.md")
        importService.pickedURL = strategyURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "strategy-notes.md",
                fileURL: strategyURL,
                format: .plainText,
                extractedText: "Overview.\n\nRoadmap for market launch.",
                chunks: [
                    ReferenceChunk(title: "strategy-notes.md", text: "Overview.", sectionPath: ["Overview"], order: 0),
                    ReferenceChunk(title: "strategy-notes.md", text: "Roadmap for market launch.", sectionPath: ["Plan"], order: 1)
                ]
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            documentImportService: importService,
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: ReferenceVaultService(persistenceEnabled: false)
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.importReferenceDocument()
        try await waitUntil { !viewModel.isImportingReference && !viewModel.attachedReferences.isEmpty }

        importService.pickedURL = marketURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "market-plan.md",
                fileURL: marketURL,
                format: .plainText,
                extractedText: "Pricing overview.\n\nLaunch milestone and campaign calendar.",
                chunks: [
                    ReferenceChunk(title: "market-plan.md", text: "Pricing overview.", sectionPath: ["Pricing"], order: 0),
                    ReferenceChunk(title: "market-plan.md", text: "Launch milestone and campaign calendar.", sectionPath: ["Launch"], order: 1)
                ]
            )
        )

        viewModel.importReferenceDocument()
        try await waitUntil { !viewModel.isImportingReference && viewModel.attachedReferences.count >= 2 }

        viewModel.referenceFocusQuery = "@market-plan launch"
        viewModel.referenceFocusPresetName = "Launch Plan"
        viewModel.saveCurrentReferenceFocusPreset()

        XCTAssertEqual(viewModel.savedReferenceFocusPresets.first?.name, "Launch Plan")
        XCTAssertEqual(viewModel.savedReferenceFocusPresets.first?.references.map(\.handle), ["market-plan"])
        XCTAssertTrue(viewModel.referenceFocusPresetName.isEmpty)

        let reloaded = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )
        guard let preset = reloaded.savedReferenceFocusPresets.first else {
            XCTFail("Expected saved preset")
            return
        }

        reloaded.activate()
        try await waitUntil {
            if case .ready = reloaded.state { return true }
            return false
        }
        reloaded.importReferenceDocument()
        try await waitUntil { !reloaded.isImportingReference && !reloaded.attachedReferences.isEmpty }

        reloaded.applyReferenceFocusPreset(preset.id)
        try await waitUntil {
            reloaded.referenceFocusQuery == "@market-plan launch" &&
            reloaded.attachedReferences.count == 1 &&
            reloaded.attachedReferences.first?.displayTitle == "market-plan.md"
        }

        XCTAssertEqual(reloaded.referenceFocusQuery, "@market-plan launch")
        XCTAssertEqual(reloaded.attachedReferences.first?.displayTitle, "market-plan.md")
        XCTAssertEqual(reloaded.selectedReferenceChunkIDs.count, 1)

        reloaded.deleteReferenceFocusPreset(preset.id)
        XCTAssertTrue(reloaded.savedReferenceFocusPresets.isEmpty)
    }

    func testPendingReferenceHandoffShowsPreparedLibraryBadge() async throws {
        let selection = TextSelection(
            rawText: "Rewrite this section",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 116, windowTitle: "draft.txt")
        )
        let vault = ReferenceVaultService(persistenceEnabled: false)
        let document = await vault.upsertImportedDocument(
            title: "strategy.md",
            fileURL: URL(fileURLWithPath: "/tmp/strategy.md"),
            excerpt: "Roadmap for launch",
            chunks: [
                ReferenceChunk(title: "strategy.md", text: "Roadmap for launch", sectionPath: ["Plan"], order: 0)
            ]
        )
        let pendingService = PendingReferenceHandoffService()
        await pendingService.set(
            PendingReferenceHandoff(
                references: [ReferenceFocusPreset.ReferenceBinding(reference: document, handle: "strategy")],
                focusQuery: "@strategy roadmap",
                presetName: "Strategy Kit",
                taskMode: .referenceAwareRewrite
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: vault,
            pendingReferenceHandoffService: pendingService
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state {
                return viewModel.preparedReferenceHandoffLabel == "Prepared from Library: Strategy Kit" &&
                    viewModel.referenceFocusQuery == "@strategy roadmap" &&
                    viewModel.attachedReferences.contains(where: { $0.displayTitle == "strategy.md" })
            }
            return false
        }

        XCTAssertEqual(viewModel.preparedReferenceHandoffLabel, "Prepared from Library: Strategy Kit")
        XCTAssertEqual(viewModel.referenceFocusPresetName, "Strategy Kit")

        viewModel.clearPreparedReferenceHandoff()

        XCTAssertNil(viewModel.preparedReferenceHandoffLabel)
        XCTAssertTrue(viewModel.referenceFocusPresetName.isEmpty)
        XCTAssertFalse(viewModel.attachedReferences.contains(where: { $0.displayTitle == "strategy.md" }))
        XCTAssertEqual(viewModel.referenceFocusQuery, "roadmap")
    }

    func testRemovePreparedReferenceKeepsRemainingPreparedContext() async throws {
        let selection = TextSelection(
            rawText: "Rewrite the launch section",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 117, windowTitle: "draft.txt")
        )
        let vault = ReferenceVaultService(persistenceEnabled: false)
        let strategy = await vault.upsertImportedDocument(
            title: "strategy.md",
            fileURL: URL(fileURLWithPath: "/tmp/strategy.md"),
            excerpt: "Roadmap for launch",
            chunks: [
                ReferenceChunk(title: "strategy.md", text: "Roadmap for launch", sectionPath: ["Plan"], order: 0)
            ]
        )
        let market = await vault.upsertImportedDocument(
            title: "market.md",
            fileURL: URL(fileURLWithPath: "/tmp/market.md"),
            excerpt: "Market rollout phases",
            chunks: [
                ReferenceChunk(title: "market.md", text: "Market rollout phases", sectionPath: ["Launch"], order: 0)
            ]
        )
        let pendingService = PendingReferenceHandoffService()
        await pendingService.set(
            PendingReferenceHandoff(
                references: [
                    ReferenceFocusPreset.ReferenceBinding(reference: strategy, handle: "strategy"),
                    ReferenceFocusPreset.ReferenceBinding(reference: market, handle: "market")
                ],
                focusQuery: "@strategy @market launch",
                presetName: "Launch Kit",
                taskMode: .referenceAwareRewrite
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: vault,
            pendingReferenceHandoffService: pendingService
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state {
                return viewModel.preparedReferenceSummaries.count == 2 &&
                    viewModel.attachedReferences.contains(where: { $0.displayTitle == "strategy.md" }) &&
                    viewModel.attachedReferences.contains(where: { $0.displayTitle == "market.md" })
            }
            return false
        }

        viewModel.removePreparedReference(strategy.id)

        XCTAssertEqual(viewModel.preparedReferenceSummaries.map(\.handle), ["@market"])
        XCTAssertFalse(viewModel.attachedReferences.contains(where: { $0.displayTitle == "strategy.md" }))
        XCTAssertTrue(viewModel.attachedReferences.contains(where: { $0.displayTitle == "market.md" }))
        XCTAssertEqual(viewModel.referenceFocusQuery, "@market launch")
        XCTAssertEqual(viewModel.selectedTaskMode, .referenceAwareRewrite)
    }

    func testReferencePreviewBulkSelectionKeepsOnlyPrimaryChunkWhenRequested() async throws {
        let selection = TextSelection(
            rawText: "Rewrite this",
            sourceApp: AppContext(bundleID: "com.apple.TextEdit", processID: 102, windowTitle: "draft.txt")
        )
        let importService = MockReferenceDocumentImportService()
        let importURL = URL(fileURLWithPath: "/tmp/reference.txt")
        importService.pickedURL = importURL
        importService.importResult = .success(
            ImportedReferenceDocument(
                title: "reference.txt",
                fileURL: importURL,
                format: .plainText,
                extractedText: "First reference paragraph.\n\nSecond reference paragraph.\n\nThird reference paragraph."
            )
        )

        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(),
            documentImportService: importService,
            historyService: MockTransformationHistoryServiceActor(),
            referenceVaultService: ReferenceVaultService(persistenceEnabled: false)
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state { return true }
            return false
        }

        viewModel.importReferenceDocument()
        try await waitUntil { !viewModel.isImportingReference && !viewModel.attachedReferences.isEmpty }

        guard let reference = viewModel.attachedReferences.first,
              reference.chunks.count == 3 else {
            XCTFail("Expected three imported reference chunks")
            return
        }

        viewModel.openReferencePreview(reference.id)
        XCTAssertEqual(viewModel.previewedReference?.id, reference.id)

        viewModel.selectAllReferenceChunks(for: reference.id)
        XCTAssertEqual(viewModel.selectedReferenceChunkCount(for: reference.id), 3)

        viewModel.usePrimaryReferenceChunk(for: reference.id)
        XCTAssertEqual(viewModel.selectedReferenceChunkIDs, [reference.chunks[0].id])

        viewModel.closeReferencePreview()
        XCTAssertNil(viewModel.previewedReference)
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

    private func restore(_ value: Any?, forKey key: String) {
        if let value {
            UserDefaults.standard.set(value, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
