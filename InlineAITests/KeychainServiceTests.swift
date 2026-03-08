import XCTest
import Foundation
@testable import InlineAI

final class KeychainServiceTests: XCTestCase {

    // MARK: - Mock Keychain for Testing

    func testStoresAPIKey() async throws {
        let keychain = MockKeychainStore()
        let service = KeychainService(store: keychain)
        try await service.saveAPIKey("sk-ant-test-key-123")
        let retrieved = try await service.retrieveAPIKey()
        XCTAssertEqual(retrieved, "sk-ant-test-key-123")
    }

    func testRetrievesStoredAPIKey() async throws {
        let keychain = MockKeychainStore()
        let service = KeychainService(store: keychain)
        try await service.saveAPIKey("sk-ant-retrieve-test")
        let key = try await service.retrieveAPIKey()
        XCTAssertEqual(key, "sk-ant-retrieve-test")
    }

    func testReturnsNilWhenEmpty() async throws {
        let keychain = MockKeychainStore()
        let service = KeychainService(store: keychain)
        let key = try await service.retrieveAPIKey()
        XCTAssertNil(key)
    }

    func testUpdatesExistingKey() async throws {
        let keychain = MockKeychainStore()
        let service = KeychainService(store: keychain)
        try await service.saveAPIKey("old-key")
        try await service.saveAPIKey("new-key")
        let key = try await service.retrieveAPIKey()
        XCTAssertEqual(key, "new-key")
    }

    func testDeletesAPIKey() async throws {
        let keychain = MockKeychainStore()
        let service = KeychainService(store: keychain)
        try await service.saveAPIKey("key-to-delete")
        try await service.deleteAPIKey()
        let key = try await service.retrieveAPIKey()
        XCTAssertNil(key)
    }

    func testUsesCorrectServiceID() async {
        let keychain = MockKeychainStore()
        let service = KeychainService(store: keychain)
        let serviceIdentifier = await service.serviceIdentifier
        XCTAssertEqual(serviceIdentifier, "com.hyoseopkim.inline-ai")
    }
}
