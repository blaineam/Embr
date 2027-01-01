//
//  EncryptionManager.swift
//  Embr
//
//  Handles encryption/decryption of financial data using AES-256-GCM.
//  The encryption key is made the first time something is saved and stored in iCloud Keychain.
//  Reading only reads. A copy of each key is also kept under a name of its own.
//  Key automatically rolls every 90 days with transparent re-encryption.
//

import Foundation
import CryptoKit

/// Errors that can occur during encryption operations
enum EncryptionError: Error {
    case keyGenerationFailed
    case encryptionFailed
    case decryptionFailed
    case invalidData
    case keyUnavailable
}

/// Manages encryption of sensitive financial data
public final class EncryptionManager {

    public static let shared = EncryptionManager()

    /// Key rotation interval in seconds (90 days)
    let keyRotationInterval: TimeInterval = 90 * 24 * 60 * 60

    /// How long the previous key stays after a rotation, so a device that was offline can still hand over what it saved with it.
    let previousKeyLife: TimeInterval = 30 * 24 * 60 * 60

    /// Keychain key for storing key creation timestamp
    static let keyTimestampIdentifier = "embr-encryption-key-timestamp"

    /// Keychain key for storing the previous key (used during rotation)
    static let previousKeyIdentifier = "embr-encryption-key-previous"

    /// Every key in use is also stored under this prefix plus an id made from the key itself.
    static let keptKeyPrefix = "embr-data-encryption-key."

    /// The key that last opened the stored data, for saving while the current one is still on its way.
    private var lastOpened: SymmetricKey?

    /// Where the key, its timestamp and the previous key live. Production is
    /// always `KeychainManager.shared`; tests inject an in-memory keychain so
    /// the key lifecycle (locked reads, aged keys, rotation) is provable
    /// without touching the real iCloud Keychain.
    private let keychain: KeychainStoring

    /// Clock seam for the 90-day rotation check.
    private let now: () -> Date

    init(keychain: KeychainStoring = KeychainManager.shared, now: @escaping () -> Date = Date.init) {
        self.keychain = keychain
        self.now = now
    }

    // MARK: - Key Management

    /// Get or create the encryption key
    /// Key is stored in iCloud Keychain and syncs across devices
    public func getOrCreateKey() -> SymmetricKey {
        // When the keychain is unavailable the key may well exist; returning an
        // unpersisted throwaway key (instead of minting + storing a new one)
        // guarantees a transient failure can never replace the real key.
        resolveKey() ?? SymmetricKey(size: .bits256)
    }

    /// Whether saving now would make a new key.
    var hasNoKeyYet: Bool {
        lastOpened == nil && keychain.read(forKey: KeychainManager.encryptionKeyIdentifier) == .absent
    }

    /// The key to save with, minting one only when the keychain positively
    /// reports none exists. nil means the keychain cannot answer right now.
    /// Never call this to read: see `readingKeys`.
    private func resolveKey() -> SymmetricKey? {
        switch keychain.read(forKey: KeychainManager.encryptionKeyIdentifier) {
        case .found(let keyData):
            return SymmetricKey(data: keyData)
        case .unavailable:
            return nil
        case .absent:
            // Keep using the key that opened the data.
            if let lastOpened { return lastOpened }
            // If the new key cannot be persisted, nothing may be encrypted
            // with it: ciphertext under a key that is never stored is
            // unrecoverable (the next launch would mint yet another key).
            guard let newKey = generateNewKey() else { return nil }
            #if DEBUG
            print("[EncryptionManager] Generated and stored new encryption key")
            #endif
            return newKey
        }
    }

    /// Generate a new key and store it with timestamp. nil when the key could
    /// not be persisted (the caller must not use an unpersisted key).
    private func generateNewKey() -> SymmetricKey? {
        let newKey = SymmetricKey(size: .bits256)
        let keyData = newKey.withUnsafeBytes { Data($0) }
        guard keychain.setData(keyData, forKey: KeychainManager.encryptionKeyIdentifier) else {
            return nil
        }

        // Store key creation timestamp
        let timestampData = withUnsafeBytes(of: now().timeIntervalSince1970) { Data($0) }
        keychain.setData(timestampData, forKey: Self.keyTimestampIdentifier)
        keepCopy(of: newKey)

        return newKey
    }

    /// The name a key is kept under: a digest, which says nothing about the key.
    private static func keptIdentifier(for key: SymmetricKey) -> String {
        let digest = SHA256.hash(data: key.withUnsafeBytes { Data($0) })
        return keptKeyPrefix + digest.prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    private func keepCopy(of key: SymmetricKey) {
        let identifier = Self.keptIdentifier(for: key)
        guard keychain.read(forKey: identifier) == .absent else { return }
        keychain.setData(key.withUnsafeBytes { Data($0) }, forKey: identifier)
    }

    /// Every key here that may open the stored data, likeliest first. Reads only.
    private func readingKeys() -> [SymmetricKey] {
        ([KeychainManager.encryptionKeyIdentifier, Self.previousKeyIdentifier] + keychain.keys(withPrefix: Self.keptKeyPrefix))
            .compactMap { keychain.getData(forKey: $0) }.map { SymmetricKey(data: $0) }
    }

    /// Whether `encrypt` can succeed right now (key readable, or minted and
    /// persisted because none existed).
    var canEncrypt: Bool { resolveKey() != nil }

    /// Check if an encryption key exists
    public func hasKey() -> Bool {
        return keychain.exists(forKey: KeychainManager.encryptionKeyIdentifier)
    }

    /// Check if the key needs rotation
    public func needsKeyRotation() -> Bool {
        let stored = keychain.read(forKey: Self.keyTimestampIdentifier)
        // No key and no timestamp: nothing to rotate.
        if stored == .absent, !hasKey() { return false }
        // A keychain that cannot answer right now says nothing about the key's
        // age: never rewrite the timestamp (that would postpone rotation).
        if stored == .unavailable { return false }
        guard case .found(let timestampData) = stored,
              timestampData.count == MemoryLayout<TimeInterval>.size else {
            // No timestamp means key was created before rotation was implemented
            // Set timestamp to now and don't rotate yet (give it a full rotation period)
            let timestampData = withUnsafeBytes(of: now().timeIntervalSince1970) { Data($0) }
            keychain.setData(timestampData, forKey: Self.keyTimestampIdentifier)
            return false
        }

        let timestamp = timestampData.withUnsafeBytes { $0.load(as: TimeInterval.self) }
        let keyAge = now().timeIntervalSince1970 - timestamp
        return keyAge >= keyRotationInterval
    }

    // MARK: - Encryption

    /// Encrypt data using AES-256-GCM
    public func encrypt(_ data: Data) throws -> Data {
        guard let key = resolveKey() else { throw EncryptionError.keyUnavailable }

        do {
            let sealedBox = try AES.GCM.seal(data, using: key)
            guard let combined = sealedBox.combined else {
                throw EncryptionError.encryptionFailed
            }
            keepCopy(of: key)
            return combined
        } catch {
            #if DEBUG
            print("[EncryptionManager] Encryption failed: \(error)")
            #endif
            throw EncryptionError.encryptionFailed
        }
    }

    /// Decrypt data using AES-256-GCM
    /// Tries the current key, then the previous one (cross-device key rotation sync), then every kept copy.
    /// Never writes the current key: with none here it throws `keyUnavailable`, and the caller tries again later.
    public func decrypt(_ data: Data) throws -> Data {
        let keys = readingKeys()
        guard !keys.isEmpty else { throw EncryptionError.keyUnavailable }
        guard let sealedBox = try? AES.GCM.SealedBox(combined: data) else { throw EncryptionError.decryptionFailed }

        for key in keys {
            guard let opened = try? AES.GCM.open(sealedBox, using: key) else { continue }
            lastOpened = key
            keepCopy(of: key)
            return opened
        }
        #if DEBUG
        print("[EncryptionManager] Decryption failed: none of \(keys.count) keys opens the data")
        #endif
        throw EncryptionError.decryptionFailed
    }

    // MARK: - Convenience Methods for Codable Types

    /// Encrypt a Codable object
    public func encrypt<T: Encodable>(_ object: T) throws -> Data {
        let data = try PropertyListEncoder().encode(object)
        return try encrypt(data)
    }

    /// Decrypt to a Codable object
    public func decrypt<T: Decodable>(_ data: Data, as type: T.Type) throws -> T {
        let decryptedData = try decrypt(data)
        return try PropertyListDecoder().decode(type, from: decryptedData)
    }

    // MARK: - Key Rotation

    /// Rotate the encryption key with automatic re-encryption
    /// Returns true if rotation was successful, false if there was nothing to rotate
    /// The reEncryptBlock is called to re-encrypt all data with the new key
    @discardableResult
    public func rotateKeyIfNeeded(reEncryptBlock: () throws -> Void) -> Bool {
        guard needsKeyRotation() else {
            removePreviousKeyIfDue()
            return false
        }

        return performKeyRotation(reEncryptBlock: reEncryptBlock)
    }

    /// Force key rotation regardless of time
    /// The reEncryptBlock is called to re-encrypt all data with the new key
    @discardableResult
    public func forceKeyRotation(reEncryptBlock: () throws -> Void) -> Bool {
        return performKeyRotation(reEncryptBlock: reEncryptBlock)
    }

    /// Internal method to perform key rotation
    private func performKeyRotation(reEncryptBlock: () throws -> Void) -> Bool {
        // Rotation only ever starts from a positively-read current key that
        // has been safely copied to the previous-key slot. If the keychain is
        // locked (cannot answer) or the backup write fails, replacing the
        // current key would strand every existing ciphertext.
        guard case .found(let currentKeyData) = keychain.read(forKey: KeychainManager.encryptionKeyIdentifier),
              keychain.setData(currentKeyData, forKey: Self.previousKeyIdentifier) else {
            return false
        }

        // Generate new key (a failed write leaves the old key in place)
        guard let newKey = generateNewKey() else { return false }
        #if DEBUG
        print("[EncryptionManager] Key rotation: generated new key")
        #endif

        // Re-encrypt all data with new key
        do {
            try reEncryptBlock()
            #if DEBUG
            print("[EncryptionManager] Key rotation: re-encrypted all data")
            #endif

            // The retired key stays in the previous-key slot only.
            keychain.delete(forKey: Self.keptIdentifier(for: SymmetricKey(data: currentKeyData)))
            lastOpened = newKey

            // The previous key stays for a while to handle cross-device sync: see `removePreviousKeyIfDue`.
            return true
        } catch {
            #if DEBUG
            print("[EncryptionManager] Key rotation: re-encryption failed: \(error)")
            #endif
            // Rollback: restore previous key as current key
            keychain.setData(currentKeyData, forKey: KeychainManager.encryptionKeyIdentifier)
            keychain.delete(forKey: Self.keptIdentifier(for: newKey))
            #if DEBUG
            print("[EncryptionManager] Key rotation: rolled back to previous key")
            #endif
            return false
        }
    }

    /// Clean up the previous key once its time is over, checked at every launch. The current key's timestamp is the day of the rotation.
    /// Only when the stored data was just opened with another key: whatever still needs the previous one keeps it.
    private func removePreviousKeyIfDue() {
        guard let opened = lastOpened?.withUnsafeBytes({ Data($0) }),
              case .found(let previous) = keychain.read(forKey: Self.previousKeyIdentifier), previous != opened,
              case .found(let rotated) = keychain.read(forKey: Self.keyTimestampIdentifier), rotated.count == MemoryLayout<TimeInterval>.size,
              now().timeIntervalSince1970 - rotated.withUnsafeBytes({ $0.loadUnaligned(as: TimeInterval.self) }) >= previousKeyLife else { return }
        keychain.delete(forKey: Self.previousKeyIdentifier)
        #if DEBUG
        print("[EncryptionManager] Cleaned up previous encryption key")
        #endif
    }

    // MARK: - Key Reset (Manual Only)

    /// Reset the encryption key - USE WITH CAUTION
    /// This will make all previously encrypted data unreadable
    /// Only call this after decrypting and re-encrypting all data with the new key
    public func resetKey() {
        keychain.delete(forKey: KeychainManager.encryptionKeyIdentifier)
        keychain.delete(forKey: Self.keyTimestampIdentifier)
        keychain.delete(forKey: Self.previousKeyIdentifier)
        for kept in keychain.keys(withPrefix: Self.keptKeyPrefix) { keychain.delete(forKey: kept) }
        lastOpened = nil
        _ = getOrCreateKey() // Generate new key
        #if DEBUG
        print("[EncryptionManager] Encryption key has been reset")
        #endif
    }
}

// MARK: - Migration Helper

extension EncryptionManager {

    /// Check if data appears to be encrypted (starts with AES-GCM nonce pattern)
    /// AES-GCM combined data starts with 12-byte nonce
    public func isEncrypted(_ data: Data) -> Bool {
        // AES-GCM combined format: nonce (12 bytes) + ciphertext + tag (16 bytes)
        // Minimum size is 12 + 16 = 28 bytes
        guard data.count >= 28 else { return false }

        // Try to parse as AES-GCM sealed box - if it works, it's likely encrypted
        do {
            _ = try AES.GCM.SealedBox(combined: data)
            return true
        } catch {
            return false
        }
    }

    /// Attempt to decrypt data, returning nil if it fails (useful for migration)
    public func tryDecrypt(_ data: Data) -> Data? {
        do {
            return try decrypt(data)
        } catch {
            return nil
        }
    }
}
