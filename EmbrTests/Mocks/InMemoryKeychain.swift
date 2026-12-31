//
//  InMemoryKeychain.swift
//  EmbrTests
//
//  In-memory `KeychainStoring` fake so the encryption-key lifecycle can be
//  tested hermetically, including the failure modes the real keychain hits
//  in the field: a locked or not-yet-synced keychain whose reads return nil
//  while the item still exists, and writes that fail.
//

import Foundation
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class InMemoryKeychain: KeychainStoring {

    private(set) var items: [String: Data] = [:]

    /// Simulates a locked / unentitled keychain: every read returns nil even
    /// though the item is still stored (this is what `KeychainManager.getData`
    /// reports for any status other than success).
    var failReads = false

    /// Simulates a keychain that refuses writes (SecItemAdd failing).
    var failWrites = false

    private(set) var setCount = 0
    private(set) var deleteCount = 0
    private(set) var readCount = 0

    /// Every keychain operation of any kind.
    var operationCount: Int { setCount + deleteCount + readCount }

    @discardableResult
    func setData(_ data: Data, forKey key: String) -> Bool {
        setCount += 1
        // KeychainManager.setData updates in place: a refused write leaves
        // any existing item untouched.
        guard !failWrites else { return false }
        items[key] = data
        return true
    }

    func getData(forKey key: String) -> Data? {
        readCount += 1
        guard !failReads else { return nil }
        return items[key]
    }

    func read(forKey key: String) -> KeychainReadResult {
        readCount += 1
        if failReads { return .unavailable }
        if let data = items[key] { return .found(data) }
        return .absent
    }

    @discardableResult
    func delete(forKey key: String) -> Bool {
        deleteCount += 1
        items[key] = nil
        return true
    }

    func exists(forKey key: String) -> Bool {
        readCount += 1
        guard !failReads else { return false }
        return items[key] != nil
    }

    func keys(withPrefix prefix: String) -> [String] {
        readCount += 1
        guard !failReads else { return [] }
        return items.keys.filter { $0.hasPrefix(prefix) }.sorted()
    }

    // MARK: - Test helpers

    func storeTimestamp(_ date: Date) {
        items[EncryptionManager.keyTimestampIdentifier] =
            withUnsafeBytes(of: date.timeIntervalSince1970) { Data($0) }
    }

    func timestamp() -> Date? {
        guard let data = items[EncryptionManager.keyTimestampIdentifier],
              data.count == MemoryLayout<TimeInterval>.size else { return nil }
        return Date(timeIntervalSince1970: data.withUnsafeBytes { $0.load(as: TimeInterval.self) })
    }

    var currentKey: Data? { items[KeychainManager.encryptionKeyIdentifier] }
    var previousKey: Data? { items[EncryptionManager.previousKeyIdentifier] }
}

/// A `MockKeyValueStore` that also counts every read and write, so tests can
/// prove a code path never touched persistence at all.
final class SpyKeyValueStore: MockKeyValueStore {
    private(set) var dataReads = 0
    private(set) var dataWrites = 0
    private(set) var otherWrites = 0
    private(set) var removals = 0

    override func data(forKey key: String) -> Data? {
        dataReads += 1
        return super.data(forKey: key)
    }

    override func set(_ data: Data?, forKey key: String) {
        dataWrites += 1
        super.set(data, forKey: key)
    }

    override func set(_ value: Double, forKey key: String) {
        otherWrites += 1
        super.set(value, forKey: key)
    }

    override func set(_ aString: String?, forKey key: String) {
        otherWrites += 1
        super.set(aString, forKey: key)
    }

    override func removeObject(forKey key: String) {
        removals += 1
        super.removeObject(forKey: key)
    }

    var totalWrites: Int { dataWrites + otherWrites + removals }

    /// Zero the counters (including synchronize) but keep stored values.
    func reset(keepingData: Bool) {
        dataReads = 0; dataWrites = 0; otherWrites = 0; removals = 0
        if keepingData { resetSynchronizeCount() } else { reset() }
    }
}

/// Builds an isolated EncryptionManager + keychain pair for a test.
func makeIsolatedEncryption(now: @escaping () -> Date = Date.init) -> (EncryptionManager, InMemoryKeychain) {
    let keychain = InMemoryKeychain()
    return (EncryptionManager(keychain: keychain, now: now), keychain)
}
