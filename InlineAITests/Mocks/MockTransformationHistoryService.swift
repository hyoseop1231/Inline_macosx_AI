import Foundation
@testable import InlineAI

// MARK: - MockTransformationHistoryService
// Mock implementation of TransformationHistoryProviding for testing
// Uses the same protocol defined in InlineAI.TransformationHistoryService

/// Mock implementation for testing transformation history behavior
/// Conforms to TransformationHistoryProviding from InlineAI module
actor MockTransformationHistoryServiceActor: TransformationHistoryProviding {

    // MARK: - Call Tracking

    /// Records that were added via add()
    private(set) var addedRecords: [TransformationRecord] = []

    /// Number of times add() was called
    private(set) var addCallCount: Int = 0

    /// Number of times getAll() was called
    private(set) var getAllCallCount: Int = 0

    /// Number of times clear() was called
    private(set) var clearCallCount: Int = 0

    // MARK: - Behavior Control

    /// If true, add() will not actually store records
    var shouldSkipAdd: Bool = false

    /// Maximum records to store (default matches production: 5)
    var maxRecords: Int = 5

    // MARK: - TransformationHistoryProviding

    func add(_ record: TransformationRecord) {
        addCallCount += 1

        if shouldSkipAdd {
            return
        }

        if addedRecords.count >= maxRecords {
            addedRecords.removeFirst()
        }
        addedRecords.append(record)
    }

    func getAll() -> [TransformationRecord] {
        getAllCallCount += 1
        return addedRecords
    }

    func clear() {
        clearCallCount += 1
        addedRecords.removeAll()
    }

    // MARK: - Test Helpers

    /// Reset all tracking state
    func reset() {
        addedRecords.removeAll()
        addCallCount = 0
        getAllCallCount = 0
        clearCallCount = 0
        shouldSkipAdd = false
    }

    /// Pre-populate with test data
    func populateTestData(count: Int) {
        for i in 0..<count {
            addedRecords.append(TransformationRecord(
                originalText: "Test text \(i)",
                resultText: "Test result \(i)",
                promptTemplateName: "Template \(i)"
            ))
        }
    }

    /// Verify add was called with specific original text
    func verifyAddCalled(withOriginalText text: String) -> Bool {
        return addedRecords.contains { $0.originalText == text }
    }
}

// MARK: - Convenience Factory

extension MockTransformationHistoryServiceActor {

    /// Create a mock with pre-populated test data
    static func withTestData(count: Int = 3) -> MockTransformationHistoryServiceActor {
        let mock = MockTransformationHistoryServiceActor()
        // Note: Cannot call populateTestData synchronously on actor
        // Use the mock and call populateTestData in an async context
        return mock
    }

    /// Create an empty mock
    static func empty() -> MockTransformationHistoryServiceActor {
        return MockTransformationHistoryServiceActor()
    }
}
