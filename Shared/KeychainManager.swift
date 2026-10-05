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
        // First try to delete any existing item
        delete(forKey: key)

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

    /// Retrieve data from iCloud Keychain
    public func getData(forKey key: String) -> Data? {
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

        if status == errSecItemNotFound {
            return nil
        }

        if status != errSecSuccess {
            #if DEBUG
            print("[KeychainManager] Failed to retrieve \(key): \(status)")
            #endif
            return nil
        }

        return result as? Data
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
