import Foundation
import Security

// @MX:ANCHOR: KeychainService is the sole API key storage mechanism
// @MX:REASON: REQ-U-002 mandates Keychain-only storage; REQ-N-003 prohibits plain-text storage
// @MX:SPEC: SPEC-INLINE-001

// Protocol for testability (mock SecItem operations)
protocol KeychainStoring: Sendable {
    func save(data: Data, service: String, account: String) throws
    func retrieve(service: String, account: String) throws -> Data?
    func delete(service: String, account: String) throws
}

// Production Keychain implementation using Security framework
struct SystemKeychainStore: KeychainStoring {
    func save(data: Data, service: String, account: String) throws {
        // Delete existing item first to avoid errSecDuplicateItem
        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.saveFailed(status)
        }
    }

    func retrieve(service: String, account: String) throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw KeychainError.retrieveFailed(status)
        }
        return result as? Data
    }

    func delete(service: String, account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.deleteFailed(status)
        }
    }
}

// In-memory mock for testing
final class MockKeychainStore: KeychainStoring, @unchecked Sendable {
    private var storage: [String: Data] = [:]

    func save(data: Data, service: String, account: String) throws {
        let key = "\(service):\(account)"
        storage[key] = data
    }

    func retrieve(service: String, account: String) throws -> Data? {
        let key = "\(service):\(account)"
        return storage[key]
    }

    func delete(service: String, account: String) throws {
        let key = "\(service):\(account)"
        storage.removeValue(forKey: key)
    }
}

enum KeychainError: Error, Sendable {
    case saveFailed(OSStatus)
    case retrieveFailed(OSStatus)
    case deleteFailed(OSStatus)
    case encodingFailed
}

// REQ-U-002: API key stored exclusively in macOS Keychain
actor KeychainService {
    let serviceIdentifier = "com.hyoseopkim.inline-ai"
    private let accountKey = "anthropic-api-key"
    private let store: KeychainStoring

    init(store: KeychainStoring = SystemKeychainStore()) {
        self.store = store
    }

    func saveAPIKey(_ key: String) throws {
        guard let data = key.data(using: .utf8) else {
            throw KeychainError.encodingFailed
        }
        try store.save(data: data, service: serviceIdentifier, account: accountKey)
    }

    func retrieveAPIKey() throws -> String? {
        guard let data = try store.retrieve(service: serviceIdentifier, account: accountKey) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func deleteAPIKey() throws {
        try store.delete(service: serviceIdentifier, account: accountKey)
    }
}
