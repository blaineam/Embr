//
//  KeychainManager.swift
//  Embr
//
//  Secure storage using iCloud Keychain for the encryption key.
//  Key syncs securely across devices via iCloud Keychain.
//

import Foundation
import Security

/// The keychain operations EncryptionManager depends on. `KeychainManager`
/// is the only production conformer; tests inject an in-memory fake.
protocol KeychainStoring: AnyObject {
    @discardableResult
    func setData(_ data: Data, forKey key: String) -> Bool
    func getData(forKey key: String) -> Data?
    @discardableResult
    func delete(forKey key: String) -> Bool
    func exists(forKey key: String) -> Bool
    /// Three-way read: an item that is genuinely absent is NOT the same as a
    /// keychain that cannot answer right now (locked, interaction not allowed,
    /// missing entitlement). Callers that mint keys must only do so on `.absent`.
    func read(forKey key: String) -> KeychainReadResult
    /// The names of the items that start with `prefix`, in a fixed order; empty when the keychain cannot answer.
    func keys(withPrefix prefix: String) -> [String]
}

enum KeychainReadResult: Equatable {
    case found(Data)
    case absent
    case unavailable
}

extension KeychainStoring {
    /// Fakes that cannot fail transiently inherit the two-way behaviour.
    func read(forKey key: String) -> KeychainReadResult {
        if let data = getData(forKey: key) { return .found(data) }
        return .absent
    }

    func keys(withPrefix prefix: String) -> [String] { [] }
}

/// Manages secure storage in iCloud Keychain
public final class KeychainManager: KeychainStoring {

    public static let shared = KeychainManager()

    /// Service identifier for keychain items
    private let service = "com.blaineam.Embr"

    /// Key for the data encryption key
    static let encryptionKeyIdentifier = "embr-data-encryption-key"

    private init() {}

    // MARK: - Public API

    /// Store data in iCloud Keychain
    @discardableResult
    public func setData(_ data: Data, forKey key: String) -> Bool {
        // Update in place when the item exists, so a failed write can never
        // leave the user without their (only) encryption key. Delete-then-add
        // would lose the synced key if the add then failed.
        let match: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecAttrSynchronizable as String: kSecAttrSynchronizableAny
        ]
        let updateStatus = SecItemUpdate(match as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        if updateStatus != errSecItemNotFound {
            #if DEBUG
            print("[KeychainManager] Failed to update \(key): \(updateStatus)")
            #endif
            return false
        }

        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            // Enable iCloud Keychain sync
            kSecAttrSynchronizable as String: true
        ]

        var status = SecItemAdd(query as CFDictionary, nil)

        // If iCloud sync fails, try without sync
        if status == errSecMissingEntitlement || status == -34018 {
            query[kSecAttrSynchronizable as String] = false
            status = SecItemAdd(query as CFDictionary, nil)
        }

        if status != errSecSuccess {
            #if DEBUG
            print("[KeychainManager] Failed to store \(key): \(status)")
            #endif
            return false
        }

        return true
    }

    /// Retrieve data from iCloud Keychain (nil for absent AND unavailable;
    /// use `read(forKey:)` when the difference matters).
    public func getData(forKey key: String) -> Data? {
        if case .found(let data) = read(forKey: key) { return data }
        return nil
    }

    func read(forKey key: String) -> KeychainReadResult {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            // Search both synced and non-synced items
            kSecAttrSynchronizable as String: kSecAttrSynchronizableAny
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecItemNotFound { return .absent }

        if status != errSecSuccess {
            #if DEBUG
            print("[KeychainManager] Failed to retrieve \(key): \(status)")
            #endif
            return .unavailable
        }

        if let data = result as? Data { return .found(data) }
        return .unavailable
    }

    func keys(withPrefix prefix: String) -> [String] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecAttrSynchronizable as String: kSecAttrSynchronizableAny
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let items = result as? [[String: Any]] else { return [] }
        return Set(items.compactMap { $0[kSecAttrAccount as String] as? String }.filter { $0.hasPrefix(prefix) }).sorted()
    }

    /// Delete an item from iCloud Keychain
    @discardableResult
    public func delete(forKey key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            // Delete both synced and non-synced items
            kSecAttrSynchronizable as String: kSecAttrSynchronizableAny
        ]

        let status = SecItemDelete(query as CFDictionary)

        return status == errSecSuccess || status == errSecItemNotFound
    }

    /// Check if a key exists in the Keychain
    public func exists(forKey key: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: false,
            kSecAttrSynchronizable as String: kSecAttrSynchronizableAny
        ]

        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status == errSecSuccess
    }
}
