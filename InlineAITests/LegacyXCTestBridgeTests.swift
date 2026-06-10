import Testing

@MainActor
private func runLegacyTest<T: LegacyXCTestCase>(
    _ type: T.Type,
    _ body: @MainActor (T) async throws -> Void
) async throws {
    resetLegacyTestDefaults()
    let testCase = type.init()
    try await testCase.setUp()
    do {
        try await body(testCase)
    } catch {
        try? await testCase.tearDown()
        throw error
    }
    try await testCase.tearDown()
}

@MainActor
private func invoke(_ body: @escaping @MainActor () -> Void) async throws {
    body()
}

@MainActor
private func invoke(_ body: @escaping @MainActor () throws -> Void) async throws {
    try body()
}

@MainActor
private func invoke(_ body: @escaping @MainActor () async -> Void) async throws {
    await body()
}

@MainActor
private func invoke(_ body: @escaping @MainActor () async throws -> Void) async throws {
    try await body()
}

@Suite("Legacy XCTest - AppContextTests")
struct Legacy_AppContextTests_Suite {
    @Test("testInitializesWithAllProperties")
    func AppContextTests_testInitializesWithAllProperties() async throws {
        try await runLegacyTest(AppContextTests.self) { testCase in
            try await invoke(testCase.testInitializesWithAllProperties)
        }
    }

    @Test("testAllowsNilWindowTitle")
    func AppContextTests_testAllowsNilWindowTitle() async throws {
        try await runLegacyTest(AppContextTests.self) { testCase in
            try await invoke(testCase.testAllowsNilWindowTitle)
        }
    }

    @Test("testSendableConformance")
    func AppContextTests_testSendableConformance() async throws {
        try await runLegacyTest(AppContextTests.self) { testCase in
            try await invoke(testCase.testSendableConformance)
        }
    }

    @Test("testEquatableConformance")
    func AppContextTests_testEquatableConformance() async throws {
        try await runLegacyTest(AppContextTests.self) { testCase in
            try await invoke(testCase.testEquatableConformance)
        }
    }

}

@Suite("Legacy XCTest - AppStatusTests")
struct Legacy_AppStatusTests_Suite {
    @Test("testIdleIconName")
    func AppStatusTests_testIdleIconName() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testIdleIconName)
        }
    }

    @Test("testProcessingIconName")
    func AppStatusTests_testProcessingIconName() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testProcessingIconName)
        }
    }

    @Test("testErrorIconName")
    func AppStatusTests_testErrorIconName() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testErrorIconName)
        }
    }

    @Test("testAllCasesHaveIcons")
    func AppStatusTests_testAllCasesHaveIcons() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testAllCasesHaveIcons)
        }
    }

    @Test("testAllIconNamesAreValidSFSymbols")
    func AppStatusTests_testAllIconNamesAreValidSFSymbols() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testAllIconNamesAreValidSFSymbols)
        }
    }

    @Test("testIdleDescription")
    func AppStatusTests_testIdleDescription() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testIdleDescription)
        }
    }

    @Test("testProcessingDescription")
    func AppStatusTests_testProcessingDescription() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testProcessingDescription)
        }
    }

    @Test("testErrorDescription")
    func AppStatusTests_testErrorDescription() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testErrorDescription)
        }
    }

    @Test("testAllCasesHaveDescriptions")
    func AppStatusTests_testAllCasesHaveDescriptions() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testAllCasesHaveDescriptions)
        }
    }

    @Test("testIdleAccessibilityDescription")
    func AppStatusTests_testIdleAccessibilityDescription() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testIdleAccessibilityDescription)
        }
    }

    @Test("testProcessingAccessibilityDescription")
    func AppStatusTests_testProcessingAccessibilityDescription() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testProcessingAccessibilityDescription)
        }
    }

    @Test("testErrorAccessibilityDescription")
    func AppStatusTests_testErrorAccessibilityDescription() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testErrorAccessibilityDescription)
        }
    }

    @Test("testAllCasesHaveAccessibilityDescriptions")
    func AppStatusTests_testAllCasesHaveAccessibilityDescriptions() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testAllCasesHaveAccessibilityDescriptions)
        }
    }

    @Test("testRawValues")
    func AppStatusTests_testRawValues() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testRawValues)
        }
    }

    @Test("testInitFromRawValue")
    func AppStatusTests_testInitFromRawValue() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testInitFromRawValue)
        }
    }

    @Test("testAllCases")
    func AppStatusTests_testAllCases() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testAllCases)
        }
    }

    @Test("testEquatableConformance")
    func AppStatusTests_testEquatableConformance() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testEquatableConformance)
        }
    }

    @Test("testSendableConformance")
    func AppStatusTests_testSendableConformance() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testSendableConformance)
        }
    }

    @Test("testDefaultStatus")
    func AppStatusTests_testDefaultStatus() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testDefaultStatus)
        }
    }

    @Test("testSwitchExhaustiveness")
    func AppStatusTests_testSwitchExhaustiveness() async throws {
        try await runLegacyTest(AppStatusTests.self) { testCase in
            try await invoke(testCase.testSwitchExhaustiveness)
        }
    }

}

@Suite("Legacy XCTest - ButtonRowViewTests")
struct Legacy_ButtonRowViewTests_Suite {
    @Test("testPopupPhaseHasAllCases")
    func ButtonRowViewTests_testPopupPhaseHasAllCases() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testPopupPhaseHasAllCases)
        }
    }

    @Test("testPopupPhaseEquatable")
    func ButtonRowViewTests_testPopupPhaseEquatable() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testPopupPhaseEquatable)
        }
    }

    @Test("testButtonRowViewInitForIdlePhase")
    func ButtonRowViewTests_testButtonRowViewInitForIdlePhase() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testButtonRowViewInitForIdlePhase)
        }
    }

    @Test("testButtonRowViewInitForStreamingPhase")
    func ButtonRowViewTests_testButtonRowViewInitForStreamingPhase() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testButtonRowViewInitForStreamingPhase)
        }
    }

    @Test("testButtonRowViewInitForCompletedPhase")
    func ButtonRowViewTests_testButtonRowViewInitForCompletedPhase() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testButtonRowViewInitForCompletedPhase)
        }
    }

    @Test("testButtonRowViewInitForErrorPhase")
    func ButtonRowViewTests_testButtonRowViewInitForErrorPhase() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testButtonRowViewInitForErrorPhase)
        }
    }

    @Test("testButtonRowViewWithCopyConfirmation")
    func ButtonRowViewTests_testButtonRowViewWithCopyConfirmation() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testButtonRowViewWithCopyConfirmation)
        }
    }

    @Test("testCopyConfirmationDefaultsFalse")
    func ButtonRowViewTests_testCopyConfirmationDefaultsFalse() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testCopyConfirmationDefaultsFalse)
        }
    }

    @Test("testAcceptCallbackInvoked")
    func ButtonRowViewTests_testAcceptCallbackInvoked() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testAcceptCallbackInvoked)
        }
    }

    @Test("testRejectCallbackInvoked")
    func ButtonRowViewTests_testRejectCallbackInvoked() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testRejectCallbackInvoked)
        }
    }

    @Test("testCancelCallbackInvoked")
    func ButtonRowViewTests_testCancelCallbackInvoked() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testCancelCallbackInvoked)
        }
    }

    @Test("testCopyCallbackInvoked")
    func ButtonRowViewTests_testCopyCallbackInvoked() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testCopyCallbackInvoked)
        }
    }

    @Test("testRetryCallbackInvoked")
    func ButtonRowViewTests_testRetryCallbackInvoked() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testRetryCallbackInvoked)
        }
    }

    @Test("testIdlePhaseSpecifiesEmptyState")
    func ButtonRowViewTests_testIdlePhaseSpecifiesEmptyState() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testIdlePhaseSpecifiesEmptyState)
        }
    }

    @Test("testStreamingPhaseSpecifiesCancelOnly")
    func ButtonRowViewTests_testStreamingPhaseSpecifiesCancelOnly() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testStreamingPhaseSpecifiesCancelOnly)
        }
    }

    @Test("testCompletedPhaseSpecifiesFullButtonSet")
    func ButtonRowViewTests_testCompletedPhaseSpecifiesFullButtonSet() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testCompletedPhaseSpecifiesFullButtonSet)
        }
    }

    @Test("testErrorPhaseSpecifiesRetryAndCancel")
    func ButtonRowViewTests_testErrorPhaseSpecifiesRetryAndCancel() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testErrorPhaseSpecifiesRetryAndCancel)
        }
    }

    @Test("testAllPhasesAreHandled")
    func ButtonRowViewTests_testAllPhasesAreHandled() async throws {
        try await runLegacyTest(ButtonRowViewTests.self) { testCase in
            try await invoke(testCase.testAllPhasesAreHandled)
        }
    }

}

@Suite("Legacy XCTest - CharacterCountLabelTests")
struct Legacy_CharacterCountLabelTests_Suite {
    @Test("testInitializationWithVariousCounts")
    func CharacterCountLabelTests_testInitializationWithVariousCounts() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testInitializationWithVariousCounts)
        }
    }

    @Test("testWarningThresholdIs10000")
    func CharacterCountLabelTests_testWarningThresholdIs10000() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testWarningThresholdIs10000)
        }
    }

    @Test("testNumberFormatterDecimalStyle")
    func CharacterCountLabelTests_testNumberFormatterDecimalStyle() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testNumberFormatterDecimalStyle)
        }
    }

    @Test("testFormattingLargeNumbers")
    func CharacterCountLabelTests_testFormattingLargeNumbers() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testFormattingLargeNumbers)
        }
    }

    @Test("testFormattingZero")
    func CharacterCountLabelTests_testFormattingZero() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testFormattingZero)
        }
    }

    @Test("testBelowWarningThreshold")
    func CharacterCountLabelTests_testBelowWarningThreshold() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testBelowWarningThreshold)
        }
    }

    @Test("testAtWarningThreshold")
    func CharacterCountLabelTests_testAtWarningThreshold() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testAtWarningThreshold)
        }
    }

    @Test("testAboveWarningThreshold")
    func CharacterCountLabelTests_testAboveWarningThreshold() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testAboveWarningThreshold)
        }
    }

    @Test("testJustBelowThreshold")
    func CharacterCountLabelTests_testJustBelowThreshold() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testJustBelowThreshold)
        }
    }

    @Test("testCharacterCountMatchesStringCount")
    func CharacterCountLabelTests_testCharacterCountMatchesStringCount() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testCharacterCountMatchesStringCount)
        }
    }

    @Test("testCharacterCountWithMultiByteCharacters")
    func CharacterCountLabelTests_testCharacterCountWithMultiByteCharacters() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testCharacterCountWithMultiByteCharacters)
        }
    }

    @Test("testMaxIntValueDoesNotCrash")
    func CharacterCountLabelTests_testMaxIntValueDoesNotCrash() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testMaxIntValueDoesNotCrash)
        }
    }

    @Test("testNegativeCountDoesNotCrash")
    func CharacterCountLabelTests_testNegativeCountDoesNotCrash() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testNegativeCountDoesNotCrash)
        }
    }

    @Test("testAccessibilityLabelFormat")
    func CharacterCountLabelTests_testAccessibilityLabelFormat() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testAccessibilityLabelFormat)
        }
    }

    @Test("testLabelDisplaySpec")
    func CharacterCountLabelTests_testLabelDisplaySpec() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testLabelDisplaySpec)
        }
    }

    @Test("testColorSpecification")
    func CharacterCountLabelTests_testColorSpecification() async throws {
        try await runLegacyTest(CharacterCountLabelTests.self) { testCase in
            try await invoke(testCase.testColorSpecification)
        }
    }

}

@Suite("Legacy XCTest - ClaudeAPIClientTests")
struct Legacy_ClaudeAPIClientTests_Suite {
    @Test("testBaseURLOverrideChangesEndpointAndOmitsEmptyKeyHeader")
    func ClaudeAPIClientTests_testBaseURLOverrideChangesEndpointAndOmitsEmptyKeyHeader() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await testCase.testBaseURLOverrideChangesEndpointAndOmitsEmptyKeyHeader()
        }
    }

    @Test("testTrailingSlashBaseURLNormalized")
    func ClaudeAPIClientTests_testTrailingSlashBaseURLNormalized() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await testCase.testTrailingSlashBaseURLNormalized()
        }
    }

    @Test("testBuildsCorrectURLRequest")
    func ClaudeAPIClientTests_testBuildsCorrectURLRequest() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await invoke(testCase.testBuildsCorrectURLRequest)
        }
    }

    @Test("testRequestBodyIncludesStream")
    func ClaudeAPIClientTests_testRequestBodyIncludesStream() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await invoke(testCase.testRequestBodyIncludesStream)
        }
    }

    @Test("testRequestBodyIncludesSystemPrompt")
    func ClaudeAPIClientTests_testRequestBodyIncludesSystemPrompt() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await invoke(testCase.testRequestBodyIncludesSystemPrompt)
        }
    }

    @Test("testRequestBodyIncludesUserMessage")
    func ClaudeAPIClientTests_testRequestBodyIncludesUserMessage() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await invoke(testCase.testRequestBodyIncludesUserMessage)
        }
    }

    @Test("testUsesCorrectModel")
    func ClaudeAPIClientTests_testUsesCorrectModel() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await invoke(testCase.testUsesCorrectModel)
        }
    }

    @Test("testMapsUnauthorizedError")
    func ClaudeAPIClientTests_testMapsUnauthorizedError() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await invoke(testCase.testMapsUnauthorizedError)
        }
    }

    @Test("testMapsRateLimitError")
    func ClaudeAPIClientTests_testMapsRateLimitError() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await invoke(testCase.testMapsRateLimitError)
        }
    }

    @Test("testMapsServerError")
    func ClaudeAPIClientTests_testMapsServerError() async throws {
        try await runLegacyTest(ClaudeAPIClientTests.self) { testCase in
            try await invoke(testCase.testMapsServerError)
        }
    }

}

@Suite("Legacy XCTest - FormatModeTests")
struct Legacy_FormatModeTests_Suite {
    @Test("testTextOnlyCase")
    func FormatModeTests_testTextOnlyCase() async throws {
        try await runLegacyTest(FormatModeTests.self) { testCase in
            try await invoke(testCase.testTextOnlyCase)
        }
    }

    @Test("testRichTextCase")
    func FormatModeTests_testRichTextCase() async throws {
        try await runLegacyTest(FormatModeTests.self) { testCase in
            try await invoke(testCase.testRichTextCase)
        }
    }

    @Test("testHwpxDirectCase")
    func FormatModeTests_testHwpxDirectCase() async throws {
        try await runLegacyTest(FormatModeTests.self) { testCase in
            try await invoke(testCase.testHwpxDirectCase)
        }
    }

    @Test("testDefaultIsTextOnly")
    func FormatModeTests_testDefaultIsTextOnly() async throws {
        try await runLegacyTest(FormatModeTests.self) { testCase in
            try await invoke(testCase.testDefaultIsTextOnly)
        }
    }

    @Test("testSendableConformance")
    func FormatModeTests_testSendableConformance() async throws {
        try await runLegacyTest(FormatModeTests.self) { testCase in
            try await invoke(testCase.testSendableConformance)
        }
    }

    @Test("testCodableConformance")
    func FormatModeTests_testCodableConformance() async throws {
        try await runLegacyTest(FormatModeTests.self) { testCase in
            try await invoke(testCase.testCodableConformance)
        }
    }

}

@Suite("Legacy XCTest - InlinePopupViewModelTranslationTests")
struct Legacy_InlinePopupViewModelTranslationTests_Suite {
    @Test("testRequestTemplateUsesPreferredLanguageForKoreanSourceTemplate")
    func InlinePopupViewModelTranslationTests_testRequestTemplateUsesPreferredLanguageForKoreanSourceTemplate() async throws {
        try await runLegacyTest(InlinePopupViewModelTranslationTests.self) { testCase in
            try await invoke(testCase.testRequestTemplateUsesPreferredLanguageForKoreanSourceTemplate)
        }
    }

    @Test("testRequestTemplateDefaultsToEnglishWhenPreferenceInvalid")
    func InlinePopupViewModelTranslationTests_testRequestTemplateDefaultsToEnglishWhenPreferenceInvalid() async throws {
        try await runLegacyTest(InlinePopupViewModelTranslationTests.self) { testCase in
            try await invoke(testCase.testRequestTemplateDefaultsToEnglishWhenPreferenceInvalid)
        }
    }

    @Test("testRequestTemplateLeavesNonTranslationTemplateUnchanged")
    func InlinePopupViewModelTranslationTests_testRequestTemplateLeavesNonTranslationTemplateUnchanged() async throws {
        try await runLegacyTest(InlinePopupViewModelTranslationTests.self) { testCase in
            try await invoke(testCase.testRequestTemplateLeavesNonTranslationTemplateUnchanged)
        }
    }

    @Test("testShowInsertConfirmationEnabledReflectsPreference")
    func InlinePopupViewModelTranslationTests_testShowInsertConfirmationEnabledReflectsPreference() async throws {
        try await runLegacyTest(InlinePopupViewModelTranslationTests.self) { testCase in
            try await invoke(testCase.testShowInsertConfirmationEnabledReflectsPreference)
        }
    }

    @Test("testAutoCopyToClipboardEnabledDefaultsTrue")
    func InlinePopupViewModelTranslationTests_testAutoCopyToClipboardEnabledDefaultsTrue() async throws {
        try await runLegacyTest(InlinePopupViewModelTranslationTests.self) { testCase in
            try await invoke(testCase.testAutoCopyToClipboardEnabledDefaultsTrue)
        }
    }

}

@Suite("Legacy XCTest - PopupHistoryIntegrationTests")
struct Legacy_PopupHistoryIntegrationTests_Suite {
    @Test("testAcceptAddsToHistory")
    func PopupHistoryIntegrationTests_testAcceptAddsToHistory() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testAcceptAddsToHistory)
        }
    }

    @Test("testAcceptWithLongTextTruncates")
    func PopupHistoryIntegrationTests_testAcceptWithLongTextTruncates() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testAcceptWithLongTextTruncates)
        }
    }

    @Test("testRejectDoesNotAddToHistory")
    func PopupHistoryIntegrationTests_testRejectDoesNotAddToHistory() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testRejectDoesNotAddToHistory)
        }
    }

    @Test("testRejectAfterStreamingDoesNotAdd")
    func PopupHistoryIntegrationTests_testRejectAfterStreamingDoesNotAdd() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testRejectAfterStreamingDoesNotAdd)
        }
    }

    @Test("testCancelDuringStreamingDoesNotAdd")
    func PopupHistoryIntegrationTests_testCancelDuringStreamingDoesNotAdd() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testCancelDuringStreamingDoesNotAdd)
        }
    }

    @Test("testHistoryMaintainsMax5Entries")
    func PopupHistoryIntegrationTests_testHistoryMaintainsMax5Entries() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testHistoryMaintainsMax5Entries)
        }
    }

    @Test("testOldestEntryRemovedOnOverflow")
    func PopupHistoryIntegrationTests_testOldestEntryRemovedOnOverflow() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testOldestEntryRemovedOnOverflow)
        }
    }

    @Test("testMostRecentEntriesPreservedOnOverflow")
    func PopupHistoryIntegrationTests_testMostRecentEntriesPreservedOnOverflow() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testMostRecentEntriesPreservedOnOverflow)
        }
    }

    @Test("testConcurrentAcceptOperations")
    func PopupHistoryIntegrationTests_testConcurrentAcceptOperations() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testConcurrentAcceptOperations)
        }
    }

    @Test("testHistoryAfterAcceptRejectSequence")
    func PopupHistoryIntegrationTests_testHistoryAfterAcceptRejectSequence() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testHistoryAfterAcceptRejectSequence)
        }
    }

    @Test("testHistoryUpdatedOnlyOnCompletedPhaseAccept")
    func PopupHistoryIntegrationTests_testHistoryUpdatedOnlyOnCompletedPhaseAccept() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testHistoryUpdatedOnlyOnCompletedPhaseAccept)
        }
    }

    @Test("testHistoryNotUpdatedDuringStreamingPhase")
    func PopupHistoryIntegrationTests_testHistoryNotUpdatedDuringStreamingPhase() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testHistoryNotUpdatedDuringStreamingPhase)
        }
    }

    @Test("testHistoryNotUpdatedDuringErrorPhase")
    func PopupHistoryIntegrationTests_testHistoryNotUpdatedDuringErrorPhase() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testHistoryNotUpdatedDuringErrorPhase)
        }
    }

    @Test("testFromTransformationFactory")
    func PopupHistoryIntegrationTests_testFromTransformationFactory() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testFromTransformationFactory)
        }
    }

    @Test("testClearThenReadd")
    func PopupHistoryIntegrationTests_testClearThenReadd() async throws {
        try await runLegacyTest(PopupHistoryIntegrationTests.self) { testCase in
            try await invoke(testCase.testClearThenReadd)
        }
    }

}

@Suite("Legacy XCTest - SettingsKeychainIntegrationTests")
struct Legacy_SettingsKeychainIntegrationTests_Suite {
    @Test("testSaveAndLoadAPIKeyCycle")
    func SettingsKeychainIntegrationTests_testSaveAndLoadAPIKeyCycle() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testSaveAndLoadAPIKeyCycle)
        }
    }

    @Test("testMaskedKeyAfterSave")
    func SettingsKeychainIntegrationTests_testMaskedKeyAfterSave() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testMaskedKeyAfterSave)
        }
    }

    @Test("testMaskedKeyNotConfiguredWhenEmpty")
    func SettingsKeychainIntegrationTests_testMaskedKeyNotConfiguredWhenEmpty() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testMaskedKeyNotConfiguredWhenEmpty)
        }
    }

    @Test("testUpdatingAPIKeyReplacesOld")
    func SettingsKeychainIntegrationTests_testUpdatingAPIKeyReplacesOld() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testUpdatingAPIKeyReplacesOld)
        }
    }

    @Test("testDeletingAPIKeyClears")
    func SettingsKeychainIntegrationTests_testDeletingAPIKeyClears() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testDeletingAPIKeyClears)
        }
    }

    @Test("testMaskedKeyNotConfiguredAfterDelete")
    func SettingsKeychainIntegrationTests_testMaskedKeyNotConfiguredAfterDelete() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testMaskedKeyNotConfiguredAfterDelete)
        }
    }

    @Test("testInvalidKeyIsNotSaved")
    func SettingsKeychainIntegrationTests_testInvalidKeyIsNotSaved() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testInvalidKeyIsNotSaved)
        }
    }

    @Test("testValidationErrorSetForInvalidKey")
    func SettingsKeychainIntegrationTests_testValidationErrorSetForInvalidKey() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testValidationErrorSetForInvalidKey)
        }
    }

    @Test("testHasAPIKeyAfterSave")
    func SettingsKeychainIntegrationTests_testHasAPIKeyAfterSave() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testHasAPIKeyAfterSave)
        }
    }

    @Test("testHasAPIKeyAfterDelete")
    func SettingsKeychainIntegrationTests_testHasAPIKeyAfterDelete() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testHasAPIKeyAfterDelete)
        }
    }

    @Test("testPreferencesPersistIndependentlyOfAPIKey")
    func SettingsKeychainIntegrationTests_testPreferencesPersistIndependentlyOfAPIKey() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testPreferencesPersistIndependentlyOfAPIKey)
        }
    }

    @Test("testAPIKeyNeverInUserDefaults")
    func SettingsKeychainIntegrationTests_testAPIKeyNeverInUserDefaults() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testAPIKeyNeverInUserDefaults)
        }
    }

    @Test("testConnectionTestWithValidKey")
    func SettingsKeychainIntegrationTests_testConnectionTestWithValidKey() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testConnectionTestWithValidKey)
        }
    }

    @Test("testConnectionTestWithNoKey")
    func SettingsKeychainIntegrationTests_testConnectionTestWithNoKey() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testConnectionTestWithNoKey)
        }
    }

    @Test("testSaveSuccessFlagSetAfterSave")
    func SettingsKeychainIntegrationTests_testSaveSuccessFlagSetAfterSave() async throws {
        try await runLegacyTest(SettingsKeychainIntegrationTests.self) { testCase in
            try await invoke(testCase.testSaveSuccessFlagSetAfterSave)
        }
    }

}

@Suite("Legacy XCTest - KeychainServiceTests")
struct Legacy_KeychainServiceTests_Suite {
    @Test("testStoresAPIKey")
    func KeychainServiceTests_testStoresAPIKey() async throws {
        try await runLegacyTest(KeychainServiceTests.self) { testCase in
            try await invoke(testCase.testStoresAPIKey)
        }
    }

    @Test("testRetrievesStoredAPIKey")
    func KeychainServiceTests_testRetrievesStoredAPIKey() async throws {
        try await runLegacyTest(KeychainServiceTests.self) { testCase in
            try await invoke(testCase.testRetrievesStoredAPIKey)
        }
    }

    @Test("testReturnsNilWhenEmpty")
    func KeychainServiceTests_testReturnsNilWhenEmpty() async throws {
        try await runLegacyTest(KeychainServiceTests.self) { testCase in
            try await invoke(testCase.testReturnsNilWhenEmpty)
        }
    }

    @Test("testUpdatesExistingKey")
    func KeychainServiceTests_testUpdatesExistingKey() async throws {
        try await runLegacyTest(KeychainServiceTests.self) { testCase in
            try await invoke(testCase.testUpdatesExistingKey)
        }
    }

    @Test("testDeletesAPIKey")
    func KeychainServiceTests_testDeletesAPIKey() async throws {
        try await runLegacyTest(KeychainServiceTests.self) { testCase in
            try await invoke(testCase.testDeletesAPIKey)
        }
    }

    @Test("testUsesCorrectServiceID")
    func KeychainServiceTests_testUsesCorrectServiceID() async throws {
        try await runLegacyTest(KeychainServiceTests.self) { testCase in
            try await invoke(testCase.testUsesCorrectServiceID)
        }
    }

}

@Suite("Legacy XCTest - MenuBarHistoryTests")
struct Legacy_MenuBarHistoryTests_Suite {
    @Test("testEmptyHistoryReturnsNoRecords")
    func MenuBarHistoryTests_testEmptyHistoryReturnsNoRecords() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testEmptyHistoryReturnsNoRecords)
        }
    }

    @Test("testHistoryWithFiveEntries")
    func MenuBarHistoryTests_testHistoryWithFiveEntries() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testHistoryWithFiveEntries)
        }
    }

    @Test("testHistoryWithMoreThanFiveEntriesLimitsToFive")
    func MenuBarHistoryTests_testHistoryWithMoreThanFiveEntriesLimitsToFive() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testHistoryWithMoreThanFiveEntriesLimitsToFive)
        }
    }

    @Test("testMenuItemTitleFormat")
    func MenuBarHistoryTests_testMenuItemTitleFormat() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testMenuItemTitleFormat)
        }
    }

    @Test("testMenuItemTitleNormalizesWhitespace")
    func MenuBarHistoryTests_testMenuItemTitleNormalizesWhitespace() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testMenuItemTitleNormalizesWhitespace)
        }
    }

    @Test("testMenuItemTitleUsesEmptyPlaceholder")
    func MenuBarHistoryTests_testMenuItemTitleUsesEmptyPlaceholder() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testMenuItemTitleUsesEmptyPlaceholder)
        }
    }

    @Test("testMenuItemTitleUseTruncatedText")
    func MenuBarHistoryTests_testMenuItemTitleUseTruncatedText() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testMenuItemTitleUseTruncatedText)
        }
    }

    @Test("testHistoryEntryResultTextAvailableForCopy")
    func MenuBarHistoryTests_testHistoryEntryResultTextAvailableForCopy() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testHistoryEntryResultTextAvailableForCopy)
        }
    }

    @Test("testCopyHistoryItemCopiesResultToPasteboard")
    func MenuBarHistoryTests_testCopyHistoryItemCopiesResultToPasteboard() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testCopyHistoryItemCopiesResultToPasteboard)
        }
    }

    @Test("testClearHistoryMenuRemovesRecords")
    func MenuBarHistoryTests_testClearHistoryMenuRemovesRecords() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testClearHistoryMenuRemovesRecords)
        }
    }

    @Test("testNewestEntriesAppearFirstWhenReversed")
    func MenuBarHistoryTests_testNewestEntriesAppearFirstWhenReversed() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testNewestEntriesAppearFirstWhenReversed)
        }
    }

    @Test("testHandlingSpecialCharacters")
    func MenuBarHistoryTests_testHandlingSpecialCharacters() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testHandlingSpecialCharacters)
        }
    }

    @Test("testHandlingEmojiInText")
    func MenuBarHistoryTests_testHandlingEmojiInText() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testHandlingEmojiInText)
        }
    }

    @Test("testHandlingEmptyText")
    func MenuBarHistoryTests_testHandlingEmptyText() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testHandlingEmptyText)
        }
    }

    @Test("testEmptyStateMenuItemSpec")
    func MenuBarHistoryTests_testEmptyStateMenuItemSpec() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testEmptyStateMenuItemSpec)
        }
    }

    @Test("testHistoryMenuItemSpec")
    func MenuBarHistoryTests_testHistoryMenuItemSpec() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testHistoryMenuItemSpec)
        }
    }

    @Test("testBuildHistorySubmenuIncludesClearAction")
    func MenuBarHistoryTests_testBuildHistorySubmenuIncludesClearAction() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testBuildHistorySubmenuIncludesClearAction)
        }
    }

    @Test("testRecordHasMenuDisplayFields")
    func MenuBarHistoryTests_testRecordHasMenuDisplayFields() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testRecordHasMenuDisplayFields)
        }
    }

    @Test("testAccessibilityDiagnosticsMenuTitleIncludesStatusAndWindowTitle")
    func MenuBarHistoryTests_testAccessibilityDiagnosticsMenuTitleIncludesStatusAndWindowTitle() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testAccessibilityDiagnosticsMenuTitleIncludesStatusAndWindowTitle)
        }
    }

    @Test("testClearAccessibilityDiagnosticsRemovesStoredDiagnostics")
    func MenuBarHistoryTests_testClearAccessibilityDiagnosticsRemovesStoredDiagnostics() async throws {
        try await runLegacyTest(MenuBarHistoryTests.self) { testCase in
            try await invoke(testCase.testClearAccessibilityDiagnosticsRemovesStoredDiagnostics)
        }
    }

}

@Suite("Legacy XCTest - PopupAnimatorTests")
struct Legacy_PopupAnimatorTests_Suite {
    @Test("testPopupAnimatorConformsToProtocol")
    func PopupAnimatorTests_testPopupAnimatorConformsToProtocol() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testPopupAnimatorConformsToProtocol)
        }
    }

    @Test("testMockPopupAnimatorConformsToProtocol")
    func PopupAnimatorTests_testMockPopupAnimatorConformsToProtocol() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testMockPopupAnimatorConformsToProtocol)
        }
    }

    @Test("testAnimateAppearDoesNotCrash")
    func PopupAnimatorTests_testAnimateAppearDoesNotCrash() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testAnimateAppearDoesNotCrash)
        }
    }

    @Test("testAnimateAppearNoLayerDoesNotCrash")
    func PopupAnimatorTests_testAnimateAppearNoLayerDoesNotCrash() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testAnimateAppearNoLayerDoesNotCrash)
        }
    }

    @Test("testAnimateAppearSetsOpacityToOne")
    func PopupAnimatorTests_testAnimateAppearSetsOpacityToOne() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testAnimateAppearSetsOpacityToOne)
        }
    }

    @Test("testAnimateAppearSetsIdentityTransform")
    func PopupAnimatorTests_testAnimateAppearSetsIdentityTransform() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testAnimateAppearSetsIdentityTransform)
        }
    }

    @Test("testAnimateDismissCallsCompletion")
    func PopupAnimatorTests_testAnimateDismissCallsCompletion() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testAnimateDismissCallsCompletion)
        }
    }

    @Test("testAnimateDismissNoLayerCallsCompletion")
    func PopupAnimatorTests_testAnimateDismissNoLayerCallsCompletion() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testAnimateDismissNoLayerCallsCompletion)
        }
    }

    @Test("testAnimateDismissSetsOpacityToZero")
    func PopupAnimatorTests_testAnimateDismissSetsOpacityToZero() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testAnimateDismissSetsOpacityToZero)
        }
    }

    @Test("testRapidAppearDismissSequence")
    func PopupAnimatorTests_testRapidAppearDismissSequence() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testRapidAppearDismissSequence)
        }
    }

    @Test("testAnimationWithZeroSizedView")
    func PopupAnimatorTests_testAnimationWithZeroSizedView() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testAnimationWithZeroSizedView)
        }
    }

    @Test("testMockTracksAppearCalls")
    func PopupAnimatorTests_testMockTracksAppearCalls() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testMockTracksAppearCalls)
        }
    }

    @Test("testMockTracksDismissCalls")
    func PopupAnimatorTests_testMockTracksDismissCalls() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testMockTracksDismissCalls)
        }
    }

    @Test("testMockResetClearsState")
    func PopupAnimatorTests_testMockResetClearsState() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testMockResetClearsState)
        }
    }

    @Test("testMockSetsLayerStateOnAppear")
    func PopupAnimatorTests_testMockSetsLayerStateOnAppear() async throws {
        try await runLegacyTest(PopupAnimatorTests.self) { testCase in
            try await invoke(testCase.testMockSetsLayerStateOnAppear)
        }
    }

}

@Suite("Legacy XCTest - PopupPositionerTests")
struct Legacy_PopupPositionerTests_Suite {
    @Test("testPositionsBelowCursor")
    func PopupPositionerTests_testPositionsBelowCursor() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testPositionsBelowCursor)
        }
    }

    @Test("testFlipsAboveCursorWhenNearBottom")
    func PopupPositionerTests_testFlipsAboveCursorWhenNearBottom() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testFlipsAboveCursorWhenNearBottom)
        }
    }

    @Test("testClampsToRightEdge")
    func PopupPositionerTests_testClampsToRightEdge() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testClampsToRightEdge)
        }
    }

    @Test("testClampsToLeftEdge")
    func PopupPositionerTests_testClampsToLeftEdge() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testClampsToLeftEdge)
        }
    }

    @Test("testHandlesMultiMonitorOffset")
    func PopupPositionerTests_testHandlesMultiMonitorOffset() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testHandlesMultiMonitorOffset)
        }
    }

    @Test("testUses24ptOffset")
    func PopupPositionerTests_testUses24ptOffset() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testUses24ptOffset)
        }
    }

    @Test("testClampsToTopEdge")
    func PopupPositionerTests_testClampsToTopEdge() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testClampsToTopEdge)
        }
    }

    @Test("testPositionsRelativeToAnchorRect")
    func PopupPositionerTests_testPositionsRelativeToAnchorRect() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testPositionsRelativeToAnchorRect)
        }
    }

    @Test("testAnchorRectFlipsAboveWhenNearBottom")
    func PopupPositionerTests_testAnchorRectFlipsAboveWhenNearBottom() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testAnchorRectFlipsAboveWhenNearBottom)
        }
    }

    @Test("testAnchorRectClampsToLeftEdgeAfterCaretInset")
    func PopupPositionerTests_testAnchorRectClampsToLeftEdgeAfterCaretInset() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testAnchorRectClampsToLeftEdgeAfterCaretInset)
        }
    }

    @Test("testPreferredPopupSizeUsesContentFittingHeight")
    func PopupPositionerTests_testPreferredPopupSizeUsesContentFittingHeight() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testPreferredPopupSizeUsesContentFittingHeight)
        }
    }

    @Test("testPreferredPopupSizeClampsToMinimumAndAvailableHeight")
    func PopupPositionerTests_testPreferredPopupSizeClampsToMinimumAndAvailableHeight() async throws {
        try await runLegacyTest(PopupPositionerTests.self) { testCase in
            try await invoke(testCase.testPreferredPopupSizeClampsToMinimumAndAvailableHeight)
        }
    }

}

@Suite("Legacy XCTest - PromptTemplateTests")
struct Legacy_PromptTemplateTests_Suite {
    @Test("testRewriteCase")
    func PromptTemplateTests_testRewriteCase() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testRewriteCase)
        }
    }

    @Test("testTranslateKoToEnCase")
    func PromptTemplateTests_testTranslateKoToEnCase() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testTranslateKoToEnCase)
        }
    }

    @Test("testTranslateEnToKoCase")
    func PromptTemplateTests_testTranslateEnToKoCase() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testTranslateEnToKoCase)
        }
    }

    @Test("testSummarizeCase")
    func PromptTemplateTests_testSummarizeCase() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testSummarizeCase)
        }
    }

    @Test("testExpandCase")
    func PromptTemplateTests_testExpandCase() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testExpandCase)
        }
    }

    @Test("testFixGrammarCase")
    func PromptTemplateTests_testFixGrammarCase() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testFixGrammarCase)
        }
    }

    @Test("testCustomCase")
    func PromptTemplateTests_testCustomCase() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testCustomCase)
        }
    }

    @Test("testSystemPromptForRewrite")
    func PromptTemplateTests_testSystemPromptForRewrite() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testSystemPromptForRewrite)
        }
    }

    @Test("testSystemPromptForTranslateKoToEn")
    func PromptTemplateTests_testSystemPromptForTranslateKoToEn() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testSystemPromptForTranslateKoToEn)
        }
    }

    @Test("testSystemPromptForSummarize")
    func PromptTemplateTests_testSystemPromptForSummarize() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testSystemPromptForSummarize)
        }
    }

    @Test("testSystemPromptForCustom")
    func PromptTemplateTests_testSystemPromptForCustom() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testSystemPromptForCustom)
        }
    }

    @Test("testDisplayNameReturnsName")
    func PromptTemplateTests_testDisplayNameReturnsName() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testDisplayNameReturnsName)
        }
    }

    @Test("testAllPredefinedHasMinimumCount")
    func PromptTemplateTests_testAllPredefinedHasMinimumCount() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testAllPredefinedHasMinimumCount)
        }
    }

    @Test("testSendableConformance")
    func PromptTemplateTests_testSendableConformance() async throws {
        try await runLegacyTest(PromptTemplateTests.self) { testCase in
            try await invoke(testCase.testSendableConformance)
        }
    }

}

@Suite("Legacy XCTest - SettingsViewModelTests")
struct Legacy_SettingsViewModelTests_Suite {
    @Test("testDefaultTemplateIdHasValue")
    func SettingsViewModelTests_testDefaultTemplateIdHasValue() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testDefaultTemplateIdHasValue)
        }
    }

    @Test("testDefaultTemplateIdMigratesFromDisplayName")
    func SettingsViewModelTests_testDefaultTemplateIdMigratesFromDisplayName() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testDefaultTemplateIdMigratesFromDisplayName)
        }
    }

    @Test("testPreferredLanguageDefaultValue")
    func SettingsViewModelTests_testPreferredLanguageDefaultValue() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testPreferredLanguageDefaultValue)
        }
    }

    @Test("testStreamingAnimationEnabledDefaultValue")
    func SettingsViewModelTests_testStreamingAnimationEnabledDefaultValue() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testStreamingAnimationEnabledDefaultValue)
        }
    }

    @Test("testShowInsertConfirmationDefaultValue")
    func SettingsViewModelTests_testShowInsertConfirmationDefaultValue() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testShowInsertConfirmationDefaultValue)
        }
    }

    @Test("testAutoCopyToClipboardDefaultValue")
    func SettingsViewModelTests_testAutoCopyToClipboardDefaultValue() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testAutoCopyToClipboardDefaultValue)
        }
    }

    @Test("testValidateAPIKey_validFormat")
    func SettingsViewModelTests_testValidateAPIKey_validFormat() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testValidateAPIKey_validFormat)
        }
    }

    @Test("testValidateAPIKey_empty")
    func SettingsViewModelTests_testValidateAPIKey_empty() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testValidateAPIKey_empty)
        }
    }

    @Test("testValidateAPIKey_wrongPrefix")
    func SettingsViewModelTests_testValidateAPIKey_wrongPrefix() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testValidateAPIKey_wrongPrefix)
        }
    }

    @Test("testValidateAPIKey_tooShort")
    func SettingsViewModelTests_testValidateAPIKey_tooShort() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testValidateAPIKey_tooShort)
        }
    }

    @Test("testValidateAPIKey_whitespaceOnly")
    func SettingsViewModelTests_testValidateAPIKey_whitespaceOnly() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testValidateAPIKey_whitespaceOnly)
        }
    }

    @Test("testValidateAPIKey_clearsPreviousError")
    func SettingsViewModelTests_testValidateAPIKey_clearsPreviousError() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testValidateAPIKey_clearsPreviousError)
        }
    }

    @Test("testAPIKeyMasked_existingKey")
    func SettingsViewModelTests_testAPIKeyMasked_existingKey() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testAPIKeyMasked_existingKey)
        }
    }

    @Test("testAPIKeyMasked_notConfigured")
    func SettingsViewModelTests_testAPIKeyMasked_notConfigured() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testAPIKeyMasked_notConfigured)
        }
    }

    @Test("testAPIKeyMasked_shortKey")
    func SettingsViewModelTests_testAPIKeyMasked_shortKey() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testAPIKeyMasked_shortKey)
        }
    }

    @Test("testAPIKeyMasked_fiveChars")
    func SettingsViewModelTests_testAPIKeyMasked_fiveChars() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testAPIKeyMasked_fiveChars)
        }
    }

    @Test("testSaveAPIKey_valid")
    func SettingsViewModelTests_testSaveAPIKey_valid() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testSaveAPIKey_valid)
        }
    }

    @Test("testSaveAPIKey_postsChangeNotification")
    func SettingsViewModelTests_testSaveAPIKey_postsChangeNotification() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testSaveAPIKey_postsChangeNotification)
        }
    }

    @Test("testSaveAPIKey_invalid")
    func SettingsViewModelTests_testSaveAPIKey_invalid() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testSaveAPIKey_invalid)
        }
    }

    @Test("testSaveAPIKey_keychainError")
    func SettingsViewModelTests_testSaveAPIKey_keychainError() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testSaveAPIKey_keychainError)
        }
    }

    @Test("testDeleteAPIKey")
    func SettingsViewModelTests_testDeleteAPIKey() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testDeleteAPIKey)
        }
    }

    @Test("testDeleteAPIKey_postsChangeNotification")
    func SettingsViewModelTests_testDeleteAPIKey_postsChangeNotification() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testDeleteAPIKey_postsChangeNotification)
        }
    }

    @Test("testHasAPIKey_true")
    func SettingsViewModelTests_testHasAPIKey_true() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testHasAPIKey_true)
        }
    }

    @Test("testHasAPIKey_false")
    func SettingsViewModelTests_testHasAPIKey_false() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testHasAPIKey_false)
        }
    }

    @Test("testPreferredLanguagePersistsToUserDefaults")
    func SettingsViewModelTests_testPreferredLanguagePersistsToUserDefaults() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testPreferredLanguagePersistsToUserDefaults)
        }
    }

    @Test("testStreamingAnimationEnabledPersistsToUserDefaults")
    func SettingsViewModelTests_testStreamingAnimationEnabledPersistsToUserDefaults() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testStreamingAnimationEnabledPersistsToUserDefaults)
        }
    }

    @Test("testDefaultTemplateIdPersistsToUserDefaults")
    func SettingsViewModelTests_testDefaultTemplateIdPersistsToUserDefaults() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testDefaultTemplateIdPersistsToUserDefaults)
        }
    }

    @Test("testShowInsertConfirmationPersistsToUserDefaults")
    func SettingsViewModelTests_testShowInsertConfirmationPersistsToUserDefaults() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testShowInsertConfirmationPersistsToUserDefaults)
        }
    }

    @Test("testAutoCopyToClipboardPersistsToUserDefaults")
    func SettingsViewModelTests_testAutoCopyToClipboardPersistsToUserDefaults() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testAutoCopyToClipboardPersistsToUserDefaults)
        }
    }

    @Test("testSaveAndLoadWindowPosition")
    func SettingsViewModelTests_testSaveAndLoadWindowPosition() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testSaveAndLoadWindowPosition)
        }
    }

    @Test("testLoadWindowPosition_notSaved")
    func SettingsViewModelTests_testLoadWindowPosition_notSaved() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testLoadWindowPosition_notSaved)
        }
    }

    @Test("testPreferredLanguageCases")
    func SettingsViewModelTests_testPreferredLanguageCases() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testPreferredLanguageCases)
        }
    }

    @Test("testPreferredLanguageDisplayNames")
    func SettingsViewModelTests_testPreferredLanguageDisplayNames() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testPreferredLanguageDisplayNames)
        }
    }

    @Test("testPreferredLanguageRawValues")
    func SettingsViewModelTests_testPreferredLanguageRawValues() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testPreferredLanguageRawValues)
        }
    }

    @Test("testTestConnection_noKey")
    func SettingsViewModelTests_testTestConnection_noKey() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testTestConnection_noKey)
        }
    }

    @Test("testTestConnection_setsLoadingState")
    func SettingsViewModelTests_testTestConnection_setsLoadingState() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testTestConnection_setsLoadingState)
        }
    }

    @Test("testNoAPIKeyInUserDefaults")
    func SettingsViewModelTests_testNoAPIKeyInUserDefaults() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testNoAPIKeyInUserDefaults)
        }
    }

    @Test("testConnectionTestResult_success")
    func SettingsViewModelTests_testConnectionTestResult_success() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testConnectionTestResult_success)
        }
    }

    @Test("testConnectionTestResult_failure")
    func SettingsViewModelTests_testConnectionTestResult_failure() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testConnectionTestResult_failure)
        }
    }

    @Test("testConnectionTestResult_equatable")
    func SettingsViewModelTests_testConnectionTestResult_equatable() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testConnectionTestResult_equatable)
        }
    }

    @Test("testSettingsError_descriptions")
    func SettingsViewModelTests_testSettingsError_descriptions() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testSettingsError_descriptions)
        }
    }

    @Test("testSettingsStorageKeyRawValues")
    func SettingsViewModelTests_testSettingsStorageKeyRawValues() async throws {
        try await runLegacyTest(SettingsViewModelTests.self) { testCase in
            try await invoke(testCase.testSettingsStorageKeyRawValues)
        }
    }

}

@Suite("Legacy XCTest - StreamingResponseHandlerTests")
struct Legacy_StreamingResponseHandlerTests_Suite {
    @Test("testExtractsDeltaFromContentBlockDelta")
    func StreamingResponseHandlerTests_testExtractsDeltaFromContentBlockDelta() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testExtractsDeltaFromContentBlockDelta)
        }
    }

    @Test("testReturnsNilForNonDeltaEvents")
    func StreamingResponseHandlerTests_testReturnsNilForNonDeltaEvents() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testReturnsNilForNonDeltaEvents)
        }
    }

    @Test("testDetectsMessageStop")
    func StreamingResponseHandlerTests_testDetectsMessageStop() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testDetectsMessageStop)
        }
    }

    @Test("testNonStopEventReturnsFalse")
    func StreamingResponseHandlerTests_testNonStopEventReturnsFalse() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testNonStopEventReturnsFalse)
        }
    }

    @Test("testHandlesUnicodeDelta")
    func StreamingResponseHandlerTests_testHandlesUnicodeDelta() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testHandlesUnicodeDelta)
        }
    }

    @Test("testHandlesEmptyDelta")
    func StreamingResponseHandlerTests_testHandlesEmptyDelta() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testHandlesEmptyDelta)
        }
    }

    @Test("testParsesSSEDataLine")
    func StreamingResponseHandlerTests_testParsesSSEDataLine() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testParsesSSEDataLine)
        }
    }

    @Test("testReturnsNilForNonDataLine")
    func StreamingResponseHandlerTests_testReturnsNilForNonDataLine() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testReturnsNilForNonDataLine)
        }
    }

    @Test("testReturnsNilForDoneLine")
    func StreamingResponseHandlerTests_testReturnsNilForDoneLine() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testReturnsNilForDoneLine)
        }
    }

    @Test("testDetectsMessageDeltaWithUsage")
    func StreamingResponseHandlerTests_testDetectsMessageDeltaWithUsage() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testDetectsMessageDeltaWithUsage)
        }
    }

    @Test("testDetectsMessageStartWithUsage")
    func StreamingResponseHandlerTests_testDetectsMessageStartWithUsage() async throws {
        try await runLegacyTest(StreamingResponseHandlerTests.self) { testCase in
            try await invoke(testCase.testDetectsMessageStartWithUsage)
        }
    }

}

@Suite("Legacy XCTest - StreamingResultViewTests")
struct Legacy_StreamingResultViewTests_Suite {
    @Test("testInitializationWithAnimationEnabled")
    func StreamingResultViewTests_testInitializationWithAnimationEnabled() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testInitializationWithAnimationEnabled)
        }
    }

    @Test("testInitializationWithAnimationDisabled")
    func StreamingResultViewTests_testInitializationWithAnimationDisabled() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testInitializationWithAnimationDisabled)
        }
    }

    @Test("testInitializationWithEmptyText")
    func StreamingResultViewTests_testInitializationWithEmptyText() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testInitializationWithEmptyText)
        }
    }

    @Test("testInitializationWithLongText")
    func StreamingResultViewTests_testInitializationWithLongText() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testInitializationWithLongText)
        }
    }

    @Test("testAnimationDurationIs30ms")
    func StreamingResultViewTests_testAnimationDurationIs30ms() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testAnimationDurationIs30ms)
        }
    }

    @Test("testAnimationEnabledModeUsesTransition")
    func StreamingResultViewTests_testAnimationEnabledModeUsesTransition() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testAnimationEnabledModeUsesTransition)
        }
    }

    @Test("testAnimationDisabledModeShowsInstantDisplay")
    func StreamingResultViewTests_testAnimationDisabledModeShowsInstantDisplay() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testAnimationDisabledModeShowsInstantDisplay)
        }
    }

    @Test("testTextAppendExtractsNewCharacters")
    func StreamingResultViewTests_testTextAppendExtractsNewCharacters() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testTextAppendExtractsNewCharacters)
        }
    }

    @Test("testTextAppendFromEmpty")
    func StreamingResultViewTests_testTextAppendFromEmpty() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testTextAppendFromEmpty)
        }
    }

    @Test("testTextAppendSingleCharacter")
    func StreamingResultViewTests_testTextAppendSingleCharacter() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testTextAppendSingleCharacter)
        }
    }

    @Test("testTextShrinkDoesNotAnimate")
    func StreamingResultViewTests_testTextShrinkDoesNotAnimate() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testTextShrinkDoesNotAnimate)
        }
    }

    @Test("testTextUnchangedDoesNotAnimate")
    func StreamingResultViewTests_testTextUnchangedDoesNotAnimate() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testTextUnchangedDoesNotAnimate)
        }
    }

    @Test("testAutoScrollSpec")
    func StreamingResultViewTests_testAutoScrollSpec() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testAutoScrollSpec)
        }
    }

    @Test("testTextExtractionPerformance")
    func StreamingResultViewTests_testTextExtractionPerformance() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testTextExtractionPerformance)
        }
    }

    @Test("testInitialDisplayedTextMatchesInput")
    func StreamingResultViewTests_testInitialDisplayedTextMatchesInput() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testInitialDisplayedTextMatchesInput)
        }
    }

    @Test("testAnimatingTextEmptyAfterMerge")
    func StreamingResultViewTests_testAnimatingTextEmptyAfterMerge() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testAnimatingTextEmptyAfterMerge)
        }
    }

    @Test("testStreamingWithKoreanText")
    func StreamingResultViewTests_testStreamingWithKoreanText() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testStreamingWithKoreanText)
        }
    }

    @Test("testStreamingWithEmojiText")
    func StreamingResultViewTests_testStreamingWithEmojiText() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testStreamingWithEmojiText)
        }
    }

    @Test("testTextExtractionWithMultiByteCharacters")
    func StreamingResultViewTests_testTextExtractionWithMultiByteCharacters() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testTextExtractionWithMultiByteCharacters)
        }
    }

    @Test("testAnimationSettingFromSettingsViewModel")
    func StreamingResultViewTests_testAnimationSettingFromSettingsViewModel() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testAnimationSettingFromSettingsViewModel)
        }
    }

    @Test("testAnimationDisabledViaSettings")
    func StreamingResultViewTests_testAnimationDisabledViaSettings() async throws {
        try await runLegacyTest(StreamingResultViewTests.self) { testCase in
            try await invoke(testCase.testAnimationDisabledViaSettings)
        }
    }

}

@Suite("Legacy XCTest - TextSelectionTests")
struct Legacy_TextSelectionTests_Suite {
    @Test("testInitializesWithProperties")
    func TextSelectionTests_testInitializesWithProperties() async throws {
        try await runLegacyTest(TextSelectionTests.self) { testCase in
            try await invoke(testCase.testInitializesWithProperties)
        }
    }

    @Test("testIsEmptyForEmptyText")
    func TextSelectionTests_testIsEmptyForEmptyText() async throws {
        try await runLegacyTest(TextSelectionTests.self) { testCase in
            try await invoke(testCase.testIsEmptyForEmptyText)
        }
    }

    @Test("testIsEmptyForNonEmptyText")
    func TextSelectionTests_testIsEmptyForNonEmptyText() async throws {
        try await runLegacyTest(TextSelectionTests.self) { testCase in
            try await invoke(testCase.testIsEmptyForNonEmptyText)
        }
    }

    @Test("testCharacterCountIsCorrect")
    func TextSelectionTests_testCharacterCountIsCorrect() async throws {
        try await runLegacyTest(TextSelectionTests.self) { testCase in
            try await invoke(testCase.testCharacterCountIsCorrect)
        }
    }

    @Test("testHandlesUnicodeText")
    func TextSelectionTests_testHandlesUnicodeText() async throws {
        try await runLegacyTest(TextSelectionTests.self) { testCase in
            try await invoke(testCase.testHandlesUnicodeText)
        }
    }

    @Test("testIsLongForLargeText")
    func TextSelectionTests_testIsLongForLargeText() async throws {
        try await runLegacyTest(TextSelectionTests.self) { testCase in
            try await invoke(testCase.testIsLongForLargeText)
        }
    }

    @Test("testIsLongForShortText")
    func TextSelectionTests_testIsLongForShortText() async throws {
        try await runLegacyTest(TextSelectionTests.self) { testCase in
            try await invoke(testCase.testIsLongForShortText)
        }
    }

    @Test("testSendableConformance")
    func TextSelectionTests_testSendableConformance() async throws {
        try await runLegacyTest(TextSelectionTests.self) { testCase in
            try await invoke(testCase.testSendableConformance)
        }
    }

}

@Suite("Legacy XCTest - TextTransformRequestTests")
struct Legacy_TextTransformRequestTests_Suite {
    @Test("testInitializesWithRequiredProperties")
    func TextTransformRequestTests_testInitializesWithRequiredProperties() async throws {
        try await runLegacyTest(TextTransformRequestTests.self) { testCase in
            try await invoke(testCase.testInitializesWithRequiredProperties)
        }
    }

    @Test("testIncludesCustomPrompt")
    func TextTransformRequestTests_testIncludesCustomPrompt() async throws {
        try await runLegacyTest(TextTransformRequestTests.self) { testCase in
            try await invoke(testCase.testIncludesCustomPrompt)
        }
    }

    @Test("testSendableConformance")
    func TextTransformRequestTests_testSendableConformance() async throws {
        try await runLegacyTest(TextTransformRequestTests.self) { testCase in
            try await invoke(testCase.testSendableConformance)
        }
    }

    @Test("testDefaultMaxTokens")
    func TextTransformRequestTests_testDefaultMaxTokens() async throws {
        try await runLegacyTest(TextTransformRequestTests.self) { testCase in
            try await invoke(testCase.testDefaultMaxTokens)
        }
    }

    @Test("testCustomMaxTokens")
    func TextTransformRequestTests_testCustomMaxTokens() async throws {
        try await runLegacyTest(TextTransformRequestTests.self) { testCase in
            try await invoke(testCase.testCustomMaxTokens)
        }
    }

}

@Suite("Legacy XCTest - TextTransformResultTests")
struct Legacy_TextTransformResultTests_Suite {
    @Test("testInitializesWithTransformedText")
    func TextTransformResultTests_testInitializesWithTransformedText() async throws {
        try await runLegacyTest(TextTransformResultTests.self) { testCase in
            try await invoke(testCase.testInitializesWithTransformedText)
        }
    }

    @Test("testTracksTokenUsage")
    func TextTransformResultTests_testTracksTokenUsage() async throws {
        try await runLegacyTest(TextTransformResultTests.self) { testCase in
            try await invoke(testCase.testTracksTokenUsage)
        }
    }

    @Test("testDefaultTokenUsageIsNil")
    func TextTransformResultTests_testDefaultTokenUsageIsNil() async throws {
        try await runLegacyTest(TextTransformResultTests.self) { testCase in
            try await invoke(testCase.testDefaultTokenUsageIsNil)
        }
    }

    @Test("testSendableConformance")
    func TextTransformResultTests_testSendableConformance() async throws {
        try await runLegacyTest(TextTransformResultTests.self) { testCase in
            try await invoke(testCase.testSendableConformance)
        }
    }

}

@Suite("Legacy XCTest - TransformationHistoryServiceTests")
struct Legacy_TransformationHistoryServiceTests_Suite {
    @Test("testInitiallyEmpty")
    func TransformationHistoryServiceTests_testInitiallyEmpty() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testInitiallyEmpty)
        }
    }

    @Test("testAddSingleRecord")
    func TransformationHistoryServiceTests_testAddSingleRecord() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testAddSingleRecord)
        }
    }

    @Test("testAddMultipleRecords")
    func TransformationHistoryServiceTests_testAddMultipleRecords() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testAddMultipleRecords)
        }
    }

    @Test("testRingBufferMaxSizeFive")
    func TransformationHistoryServiceTests_testRingBufferMaxSizeFive() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testRingBufferMaxSizeFive)
        }
    }

    @Test("testOldestRecordDroppedOnOverflow")
    func TransformationHistoryServiceTests_testOldestRecordDroppedOnOverflow() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testOldestRecordDroppedOnOverflow)
        }
    }

    @Test("testAddDoesNotExceedMaxSize")
    func TransformationHistoryServiceTests_testAddDoesNotExceedMaxSize() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testAddDoesNotExceedMaxSize)
        }
    }

    @Test("testGetAllReturnsOldestFirst")
    func TransformationHistoryServiceTests_testGetAllReturnsOldestFirst() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testGetAllReturnsOldestFirst)
        }
    }

    @Test("testClearEmptiesBuffer")
    func TransformationHistoryServiceTests_testClearEmptiesBuffer() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testClearEmptiesBuffer)
        }
    }

    @Test("testClearOnEmptyBuffer")
    func TransformationHistoryServiceTests_testClearOnEmptyBuffer() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testClearOnEmptyBuffer)
        }
    }

    @Test("testConcurrentAccess")
    func TransformationHistoryServiceTests_testConcurrentAccess() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testConcurrentAccess)
        }
    }

    @Test("testConcurrentReadsDuringWrites")
    func TransformationHistoryServiceTests_testConcurrentReadsDuringWrites() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testConcurrentReadsDuringWrites)
        }
    }

    @Test("testAddingIdenticalRecords")
    func TransformationHistoryServiceTests_testAddingIdenticalRecords() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testAddingIdenticalRecords)
        }
    }

    @Test("testAddingRecordWithEmptyStrings")
    func TransformationHistoryServiceTests_testAddingRecordWithEmptyStrings() async throws {
        try await runLegacyTest(TransformationHistoryServiceTests.self) { testCase in
            try await invoke(testCase.testAddingRecordWithEmptyStrings)
        }
    }

}

@Suite("Legacy XCTest - TransformationRecordTests")
struct Legacy_TransformationRecordTests_Suite {
    @Test("testInitializationWithShortText")
    func TransformationRecordTests_testInitializationWithShortText() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testInitializationWithShortText)
        }
    }

    @Test("testTextTruncationAt100Chars")
    func TransformationRecordTests_testTextTruncationAt100Chars() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testTextTruncationAt100Chars)
        }
    }

    @Test("testResultTruncationAt100Chars")
    func TransformationRecordTests_testResultTruncationAt100Chars() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testResultTruncationAt100Chars)
        }
    }

    @Test("testTextExactlyAt100Chars")
    func TransformationRecordTests_testTextExactlyAt100Chars() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testTextExactlyAt100Chars)
        }
    }

    @Test("testTextAt101CharsGetsTruncated")
    func TransformationRecordTests_testTextAt101CharsGetsTruncated() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testTextAt101CharsGetsTruncated)
        }
    }

    @Test("testTimestampIsSetOnCreation")
    func TransformationRecordTests_testTimestampIsSetOnCreation() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testTimestampIsSetOnCreation)
        }
    }

    @Test("testCustomTimestampCanBeProvided")
    func TransformationRecordTests_testCustomTimestampCanBeProvided() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testCustomTimestampCanBeProvided)
        }
    }

    @Test("testIdIsAutoGenerated")
    func TransformationRecordTests_testIdIsAutoGenerated() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testIdIsAutoGenerated)
        }
    }

    @Test("testCustomIdCanBeProvided")
    func TransformationRecordTests_testCustomIdCanBeProvided() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testCustomIdCanBeProvided)
        }
    }

    @Test("testPromptTemplateNameIsStored")
    func TransformationRecordTests_testPromptTemplateNameIsStored() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testPromptTemplateNameIsStored)
        }
    }

    @Test("testEquatableConformance")
    func TransformationRecordTests_testEquatableConformance() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testEquatableConformance)
        }
    }

    @Test("testEquatableWithDifferentIds")
    func TransformationRecordTests_testEquatableWithDifferentIds() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testEquatableWithDifferentIds)
        }
    }

    @Test("testSendableConformance")
    func TransformationRecordTests_testSendableConformance() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testSendableConformance)
        }
    }

    @Test("testIdentifiableConformance")
    func TransformationRecordTests_testIdentifiableConformance() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testIdentifiableConformance)
        }
    }

    @Test("testMaxTextLengthConstant")
    func TransformationRecordTests_testMaxTextLengthConstant() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testMaxTextLengthConstant)
        }
    }

    @Test("testTruncationWithUnicodeCharacters")
    func TransformationRecordTests_testTruncationWithUnicodeCharacters() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testTruncationWithUnicodeCharacters)
        }
    }

    @Test("testTruncationWithEmoji")
    func TransformationRecordTests_testTruncationWithEmoji() async throws {
        try await runLegacyTest(TransformationRecordTests.self) { testCase in
            try await invoke(testCase.testTruncationWithEmoji)
        }
    }

}

@Suite("Legacy XCTest - UISmokeTests")
struct Legacy_UISmokeTests_Suite {
    @Test("testInlinePopupViewCanBeHosted")
    func UISmokeTests_testInlinePopupViewCanBeHosted() async throws {
        try await runLegacyTest(UISmokeTests.self) { testCase in
            try await invoke(testCase.testInlinePopupViewCanBeHosted)
        }
    }

    @Test("testSettingsViewCanBeHosted")
    func UISmokeTests_testSettingsViewCanBeHosted() async throws {
        try await runLegacyTest(UISmokeTests.self) { testCase in
            try await invoke(testCase.testSettingsViewCanBeHosted)
        }
    }

    @Test("testInlinePopupWindowShowAndDismissSmoke")
    func UISmokeTests_testInlinePopupWindowShowAndDismissSmoke() async throws {
        try await runLegacyTest(UISmokeTests.self) { testCase in
            try await invoke(testCase.testInlinePopupWindowShowAndDismissSmoke)
        }
    }

    @Test("testAppDelegateRepositionsPopupWhenWindowResizes")
    func UISmokeTests_testAppDelegateRepositionsPopupWhenWindowResizes() async throws {
        try await runLegacyTest(UISmokeTests.self) { testCase in
            try await invoke(testCase.testAppDelegateRepositionsPopupWhenWindowResizes)
        }
    }

}

@Suite("Legacy XCTest - UserPreferencesTests")
struct Legacy_UserPreferencesTests_Suite {
    @Test("testDefaultTemplateIdDefaultValue")
    func UserPreferencesTests_testDefaultTemplateIdDefaultValue() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testDefaultTemplateIdDefaultValue)
        }
    }

    @Test("testLanguageDefaultValue")
    func UserPreferencesTests_testLanguageDefaultValue() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testLanguageDefaultValue)
        }
    }

    @Test("testStreamingAnimationEnabledDefaultValue")
    func UserPreferencesTests_testStreamingAnimationEnabledDefaultValue() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testStreamingAnimationEnabledDefaultValue)
        }
    }

    @Test("testShowInsertConfirmationDefaultValue")
    func UserPreferencesTests_testShowInsertConfirmationDefaultValue() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testShowInsertConfirmationDefaultValue)
        }
    }

    @Test("testAutoCopyToClipboardDefaultValue")
    func UserPreferencesTests_testAutoCopyToClipboardDefaultValue() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testAutoCopyToClipboardDefaultValue)
        }
    }

    @Test("testPersistenceKeys")
    func UserPreferencesTests_testPersistenceKeys() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testPersistenceKeys)
        }
    }

    @Test("testNoSecretsInUserDefaults")
    func UserPreferencesTests_testNoSecretsInUserDefaults() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testNoSecretsInUserDefaults)
        }
    }

    @Test("testHasDefaultTemplateFalseWhenEmpty")
    func UserPreferencesTests_testHasDefaultTemplateFalseWhenEmpty() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testHasDefaultTemplateFalseWhenEmpty)
        }
    }

    @Test("testHasDefaultTemplateTrueWhenSet")
    func UserPreferencesTests_testHasDefaultTemplateTrueWhenSet() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testHasDefaultTemplateTrueWhenSet)
        }
    }

    @Test("testResetRestoresDefaults")
    func UserPreferencesTests_testResetRestoresDefaults() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testResetRestoresDefaults)
        }
    }

    @Test("testSendableConformance")
    func UserPreferencesTests_testSendableConformance() async throws {
        try await runLegacyTest(UserPreferencesTests.self) { testCase in
            try await invoke(testCase.testSendableConformance)
        }
    }

}

@Suite("Legacy XCTest - WorkflowSmokeTests")
struct Legacy_WorkflowSmokeTests_Suite {
    @Test("testDismissResetsPopupVisibilityAndStatus")
    func WorkflowSmokeTests_testDismissResetsPopupVisibilityAndStatus() async throws {
        try await runLegacyTest(WorkflowSmokeTests.self) { testCase in
            try await invoke(testCase.testDismissResetsPopupVisibilityAndStatus)
        }
    }

    @Test("testConnectionTestUsesInjectedTesterResult")
    func WorkflowSmokeTests_testConnectionTestUsesInjectedTesterResult() async throws {
        try await runLegacyTest(WorkflowSmokeTests.self) { testCase in
            try await invoke(testCase.testConnectionTestUsesInjectedTesterResult)
        }
    }

    @Test("testRequestTemplateAdaptsToPreferredLanguageSetting")
    func WorkflowSmokeTests_testRequestTemplateAdaptsToPreferredLanguageSetting() async throws {
        try await runLegacyTest(WorkflowSmokeTests.self) { testCase in
            try await invoke(testCase.testRequestTemplateAdaptsToPreferredLanguageSetting)
        }
    }

}
