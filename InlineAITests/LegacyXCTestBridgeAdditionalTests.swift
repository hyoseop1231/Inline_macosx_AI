import Testing
import XCTest

@MainActor
private func runAdditionalLegacyTest<T: LegacyXCTestCase>(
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

@Suite("Legacy XCTest - ClipboardInjectionServiceTests")
struct Legacy_ClipboardInjectionServiceTests_Suite {
    @Test("testInjectReturnsFalseWhenTargetApplicationCannotBeActivated")
    func ClipboardInjectionServiceTests_testInjectReturnsFalseWhenTargetApplicationCannotBeActivated() async throws {
        try await runAdditionalLegacyTest(ClipboardInjectionServiceTests.self) { testCase in
            try await invoke(testCase.testInjectReturnsFalseWhenTargetApplicationCannotBeActivated)
        }
    }

    @Test("testInjectActivatesCapturedContextBeforePasteAndRestoresPasteboard")
    func ClipboardInjectionServiceTests_testInjectActivatesCapturedContextBeforePasteAndRestoresPasteboard() async throws {
        try await runAdditionalLegacyTest(ClipboardInjectionServiceTests.self) { testCase in
            try await invoke(testCase.testInjectActivatesCapturedContextBeforePasteAndRestoresPasteboard)
        }
    }
}

@Suite("Legacy XCTest - InlinePopupViewModelWorkflowTests")
struct Legacy_InlinePopupViewModelWorkflowTests_Suite {
    @Test("testRetryDoesNothingAfterFailedRecaptureClearsPreviousSelection")
    func InlinePopupViewModelWorkflowTests_testRetryDoesNothingAfterFailedRecaptureClearsPreviousSelection() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testRetryDoesNothingAfterFailedRecaptureClearsPreviousSelection)
        }
    }

    @Test("testAcceptDoesNotRecordHistoryOrDismissWhenInjectionFails")
    func InlinePopupViewModelWorkflowTests_testAcceptDoesNotRecordHistoryOrDismissWhenInjectionFails() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testAcceptDoesNotRecordHistoryOrDismissWhenInjectionFails)
        }
    }

    @Test("testAcceptRecordsHistoryAfterFallbackInjectionSucceeds")
    func InlinePopupViewModelWorkflowTests_testAcceptRecordsHistoryAfterFallbackInjectionSucceeds() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testAcceptRecordsHistoryAfterFallbackInjectionSucceeds)
        }
    }

    @Test("testAcceptUsesStructuredInsertIntentForHWPWithoutFallbackInjection")
    func InlinePopupViewModelWorkflowTests_testAcceptUsesStructuredInsertIntentForHWPWithoutFallbackInjection() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testAcceptUsesStructuredInsertIntentForHWPWithoutFallbackInjection)
        }
    }

    @Test("testDeleteSelectionUsesStructuredDeleteIntentAndDoesNotRecordHistory")
    func InlinePopupViewModelWorkflowTests_testDeleteSelectionUsesStructuredDeleteIntentAndDoesNotRecordHistory() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testDeleteSelectionUsesStructuredDeleteIntentAndDoesNotRecordHistory)
        }
    }

    @Test("testUndoLastAppliedEditReturnsCompletedResultAfterStructuredAccept")
    func InlinePopupViewModelWorkflowTests_testUndoLastAppliedEditReturnsCompletedResultAfterStructuredAccept() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testUndoLastAppliedEditReturnsCompletedResultAfterStructuredAccept)
        }
    }

    @Test("testUndoLastAppliedDeleteReturnsReadySelection")
    func InlinePopupViewModelWorkflowTests_testUndoLastAppliedDeleteReturnsReadySelection() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testUndoLastAppliedDeleteReturnsReadySelection)
        }
    }

    @Test("testUndoLastAppliedEditShowsErrorWhenUndoFails")
    func InlinePopupViewModelWorkflowTests_testUndoLastAppliedEditShowsErrorWhenUndoFails() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testUndoLastAppliedEditShowsErrorWhenUndoFails)
        }
    }

    @Test("testRestoreStructuredAuditReusesEditIntentInPopup")
    func InlinePopupViewModelWorkflowTests_testRestoreStructuredAuditReusesEditIntentInPopup() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testRestoreStructuredAuditReusesEditIntentInPopup)
        }
    }

    @Test("testRestoreStructuredAuditRehydratesTaskModeAndReferenceContext")
    func InlinePopupViewModelWorkflowTests_testRestoreStructuredAuditRehydratesTaskModeAndReferenceContext() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testRestoreStructuredAuditRehydratesTaskModeAndReferenceContext)
        }
    }

    @Test("testReplayStructuredAuditRunsTransformationWithRestoredContext")
    func InlinePopupViewModelWorkflowTests_testReplayStructuredAuditRunsTransformationWithRestoredContext() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testReplayStructuredAuditRunsTransformationWithRestoredContext)
        }
    }

    @Test("testReplayStructuredAuditWithCurrentSelectionSkipsStoredReferenceContext")
    func InlinePopupViewModelWorkflowTests_testReplayStructuredAuditWithCurrentSelectionSkipsStoredReferenceContext() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testReplayStructuredAuditWithCurrentSelectionSkipsStoredReferenceContext)
        }
    }

    @Test("testReplayStructuredDeleteAuditRunsDeleteImmediately")
    func InlinePopupViewModelWorkflowTests_testReplayStructuredDeleteAuditRunsDeleteImmediately() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testReplayStructuredDeleteAuditRunsDeleteImmediately)
        }
    }

    @Test("testExportCurrentCompletedResultUsesExportService")
    func InlinePopupViewModelWorkflowTests_testExportCurrentCompletedResultUsesExportService() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testExportCurrentCompletedResultUsesExportService)
        }
    }

    @Test("testExportCurrentAppliedResultUsesAppliedText")
    func InlinePopupViewModelWorkflowTests_testExportCurrentAppliedResultUsesAppliedText() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelWorkflowTests.self) { testCase in
            try await invoke(testCase.testExportCurrentAppliedResultUsesAppliedText)
        }
    }
}

@Suite("Legacy XCTest - InlinePopupViewModelTranslationTests Additional")
struct Legacy_InlinePopupViewModelTranslationTests_Additional_Suite {
    @Test("testInsertModeRequestTemplateBuildsInsertionPromptWithSectionPath")
    func InlinePopupViewModelTranslationTests_testInsertModeRequestTemplateBuildsInsertionPromptWithSectionPath() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelTranslationTests.self) { testCase in
            try await invoke(testCase.testInsertModeRequestTemplateBuildsInsertionPromptWithSectionPath)
        }
    }

    @Test("testRequestInputTextIncludesStructuredContextForInsertIntent")
    func InlinePopupViewModelTranslationTests_testRequestInputTextIncludesStructuredContextForInsertIntent() async throws {
        try await runAdditionalLegacyTest(InlinePopupViewModelTranslationTests.self) { testCase in
            try await invoke(testCase.testRequestInputTextIncludesStructuredContextForInsertIntent)
        }
    }
}

@Suite("Legacy XCTest - TextSelectionTests Additional")
struct Legacy_TextSelectionTests_Additional_Suite {
    @Test("testStoresRuntimeContextWhenProvided")
    func TextSelectionTests_testStoresRuntimeContextWhenProvided() async throws {
        try await runAdditionalLegacyTest(TextSelectionTests.self) { testCase in
            try await invoke(testCase.testStoresRuntimeContextWhenProvided)
        }
    }
}

@Suite("Legacy XCTest - HWPDocumentSnapshotTests")
struct Legacy_HWPDocumentSnapshotTests_Suite {
    @Test("testPlainTextSkipsEmptyBlocksAndPreservesOrder")
    func HWPDocumentSnapshotTests_testPlainTextSkipsEmptyBlocksAndPreservesOrder() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSnapshotTests.self) { testCase in
            try await invoke(testCase.testPlainTextSkipsEmptyBlocksAndPreservesOrder)
        }
    }

    @Test("testContextWindowReturnsRequestedRadius")
    func HWPDocumentSnapshotTests_testContextWindowReturnsRequestedRadius() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSnapshotTests.self) { testCase in
            try await invoke(testCase.testContextWindowReturnsRequestedRadius)
        }
    }

    @Test("testFirstBlockContainingMatchesCaseInsensitiveText")
    func HWPDocumentSnapshotTests_testFirstBlockContainingMatchesCaseInsensitiveText() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSnapshotTests.self) { testCase in
            try await invoke(testCase.testFirstBlockContainingMatchesCaseInsensitiveText)
        }
    }
}

@Suite("Legacy XCTest - HWPDocumentSnapshotParserTests")
struct Legacy_HWPDocumentSnapshotParserTests_Suite {
    @Test("testParseFlatBlocksCarriesHeadingPathAcrossSiblingParagraphs")
    func HWPDocumentSnapshotParserTests_testParseFlatBlocksCarriesHeadingPathAcrossSiblingParagraphs() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSnapshotParserTests.self) { testCase in
            try await invoke(testCase.testParseFlatBlocksCarriesHeadingPathAcrossSiblingParagraphs)
        }
    }

    @Test("testParseNestedSectionsIncludesTableSummaryAndNestedHeadingPath")
    func HWPDocumentSnapshotParserTests_testParseNestedSectionsIncludesTableSummaryAndNestedHeadingPath() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSnapshotParserTests.self) { testCase in
            try await invoke(testCase.testParseNestedSectionsIncludesTableSummaryAndNestedHeadingPath)
        }
    }

    @Test("testParsePlainTextFallbackRespectsMaxBlocks")
    func HWPDocumentSnapshotParserTests_testParsePlainTextFallbackRespectsMaxBlocks() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSnapshotParserTests.self) { testCase in
            try await invoke(testCase.testParsePlainTextFallbackRespectsMaxBlocks)
        }
    }

    @Test("testParseCanExcludeTableBlocks")
    func HWPDocumentSnapshotParserTests_testParseCanExcludeTableBlocks() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSnapshotParserTests.self) { testCase in
            try await invoke(testCase.testParseCanExcludeTableBlocks)
        }
    }

    @Test("testParseParagraphMetadataIncludesRunCount")
    func HWPDocumentSnapshotParserTests_testParseParagraphMetadataIncludesRunCount() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSnapshotParserTests.self) { testCase in
            try await invoke(testCase.testParseParagraphMetadataIncludesRunCount)
        }
    }

    @Test("testParseParagraphListPayloadMapsSectionAndIndexAnchors")
    func HWPDocumentSnapshotParserTests_testParseParagraphListPayloadMapsSectionAndIndexAnchors() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSnapshotParserTests.self) { testCase in
            try await invoke(testCase.testParseParagraphListPayloadMapsSectionAndIndexAnchors)
        }
    }
}

@Suite("Legacy XCTest - HWPXMCPBridgeLiveSmokeTests")
struct Legacy_HWPXMCPBridgeLiveSmokeTests_Suite {
    @Test("testApplyEditCanInsertAndDeleteParagraphAgainstLocalMCPServer")
    func HWPXMCPBridgeLiveSmokeTests_testApplyEditCanInsertAndDeleteParagraphAgainstLocalMCPServer() async throws {
        try await runAdditionalLegacyTest(HWPXMCPBridgeLiveSmokeTests.self) { testCase in
            try await invoke(testCase.testApplyEditCanInsertAndDeleteParagraphAgainstLocalMCPServer)
        }
    }
}

@Suite("Legacy XCTest - HWPDocumentIndexTests")
struct Legacy_HWPDocumentIndexTests_Suite {
    @Test("testLocationTracksNeighborsAndAncestorHeadings")
    func HWPDocumentIndexTests_testLocationTracksNeighborsAndAncestorHeadings() async throws {
        try await runAdditionalLegacyTest(HWPDocumentIndexTests.self) { testCase in
            try await invoke(testCase.testLocationTracksNeighborsAndAncestorHeadings)
        }
    }

    @Test("testBlocksMatchingAnchorSupportsPartialQueries")
    func HWPDocumentIndexTests_testBlocksMatchingAnchorSupportsPartialQueries() async throws {
        try await runAdditionalLegacyTest(HWPDocumentIndexTests.self) { testCase in
            try await invoke(testCase.testBlocksMatchingAnchorSupportsPartialQueries)
        }
    }

    @Test("testBlocksInSectionPathCanIncludeNestedOrDirectContents")
    func HWPDocumentIndexTests_testBlocksInSectionPathCanIncludeNestedOrDirectContents() async throws {
        try await runAdditionalLegacyTest(HWPDocumentIndexTests.self) { testCase in
            try await invoke(testCase.testBlocksInSectionPathCanIncludeNestedOrDirectContents)
        }
    }

    @Test("testContextForAnchorReturnsSurroundingBlocksAndSectionPath")
    func HWPDocumentIndexTests_testContextForAnchorReturnsSurroundingBlocksAndSectionPath() async throws {
        try await runAdditionalLegacyTest(HWPDocumentIndexTests.self) { testCase in
            try await invoke(testCase.testContextForAnchorReturnsSurroundingBlocksAndSectionPath)
        }
    }
}

@Suite("Legacy XCTest - HWPDocumentPatchDiffTests")
struct Legacy_HWPDocumentPatchDiffTests_Suite {
    @Test("testReplaceDiffExtractsChangedMiddleSegment")
    func HWPDocumentPatchDiffTests_testReplaceDiffExtractsChangedMiddleSegment() async throws {
        try await runAdditionalLegacyTest(HWPDocumentPatchDiffTests.self) { testCase in
            try await invoke(testCase.testReplaceDiffExtractsChangedMiddleSegment)
        }
    }

    @Test("testInsertionDiffKeepsRemovedSegmentEmpty")
    func HWPDocumentPatchDiffTests_testInsertionDiffKeepsRemovedSegmentEmpty() async throws {
        try await runAdditionalLegacyTest(HWPDocumentPatchDiffTests.self) { testCase in
            try await invoke(testCase.testInsertionDiffKeepsRemovedSegmentEmpty)
        }
    }

    @Test("testDeletionDiffKeepsInsertedSegmentEmpty")
    func HWPDocumentPatchDiffTests_testDeletionDiffKeepsInsertedSegmentEmpty() async throws {
        try await runAdditionalLegacyTest(HWPDocumentPatchDiffTests.self) { testCase in
            try await invoke(testCase.testDeletionDiffKeepsInsertedSegmentEmpty)
        }
    }

    @Test("testIdenticalTextHasNoChanges")
    func HWPDocumentPatchDiffTests_testIdenticalTextHasNoChanges() async throws {
        try await runAdditionalLegacyTest(HWPDocumentPatchDiffTests.self) { testCase in
            try await invoke(testCase.testIdenticalTextHasNoChanges)
        }
    }
}

@Suite("Legacy XCTest - StructuredEditAuditServiceTests")
struct Legacy_StructuredEditAuditServiceTests_Suite {
    @Test("testGetRecentReturnsNewestFirst")
    func StructuredEditAuditServiceTests_testGetRecentReturnsNewestFirst() async throws {
        try await runAdditionalLegacyTest(StructuredEditAuditServiceTests.self) { testCase in
            try await invoke(testCase.testGetRecentReturnsNewestFirst)
        }
    }

    @Test("testClearRemovesStoredRecords")
    func StructuredEditAuditServiceTests_testClearRemovesStoredRecords() async throws {
        try await runAdditionalLegacyTest(StructuredEditAuditServiceTests.self) { testCase in
            try await invoke(testCase.testClearRemovesStoredRecords)
        }
    }

    @Test("testRecordPreservesReplayContextMetadata")
    func StructuredEditAuditServiceTests_testRecordPreservesReplayContextMetadata() async throws {
        try await runAdditionalLegacyTest(StructuredEditAuditServiceTests.self) { testCase in
            try await invoke(testCase.testRecordPreservesReplayContextMetadata)
        }
    }
}

@Suite("Legacy XCTest - HWPDocumentSelectionResolverTests")
struct Legacy_HWPDocumentSelectionResolverTests_Suite {
    @Test("testResolveRangeReturnsContiguousBlocks")
    func HWPDocumentSelectionResolverTests_testResolveRangeReturnsContiguousBlocks() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSelectionResolverTests.self) { testCase in
            try await invoke(testCase.testResolveRangeReturnsContiguousBlocks)
        }
    }

    @Test("testResolveTextSearchFallsBackFromPreferredSectionPathToGlobalSearch")
    func HWPDocumentSelectionResolverTests_testResolveTextSearchFallsBackFromPreferredSectionPathToGlobalSearch() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSelectionResolverTests.self) { testCase in
            try await invoke(testCase.testResolveTextSearchFallsBackFromPreferredSectionPathToGlobalSearch)
        }
    }

    @Test("testResolveTextSearchCanMatchAcrossTwoAdjacentBlocks")
    func HWPDocumentSelectionResolverTests_testResolveTextSearchCanMatchAcrossTwoAdjacentBlocks() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSelectionResolverTests.self) { testCase in
            try await invoke(testCase.testResolveTextSearchCanMatchAcrossTwoAdjacentBlocks)
        }
    }

    @Test("testPlanReplaceSelectionUsesResolvedBlockRange")
    func HWPDocumentSelectionResolverTests_testPlanReplaceSelectionUsesResolvedBlockRange() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSelectionResolverTests.self) { testCase in
            try await invoke(testCase.testPlanReplaceSelectionUsesResolvedBlockRange)
        }
    }

    @Test("testPlanAppendToSectionAnchorsAfterLastBlockInSection")
    func HWPDocumentSelectionResolverTests_testPlanAppendToSectionAnchorsAfterLastBlockInSection() async throws {
        try await runAdditionalLegacyTest(HWPDocumentSelectionResolverTests.self) { testCase in
            try await invoke(testCase.testPlanAppendToSectionAnchorsAfterLastBlockInSection)
        }
    }
}

@Suite("Legacy XCTest - HWPDocumentRuntimeAnchorResolverTests")
struct Legacy_HWPDocumentRuntimeAnchorResolverTests_Suite {
    @Test("testResolveUsesRuntimeContextToDisambiguateDuplicateParagraphs")
    func HWPDocumentRuntimeAnchorResolverTests_testResolveUsesRuntimeContextToDisambiguateDuplicateParagraphs() async throws {
        try await runAdditionalLegacyTest(HWPDocumentRuntimeAnchorResolverTests.self) { testCase in
            try await invoke(testCase.testResolveUsesRuntimeContextToDisambiguateDuplicateParagraphs)
        }
    }

    @Test("testResolveBuildsAnchorRangeForMultiBlockSelection")
    func HWPDocumentRuntimeAnchorResolverTests_testResolveBuildsAnchorRangeForMultiBlockSelection() async throws {
        try await runAdditionalLegacyTest(HWPDocumentRuntimeAnchorResolverTests.self) { testCase in
            try await invoke(testCase.testResolveBuildsAnchorRangeForMultiBlockSelection)
        }
    }
}

@Suite("Legacy XCTest - HWPDocumentEditPreviewBuilderTests")
struct Legacy_HWPDocumentEditPreviewBuilderTests_Suite {
    @Test("testPreviewIncludesSectionAnchorAndNeighbors")
    func HWPDocumentEditPreviewBuilderTests_testPreviewIncludesSectionAnchorAndNeighbors() async throws {
        try await runAdditionalLegacyTest(HWPDocumentEditPreviewBuilderTests.self) { testCase in
            try await invoke(testCase.testPreviewIncludesSectionAnchorAndNeighbors)
        }
    }

    @Test("testAppendPreviewAnchorsLastBlockInSection")
    func HWPDocumentEditPreviewBuilderTests_testAppendPreviewAnchorsLastBlockInSection() async throws {
        try await runAdditionalLegacyTest(HWPDocumentEditPreviewBuilderTests.self) { testCase in
            try await invoke(testCase.testAppendPreviewAnchorsLastBlockInSection)
        }
    }
}

@Suite("Legacy XCTest - HWPDocumentReplacementPlannerTests")
struct Legacy_HWPDocumentReplacementPlannerTests_Suite {
    @Test("testPlanReplaceSelectionUsesDirectParagraphUpdateForSingleMatchedBlock")
    func HWPDocumentReplacementPlannerTests_testPlanReplaceSelectionUsesDirectParagraphUpdateForSingleMatchedBlock() async throws {
        try await runAdditionalLegacyTest(HWPDocumentReplacementPlannerTests.self) { testCase in
            try await invoke(testCase.testPlanReplaceSelectionUsesDirectParagraphUpdateForSingleMatchedBlock)
        }
    }

    @Test("testPlanReplaceSelectionUsesReplaceTextForMultiBlockSelection")
    func HWPDocumentReplacementPlannerTests_testPlanReplaceSelectionUsesReplaceTextForMultiBlockSelection() async throws {
        try await runAdditionalLegacyTest(HWPDocumentReplacementPlannerTests.self) { testCase in
            try await invoke(testCase.testPlanReplaceSelectionUsesReplaceTextForMultiBlockSelection)
        }
    }

    @Test("testPlanReplaceSelectionFallsBackToNormalizedOriginalTextWhenNoMatchExists")
    func HWPDocumentReplacementPlannerTests_testPlanReplaceSelectionFallsBackToNormalizedOriginalTextWhenNoMatchExists() async throws {
        try await runAdditionalLegacyTest(HWPDocumentReplacementPlannerTests.self) { testCase in
            try await invoke(testCase.testPlanReplaceSelectionFallsBackToNormalizedOriginalTextWhenNoMatchExists)
        }
    }

    @Test("testPlanReplaceSelectionCanPreferScopedSectionPath")
    func HWPDocumentReplacementPlannerTests_testPlanReplaceSelectionCanPreferScopedSectionPath() async throws {
        try await runAdditionalLegacyTest(HWPDocumentReplacementPlannerTests.self) { testCase in
            try await invoke(testCase.testPlanReplaceSelectionCanPreferScopedSectionPath)
        }
    }

    @Test("testPlanReplaceSelectionPreservesStylesForMultiRunParagraphs")
    func HWPDocumentReplacementPlannerTests_testPlanReplaceSelectionPreservesStylesForMultiRunParagraphs() async throws {
        try await runAdditionalLegacyTest(HWPDocumentReplacementPlannerTests.self) { testCase in
            try await invoke(testCase.testPlanReplaceSelectionPreservesStylesForMultiRunParagraphs)
        }
    }
}

@Suite("Legacy XCTest - HWPDocumentMutationPlannerTests")
struct Legacy_HWPDocumentMutationPlannerTests_Suite {
    @Test("testPlanInsertBeforeSplitsParagraphsAndKeepsOrder")
    func HWPDocumentMutationPlannerTests_testPlanInsertBeforeSplitsParagraphsAndKeepsOrder() async throws {
        try await runAdditionalLegacyTest(HWPDocumentMutationPlannerTests.self) { testCase in
            try await invoke(testCase.testPlanInsertBeforeSplitsParagraphsAndKeepsOrder)
        }
    }

    @Test("testPlanInsertAfterUsesAnchorParagraphIndex")
    func HWPDocumentMutationPlannerTests_testPlanInsertAfterUsesAnchorParagraphIndex() async throws {
        try await runAdditionalLegacyTest(HWPDocumentMutationPlannerTests.self) { testCase in
            try await invoke(testCase.testPlanInsertAfterUsesAnchorParagraphIndex)
        }
    }

    @Test("testPlanDeleteSelectionDeletesParagraphsInReverseOrder")
    func HWPDocumentMutationPlannerTests_testPlanDeleteSelectionDeletesParagraphsInReverseOrder() async throws {
        try await runAdditionalLegacyTest(HWPDocumentMutationPlannerTests.self) { testCase in
            try await invoke(testCase.testPlanDeleteSelectionDeletesParagraphsInReverseOrder)
        }
    }

    @Test("testPlanAppendToSectionUsesLastBlockInSection")
    func HWPDocumentMutationPlannerTests_testPlanAppendToSectionUsesLastBlockInSection() async throws {
        try await runAdditionalLegacyTest(HWPDocumentMutationPlannerTests.self) { testCase in
            try await invoke(testCase.testPlanAppendToSectionUsesLastBlockInSection)
        }
    }
}
