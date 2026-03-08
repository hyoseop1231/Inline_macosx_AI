import XCTest
@testable import InlineAI

@MainActor
final class InlinePopupViewModelTranslationTests: XCTestCase {
    private let preferredLanguageKey = SettingsStorageKey.preferredLanguage.rawValue
    private let showInsertConfirmationKey = SettingsStorageKey.showInsertConfirmation.rawValue
    private let autoCopyToClipboardKey = SettingsStorageKey.autoCopyToClipboard.rawValue

    func testRequestTemplateUsesPreferredLanguageForKoreanSourceTemplate() {
        let originalValue = UserDefaults.standard.object(forKey: preferredLanguageKey)
        defer { restorePreferredLanguage(originalValue) }
        UserDefaults.standard.set("ja", forKey: preferredLanguageKey)

        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let requestTemplate = viewModel.requestTemplate(from: .translateKoToEn)

        guard case .custom(let prompt) = requestTemplate else {
            XCTFail("Translation template should map to a dynamic custom prompt")
            return
        }
        XCTAssertTrue(prompt.contains("Japanese"))
        XCTAssertTrue(prompt.contains("likely Korean"))
    }

    func testRequestTemplateDefaultsToEnglishWhenPreferenceInvalid() {
        let originalValue = UserDefaults.standard.object(forKey: preferredLanguageKey)
        defer { restorePreferredLanguage(originalValue) }
        UserDefaults.standard.set("invalid", forKey: preferredLanguageKey)

        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let requestTemplate = viewModel.requestTemplate(from: .translateEnToKo)

        guard case .custom(let prompt) = requestTemplate else {
            XCTFail("Translation template should map to a dynamic custom prompt")
            return
        }
        XCTAssertTrue(prompt.contains("English"))
        XCTAssertTrue(prompt.contains("likely English"))
    }

    func testRequestTemplateLeavesNonTranslationTemplateUnchanged() {
        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let requestTemplate = viewModel.requestTemplate(from: .rewrite)
        XCTAssertEqual(requestTemplate, .rewrite)
    }

    func testShowInsertConfirmationEnabledReflectsPreference() {
        let originalValue = UserDefaults.standard.object(forKey: showInsertConfirmationKey)
        defer { restoreValue(originalValue, forKey: showInsertConfirmationKey) }

        UserDefaults.standard.set(true, forKey: showInsertConfirmationKey)
        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        XCTAssertTrue(viewModel.showInsertConfirmationEnabled)
    }

    func testAutoCopyToClipboardEnabledDefaultsTrue() {
        let originalValue = UserDefaults.standard.object(forKey: autoCopyToClipboardKey)
        defer { restoreValue(originalValue, forKey: autoCopyToClipboardKey) }

        UserDefaults.standard.removeObject(forKey: autoCopyToClipboardKey)
        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        XCTAssertTrue(viewModel.autoCopyToClipboardEnabled)
    }

    func testInsertModeRequestTemplateBuildsInsertionPromptWithSectionPath() {
        let viewModel = InlinePopupViewModel(environment: AppEnvironment())
        let requestTemplate = viewModel.requestTemplate(
            from: .expand,
            intent: .insertAfter,
            sectionPath: ["실험 결과", "요약"]
        )

        guard case .custom(let prompt) = requestTemplate else {
            XCTFail("Insert mode should map to a custom insertion prompt")
            return
        }

        XCTAssertTrue(prompt.contains("immediately after"))
        XCTAssertTrue(prompt.contains("실험 결과 > 요약"))
        XCTAssertTrue(prompt.contains("Output only the new text to insert"))
    }

    func testRequestInputTextIncludesStructuredContextForInsertIntent() async throws {
        let selection = TextSelection(
            rawText: "선택 문단",
            sourceApp: AppContext(bundleID: "com.hancom.hwp", processID: 77, windowTitle: "proposal.hwpx")
        )
        let snapshot = makeStructuredSnapshot()
        let environment = AppEnvironment(
            accessibilityService: MockTextCapturing(results: [.success(selection)]),
            clipboardCaptureService: MockTextCapturing(results: [.success(nil)]),
            keychainService: MockKeychainServicing(),
            textInjectionService: MockTextInjecting(),
            clipboardInjectionService: MockTextInjecting(),
            hwpxMCPBridgeService: MockHWPXDirectEditing(documentSnapshot: snapshot),
            historyService: MockTransformationHistoryServiceActor()
        )
        let viewModel = InlinePopupViewModel(
            environment: environment,
            alertPresenter: MockPopupAlertPresenter()
        )

        viewModel.activate()
        try await waitUntil {
            if case .ready = viewModel.state {
                return viewModel.currentEditPreview != nil
            }
            return false
        }

        viewModel.selectEditIntent(.insertAfter)

        let input = viewModel.requestInputText(for: selection, intent: .insertAfter, taskMode: .expand)
        XCTAssertTrue(input.contains("Document Title: proposal"))
        XCTAssertTrue(input.contains("Section Path: Results"))
        XCTAssertTrue(input.contains("Previous Paragraph:"))
        XCTAssertTrue(input.contains("Selected Text:"))
        XCTAssertTrue(input.contains("Anchor Paragraph:"))
        XCTAssertTrue(input.contains("Next Paragraph:"))
    }

    private func restorePreferredLanguage(_ originalValue: Any?) {
        restoreValue(originalValue, forKey: preferredLanguageKey)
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

    private func makeStructuredSnapshot() -> HWPDocumentSnapshot {
        HWPDocumentSnapshot(
            documentPath: "/tmp/proposal.hwpx",
            documentTitle: "proposal",
            scannedAt: Date(timeIntervalSince1970: 1),
            blocks: [
                HWPDocumentBlock(
                    id: "heading-1",
                    kind: .heading,
                    text: "Results",
                    headingPath: [],
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 0, blockIndex: 0),
                    parentID: nil,
                    order: 0,
                    metadata: [:]
                ),
                HWPDocumentBlock(
                    id: "paragraph-1",
                    kind: .paragraph,
                    text: "이전 문단",
                    headingPath: ["Results"],
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 1, blockIndex: 1),
                    parentID: nil,
                    order: 1,
                    metadata: [:]
                ),
                HWPDocumentBlock(
                    id: "paragraph-2",
                    kind: .paragraph,
                    text: "선택 문단",
                    headingPath: ["Results"],
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 2, blockIndex: 2),
                    parentID: nil,
                    order: 2,
                    metadata: [:]
                ),
                HWPDocumentBlock(
                    id: "paragraph-3",
                    kind: .paragraph,
                    text: "다음 문단",
                    headingPath: ["Results"],
                    anchor: HWPDocumentAnchor(sectionIndex: 0, paragraphIndex: 3, blockIndex: 3),
                    parentID: nil,
                    order: 3,
                    metadata: [:]
                ),
            ]
        )
    }

    private func restoreValue(_ originalValue: Any?, forKey key: String) {
        if let originalValue {
            UserDefaults.standard.set(originalValue, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
