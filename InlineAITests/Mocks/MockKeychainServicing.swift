import Foundation
@testable import InlineAI

// MARK: - MockKeychainServicing
// In-memory mock implementing KeychainServicing for isolated unit tests

/// In-memory mock implementing KeychainServicing for isolated unit tests
/// Thread-safe via @unchecked Sendable (acceptable for test-only code)
final class MockKeychainServicing: KeychainServicing, @unchecked Sendable {
    private var storedKey: String?

    /// When true, all operations throw an error
    var shouldThrow = false

    func retrieveAPIKey() async throws -> String? {
        if shouldThrow { throw KeychainError.retrieveFailed(-1) }
        return storedKey
    }

    func saveAPIKey(_ key: String) async throws {
        if shouldThrow { throw KeychainError.saveFailed(-1) }
        storedKey = key
    }

    func deleteAPIKey() async throws {
        if shouldThrow { throw KeychainError.deleteFailed(-1) }
        storedKey = nil
    }

    // MARK: - Test Helpers

    /// Check if a key is currently stored
    var hasKey: Bool {
        return storedKey != nil
    }

    /// Reset mock state
    func reset() {
        storedKey = nil
        shouldThrow = false
    }
}
