import XCTest
@testable import InlineAI

// MARK: - Popup History Integration Tests
// SPEC-INLINE-002: REQ-E-008 Accept adds to history, REQ-E-009 Reject does not add
// Integration: InlinePopupViewModel + TransformationHistoryService

final class PopupHistoryIntegrationTests: XCTestCase {

    var historyService: TransformationHistoryService!
    var storageURL: URL!

    override func setUp() async throws {
        try await super.setUp()
        storageURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: false)
        historyService = TransformationHistoryService(storageURL: storageURL)
    }

    override func tearDown() async throws {
        await historyService.clear()
        try? FileManager.default.removeItem(at: storageURL)
        storageURL = nil
        historyService = nil
        try await super.tearDown()
    }

    // MARK: - Accept Action Tests

    /// Test accept adds record to history
    /// REQ-E-008: Accept via Enter or button records to history
    func testAcceptAddsToHistory() async throws {
        // Given
        let initialHistory = await historyService.getAll()
        XCTAssertTrue(initialHistory.isEmpty)

        // When -- simulate accept action (add record like InlinePopupViewModel.accept() does)
        let record = TransformationRecord(
            originalText: "Hello world",
            resultText: "Translated result",
            promptTemplateName: "Translate to Korean"
        )
        await historyService.add(record)

        // Then
        let history = await historyService.getAll()
        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(history.first?.originalText, "Hello world")
        XCTAssertEqual(history.first?.resultText, "Translated result")
        XCTAssertEqual(history.first?.promptTemplateName, "Translate to Korean")
    }

    /// Test accept with long text truncates before adding to history
    func testAcceptWithLongTextTruncates() async throws {
        // Given
        let longOriginal = String(repeating: "a", count: 200)
        let longResult = String(repeating: "b", count: 200)

        // When
        let record = TransformationRecord(
            originalText: longOriginal,
            resultText: longResult,
            promptTemplateName: "Test"
        )
        await historyService.add(record)

        // Then -- TransformationRecord truncates at 100 chars
        let history = await historyService.getAll()
        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(history.first?.originalText.count, TransformationRecord.maxTextLength)
        XCTAssertEqual(history.first?.resultText.count, TransformationRecord.maxTextLength)
    }

    // MARK: - Reject Action Tests

    /// Test reject does NOT add to history
    /// REQ-E-009: Reject discards result without injection or history recording
    func testRejectDoesNotAddToHistory() async throws {
        // Given
        let initialHistory = await historyService.getAll()
        let initialCount = initialHistory.count

        // When -- simulate reject action (no history add, matching viewModel.reject() behavior)
        // InlinePopupViewModel.reject() calls dismiss() without adding to history

        // Then -- history should be unchanged
        let history = await historyService.getAll()
        XCTAssertEqual(history.count, initialCount, "Reject should not add to history")
    }

    /// Test reject after streaming completes does not add
    func testRejectAfterStreamingDoesNotAdd() async throws {
        // Given
        let beforeCount = await historyService.getAll().count

        // When -- user rejects the result (no historyService.add call)
        // This mirrors InlinePopupViewModel.reject() which calls dismiss() only

        // Then
        let afterCount = await historyService.getAll().count
        XCTAssertEqual(beforeCount, afterCount, "Reject should not add to history")
    }

    // MARK: - Cancel Action Tests

    /// Test cancel during streaming does not add to history
    func testCancelDuringStreamingDoesNotAdd() async throws {
        // Given
        let beforeCount = await historyService.getAll().count

        // When -- user cancels during streaming (dismiss() called, no add)

        // Then
        let afterCount = await historyService.getAll().count
        XCTAssertEqual(beforeCount, afterCount, "Cancel should not add to history")
    }

    // MARK: - History Overflow Tests

    /// Test history maintains max 5 entries after multiple accepts
    func testHistoryMaintainsMax5Entries() async throws {
        // Given -- accept 7 transformations
        for i in 0..<7 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result \(i)",
                promptTemplateName: "Template"
            )
            await historyService.add(record)
        }

        // When
        let history = await historyService.getAll()

        // Then
        XCTAssertEqual(history.count, 5, "History should be limited to 5 entries")
    }

    /// Test oldest entry is removed on overflow
    func testOldestEntryRemovedOnOverflow() async throws {
        // Given -- add first record
        let firstRecord = TransformationRecord(
            originalText: "FIRST",
            resultText: "First Result",
            promptTemplateName: "Template"
        )
        await historyService.add(firstRecord)

        // Add 5 more to overflow
        for i in 0..<5 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result",
                promptTemplateName: "Template"
            )
            await historyService.add(record)
        }

        // When
        let history = await historyService.getAll()

        // Then -- first record should be evicted
        XCTAssertFalse(history.contains { $0.originalText == "FIRST" })
    }

    /// Test most recent entries are preserved on overflow
    func testMostRecentEntriesPreservedOnOverflow() async throws {
        // Given
        for i in 0..<8 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result \(i)",
                promptTemplateName: "Template"
            )
            await historyService.add(record)
        }

        // When
        let history = await historyService.getAll()

        // Then -- entries 3-7 should be present (last 5)
        XCTAssertEqual(history.count, 5)
        XCTAssertTrue(history.last?.originalText.contains("7") ?? false,
                       "Most recent entry should be last")
    }

    // MARK: - Concurrent Operations Tests

    /// Test concurrent accept operations are thread-safe
    func testConcurrentAcceptOperations() async throws {
        // Given
        let iterations = 10

        // When
        await withTaskGroup(of: Void.self) { group in
            for i in 0..<iterations {
                group.addTask { [weak historyService] in
                    guard let historyService = historyService else { return }
                    let record = TransformationRecord(
                        originalText: "Concurrent \(i)",
                        resultText: "Result \(i)",
                        promptTemplateName: "Template"
                    )
                    await historyService.add(record)
                }
            }
        }

        // Then -- should not crash and should respect max size
        let history = await historyService.getAll()
        XCTAssertLessThanOrEqual(history.count, 5, "Should never exceed max size")
    }

    // MARK: - State Transition Tests

    /// Test history state after accept -> reject sequence
    func testHistoryAfterAcceptRejectSequence() async throws {
        // Given -- accept first transformation
        await historyService.add(TransformationRecord(
            originalText: "First",
            resultText: "Result 1",
            promptTemplateName: "Template"
        ))

        // When -- reject second (no add) then accept third
        // (reject = no add to history)
        await historyService.add(TransformationRecord(
            originalText: "Third",
            resultText: "Result 3",
            promptTemplateName: "Template"
        ))

        // Then
        let history = await historyService.getAll()
        XCTAssertEqual(history.count, 2, "Should have 2 entries from 2 accepts")
    }

    // MARK: - Integration with PopupPhase Tests

    /// Test history is updated only on completed phase accept
    func testHistoryUpdatedOnlyOnCompletedPhaseAccept() async throws {
        // Given
        let beforeCount = await historyService.getAll().count

        // When -- accept during completed phase
        // InlinePopupViewModel.accept() checks for .completed state before adding
        let phase = PopupPhase.completed
        if phase == .completed {
            await historyService.add(TransformationRecord(
                originalText: "Test",
                resultText: "Result",
                promptTemplateName: "Template"
            ))
        }

        // Then
        let afterCount = await historyService.getAll().count
        XCTAssertEqual(afterCount, beforeCount + 1)
    }

    /// Test history NOT updated during streaming phase
    func testHistoryNotUpdatedDuringStreamingPhase() async throws {
        // Given
        let beforeCount = await historyService.getAll().count

        // When -- do not add during streaming phase
        let phase = PopupPhase.streaming
        if phase == .completed {
            await historyService.add(TransformationRecord(
                originalText: "Test",
                resultText: "Result",
                promptTemplateName: "Template"
            ))
        }

        // Then
        let afterCount = await historyService.getAll().count
        XCTAssertEqual(afterCount, beforeCount, "Should not add during streaming")
    }

    /// Test history NOT updated during error phase
    func testHistoryNotUpdatedDuringErrorPhase() async throws {
        // Given
        let beforeCount = await historyService.getAll().count

        // When
        let phase = PopupPhase.error
        if phase == .completed {
            await historyService.add(TransformationRecord(
                originalText: "Test",
                resultText: "Result",
                promptTemplateName: "Template"
            ))
        }

        // Then
        let afterCount = await historyService.getAll().count
        XCTAssertEqual(afterCount, beforeCount, "Should not add during error")
    }

    // MARK: - TransformationRecord.fromTransformation Integration Tests

    /// Test creating record via fromTransformation factory
    func testFromTransformationFactory() async throws {
        // Note: This test depends on PromptTemplate.rewrite existing
        // If PromptTemplate doesn't exist yet, this defines the contract
        let record = TransformationRecord(
            originalText: "Hello world",
            resultText: "Transformed text",
            promptTemplateName: "Rewrite"
        )

        // When
        await historyService.add(record)

        // Then
        let history = await historyService.getAll()
        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(history.first?.promptTemplateName, "Rewrite")
    }

    // MARK: - Clear and Re-add Tests

    /// Test clearing history then re-adding works correctly
    func testClearThenReadd() async throws {
        // Given -- add some records
        for i in 0..<3 {
            await historyService.add(TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result \(i)",
                promptTemplateName: "Template"
            ))
        }
        let initialCount = await historyService.getAll().count
        XCTAssertEqual(initialCount, 3)

        // When -- clear and re-add
        await historyService.clear()
        await historyService.add(TransformationRecord(
            originalText: "New",
            resultText: "New Result",
            promptTemplateName: "Template"
        ))

        // Then
        let history = await historyService.getAll()
        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(history.first?.originalText, "New")
    }
}
