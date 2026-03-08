import XCTest
@testable import InlineAI

// MARK: - TransformationHistoryService Tests
// SPEC-INLINE-002: REQ-U-001 Transformation History Buffer

final class TransformationHistoryServiceTests: XCTestCase {

    var sut: TransformationHistoryService!
    var storageURL: URL!

    override func setUp() async throws {
        try await super.setUp()
        storageURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: false)
        sut = TransformationHistoryService(storageURL: storageURL)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: storageURL)
        storageURL = nil
        sut = nil
        try await super.tearDown()
    }

    // MARK: - Initial State Tests

    /// Test buffer is initially empty
    func testInitiallyEmpty() async {
        // When
        let records = await sut.getAll()

        // Then
        XCTAssertTrue(records.isEmpty, "Buffer should be initially empty")
    }

    // MARK: - Add Tests

    /// Test adding a single record
    func testAddSingleRecord() async {
        // Given
        let record = TransformationRecord(
            originalText: "Hello",
            resultText: "안녕하세요",
            promptTemplateName: "Translate"
        )

        // When
        await sut.add(record)
        let records = await sut.getAll()

        // Then
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.originalText, "Hello")
    }

    /// Test adding multiple records
    func testAddMultipleRecords() async {
        // Given
        let records = (0..<3).map { i in
            TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result \(i)",
                promptTemplateName: "Template \(i)"
            )
        }

        // When
        for record in records {
            await sut.add(record)
        }
        let result = await sut.getAll()

        // Then
        XCTAssertEqual(result.count, 3)
    }

    // MARK: - Ring Buffer Tests

    /// Test ring buffer max size is 5
    func testRingBufferMaxSizeFive() async {
        // Given
        let records = (0..<6).map { i in
            TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result \(i)",
                promptTemplateName: "Template"
            )
        }

        // When
        for record in records {
            await sut.add(record)
        }
        let result = await sut.getAll()

        // Then
        XCTAssertEqual(result.count, 5, "Buffer should keep only 5 records")
    }

    /// Test oldest record is dropped on overflow
    func testOldestRecordDroppedOnOverflow() async {
        // Given
        let firstRecord = TransformationRecord(
            originalText: "FIRST",
            resultText: "Result",
            promptTemplateName: "Template"
        )
        await sut.add(firstRecord)

        // Add 5 more records to overflow
        for i in 0..<5 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result",
                promptTemplateName: "Template"
            )
            await sut.add(record)
        }

        // When
        let records = await sut.getAll()

        // Then
        XCTAssertFalse(
            records.contains { $0.originalText == "FIRST" },
            "First record should have been dropped"
        )
    }

    /// Test buffer never exceeds max size
    func testAddDoesNotExceedMaxSize() async {
        // Given - add 20 records
        for i in 0..<20 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result",
                promptTemplateName: "Template"
            )
            await sut.add(record)
        }

        // When
        let records = await sut.getAll()

        // Then
        XCTAssertLessThanOrEqual(records.count, 5, "Buffer should never exceed max size")
    }

    // MARK: - Ordering Tests

    /// Test getAll returns records in insertion order (oldest first)
    /// Note: UI layer (MenuBarController+History) reverses for display as newest first
    func testGetAllReturnsOldestFirst() async {
        // Given
        for i in 0..<3 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result",
                promptTemplateName: "Template"
            )
            await sut.add(record)
            // Small delay to ensure different timestamps
            try? await Task.sleep(nanoseconds: 10_000_000)
        }

        // When
        let records = await sut.getAll()

        // Then
        XCTAssertEqual(records.count, 3)
        // Oldest should be first (insertion order)
        XCTAssertTrue(records[0].originalText.contains("0"))
        XCTAssertTrue(records[1].originalText.contains("1"))
        XCTAssertTrue(records[2].originalText.contains("2"))
    }

    // MARK: - Clear Tests

    /// Test clear empties buffer
    func testClearEmptiesBuffer() async {
        // Given
        for i in 0..<3 {
            let record = TransformationRecord(
                originalText: "Text \(i)",
                resultText: "Result",
                promptTemplateName: "Template"
            )
            await sut.add(record)
        }

        // When
        await sut.clear()
        let records = await sut.getAll()

        // Then
        XCTAssertTrue(records.isEmpty, "Buffer should be empty after clear")
    }

    /// Test clear on empty buffer doesn't crash
    func testClearOnEmptyBuffer() async {
        // When
        await sut.clear()
        let records = await sut.getAll()

        // Then
        XCTAssertTrue(records.isEmpty)
    }

    func testRecordsPersistAcrossServiceReinitialization() async {
        await sut.add(
            TransformationRecord(
                originalText: "Persistent text",
                resultText: "Persistent result",
                promptTemplateName: "Template",
                taskMode: .rewrite
            )
        )

        let reloaded = TransformationHistoryService(storageURL: storageURL)
        let records = await reloaded.getAll()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.originalText, "Persistent text")
        XCTAssertEqual(records.first?.taskMode, .rewrite)
    }

    // MARK: - Thread Safety Tests

    /// Test concurrent access is safe
    func testConcurrentAccess() async {
        // Given
        let iterations = 100

        // When - concurrent adds
        await withTaskGroup(of: Void.self) { group in
            for i in 0..<iterations {
                group.addTask { [weak sut] in
                    guard let sut = sut else { return }
                    let record = TransformationRecord(
                        originalText: "Concurrent \(i)",
                        resultText: "Result",
                        promptTemplateName: "Template"
                    )
                    await sut.add(record)
                }
            }
        }

        // Then - should not crash and should have max 5 records
        let records = await sut.getAll()
        XCTAssertLessThanOrEqual(records.count, 5)
    }

    /// Test concurrent reads during writes
    func testConcurrentReadsDuringWrites() async {
        // Given
        let iterations = 50

        // When
        await withTaskGroup(of: Void.self) { group in
            // Writers
            for i in 0..<iterations {
                group.addTask { [weak sut] in
                    guard let sut = sut else { return }
                    let record = TransformationRecord(
                        originalText: "Write \(i)",
                        resultText: "Result",
                        promptTemplateName: "Template"
                    )
                    await sut.add(record)
                }
            }

            // Readers
            for _ in 0..<iterations {
                group.addTask { [weak sut] in
                    guard let sut = sut else { return }
                    _ = await sut.getAll()
                }
            }
        }

        // Then - should complete without crash
        let records = await sut.getAll()
        XCTAssertLessThanOrEqual(records.count, 5)
    }

    // MARK: - Edge Case Tests

    /// Test adding identical records
    func testAddingIdenticalRecords() async {
        // Given
        let record = TransformationRecord(
            originalText: "Same",
            resultText: "Same Result",
            promptTemplateName: "Same Template"
        )

        // When
        for _ in 0..<3 {
            await sut.add(record)
        }
        let records = await sut.getAll()

        // Then
        XCTAssertEqual(records.count, 3, "Should allow duplicate records")
    }

    /// Test adding record with empty strings
    func testAddingRecordWithEmptyStrings() async {
        // Given
        let record = TransformationRecord(
            originalText: "",
            resultText: "",
            promptTemplateName: ""
        )

        // When
        await sut.add(record)
        let records = await sut.getAll()

        // Then
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.originalText, "")
    }
}
