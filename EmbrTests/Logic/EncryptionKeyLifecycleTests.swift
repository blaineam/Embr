//
//  EncryptionKeyLifecycleTests.swift
//  EmbrTests
//
//  The encryption key's whole life — creation, reuse, the 90-day rotation
//  trigger, previous-key fallback, rollback, reset — against an in-memory
//  keychain and an injected clock, so every branch is deterministic and no
//  test touches the real (iCloud-synced) keychain.
//

import XCTest
import CryptoKit
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class EncryptionKeyLifecycleTests: XCTestCase {

    private let day: TimeInterval = 24 * 60 * 60
    private let keyID = KeychainManager.encryptionKeyIdentifier

    // MARK: - getOrCreateKey

    func testGetOrCreateKey_FirstUse_MintsAndStoresKeyWithTimestamp() {
        let fixedNow = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { fixedNow })

        let key = manager.getOrCreateKey()

        XCTAssertEqual(key.bitCount, 256)
        XCTAssertEqual(keychain.currentKey, key.withUnsafeBytes { Data($0) })
        XCTAssertEqual(keychain.timestamp(), fixedNow)
        XCTAssertTrue(manager.hasKey())
    }

    func testGetOrCreateKey_ExistingKey_IsReturnedAndNeverRewritten() {
        let (manager, keychain) = makeIsolatedEncryption()
        let first = manager.getOrCreateKey().withUnsafeBytes { Data($0) }
        let setsAfterCreate = keychain.setCount

        let second = manager.getOrCreateKey().withUnsafeBytes { Data($0) }

        XCTAssertEqual(first, second)
        XCTAssertEqual(keychain.setCount, setsAfterCreate, "reading an existing key must not write the keychain")
    }

    func testGetOrCreateKey_LockedKeychain_MustNotReplaceExistingKey() {
        // KeychainManager.read distinguishes "absent" from "unavailable"; only
        // a positive absent mints a key. A failed read must never replace it.
        let (manager, keychain) = makeIsolatedEncryption()
        let original = manager.getOrCreateKey().withUnsafeBytes { Data($0) }

        keychain.failReads = true
        _ = manager.getOrCreateKey()
        keychain.failReads = false

        XCTAssertEqual(keychain.currentKey, original, "a failed read must not overwrite the existing key")
        keychain.failReads = true
        XCTAssertThrowsError(try manager.encrypt(Data("x".utf8)), "encrypt must refuse while the key is unavailable")
        XCTAssertThrowsError(try manager.decrypt(Data(count: 40)))
    }

    func testDecrypt_WithNoKey_ThrowsAndWritesNothing() throws {
        let (elsewhere, _) = makeIsolatedEncryption()
        let ciphertext = try elsewhere.encrypt(Data("x".utf8))
        let (manager, keychain) = makeIsolatedEncryption()

        XCTAssertThrowsError(try manager.decrypt(ciphertext)) {
            XCTAssertEqual($0 as? EncryptionError, .keyUnavailable)
        }
        XCTAssertNil(manager.tryDecrypt(ciphertext))
        XCTAssertFalse(manager.needsKeyRotation())
        XCTAssertEqual(keychain.setCount, 0, "reading writes nothing")
    }

    func testEncrypt_CurrentKeyStillSyncing_SavesWithTheKeyThatOpenedTheData() throws {
        // Only the previous key is on this device.
        let (elsewhere, elsewhereKeychain) = makeIsolatedEncryption()
        let ciphertext = try elsewhere.encrypt(Data("x".utf8))
        elsewhere.forceKeyRotation {}
        let keychain = InMemoryKeychain()
        keychain.setData(try XCTUnwrap(elsewhereKeychain.previousKey), forKey: EncryptionManager.previousKeyIdentifier)
        let manager = EncryptionManager(keychain: keychain)

        XCTAssertEqual(try manager.decrypt(ciphertext), Data("x".utf8))
        let saved = try manager.encrypt(Data("y".utf8))

        XCTAssertNil(keychain.currentKey, "no second current key")
        XCTAssertEqual(try elsewhere.decrypt(saved), Data("y".utf8), "the other device can read it")
    }

    func testEncrypt_NewKeyCannotBePersisted_Throws() {
        let (manager, keychain) = makeIsolatedEncryption()
        keychain.failWrites = true

        XCTAssertThrowsError(try manager.encrypt(Data("x".utf8))) {
            XCTAssertEqual($0 as? EncryptionError, .keyUnavailable)
        }
        XCTAssertNil(keychain.currentKey)
    }

    func testRotation_LockedKeychain_DoesNotReplaceKey() {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { now })
        let original = manager.getOrCreateKey().withUnsafeBytes { Data($0) }
        now = now.addingTimeInterval(120 * 24 * 60 * 60)
        keychain.failReads = true
        var ran = false

        XCTAssertFalse(manager.rotateKeyIfNeeded { ran = true })
        keychain.failReads = false

        XCTAssertFalse(ran)
        XCTAssertEqual(keychain.currentKey, original)
    }

    func testRotation_BackupWriteFails_DoesNotReplaceKey() {
        let (manager, keychain) = makeIsolatedEncryption()
        let original = manager.getOrCreateKey().withUnsafeBytes { Data($0) }
        keychain.failWrites = true

        XCTAssertFalse(manager.forceKeyRotation {})

        XCTAssertEqual(keychain.currentKey, original)
    }

    func testNeedsKeyRotation_LockedKeychain_DoesNotRewriteTimestamp() {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { now })
        _ = manager.getOrCreateKey()
        let created = keychain.timestamp()
        now = now.addingTimeInterval(120 * 24 * 60 * 60)
        keychain.failReads = true

        XCTAssertFalse(manager.needsKeyRotation())
        keychain.failReads = false

        XCTAssertEqual(keychain.timestamp(), created)
        XCTAssertTrue(manager.needsKeyRotation())
    }

    // MARK: - needsKeyRotation

    func testNeedsKeyRotation_FreshKey_False() {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, _) = makeIsolatedEncryption(now: { now })
        _ = manager.getOrCreateKey()

        now = now.addingTimeInterval(89 * day)
        XCTAssertFalse(manager.needsKeyRotation())
    }

    func testNeedsKeyRotation_At90Days_True() {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, _) = makeIsolatedEncryption(now: { now })
        _ = manager.getOrCreateKey()

        now = now.addingTimeInterval(90 * day)
        XCTAssertTrue(manager.needsKeyRotation())
        XCTAssertEqual(manager.keyRotationInterval, 90 * day)
    }

    func testNeedsKeyRotation_MissingTimestamp_FalseAndStampsNow() {
        let fixedNow = Date(timeIntervalSince1970: 1_900_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { fixedNow })
        keychain.setData(Data(repeating: 7, count: 32), forKey: keyID)   // pre-rotation-era key, no timestamp

        XCTAssertFalse(manager.needsKeyRotation(), "a legacy key gets a full rotation period")
        XCTAssertEqual(keychain.timestamp(), fixedNow, "the missing timestamp is written as 'now'")
    }

    func testNeedsKeyRotation_MalformedTimestamp_TreatedAsMissing() {
        let fixedNow = Date(timeIntervalSince1970: 1_900_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { fixedNow })
        keychain.setData(Data([1, 2, 3]), forKey: EncryptionManager.keyTimestampIdentifier)

        XCTAssertFalse(manager.needsKeyRotation())
        XCTAssertEqual(keychain.timestamp(), fixedNow)
    }

    // MARK: - rotateKeyIfNeeded

    func testRotateKeyIfNeeded_FreshKey_DoesNotRunReEncrypt() {
        let (manager, keychain) = makeIsolatedEncryption()
        let key = manager.getOrCreateKey().withUnsafeBytes { Data($0) }
        var ran = false

        let rotated = manager.rotateKeyIfNeeded { ran = true }

        XCTAssertFalse(rotated)
        XCTAssertFalse(ran)
        XCTAssertEqual(keychain.currentKey, key)
        XCTAssertNil(keychain.previousKey)
    }

    func testRotateKeyIfNeeded_AgedKey_RotatesAndKeepsPreviousKey() throws {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { now })
        let oldKey = manager.getOrCreateKey().withUnsafeBytes { Data($0) }
        let oldCiphertext = try manager.encrypt(Data("before rotation".utf8))

        now = now.addingTimeInterval(91 * day)
        var ran = 0
        let rotated = manager.rotateKeyIfNeeded { ran += 1 }

        XCTAssertTrue(rotated)
        XCTAssertEqual(ran, 1)
        XCTAssertNotEqual(keychain.currentKey, oldKey)
        XCTAssertEqual(keychain.previousKey, oldKey)
        XCTAssertEqual(keychain.timestamp(), now, "the new key's age restarts")
        XCTAssertFalse(manager.needsKeyRotation())
        XCTAssertEqual(try manager.decrypt(oldCiphertext), Data("before rotation".utf8),
                       "data from before the rotation stays readable via the previous key")
    }

    func testPreviousKey_GoesAtALaterLaunchOnceItsTimeIsOver() throws {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { now })
        _ = manager.getOrCreateKey()
        now = now.addingTimeInterval(91 * day)
        XCTAssertTrue(manager.rotateKeyIfNeeded {})
        let ciphertext = try manager.encrypt(Data("after rotation".utf8))

        now = now.addingTimeInterval(29 * day)
        let sooner = EncryptionManager(keychain: keychain, now: { now })
        _ = try sooner.decrypt(ciphertext)
        XCTAssertFalse(sooner.rotateKeyIfNeeded {})
        XCTAssertNotNil(keychain.previousKey)

        now = now.addingTimeInterval(2 * day)
        let later = EncryptionManager(keychain: keychain, now: { now })
        XCTAssertFalse(later.rotateKeyIfNeeded {})
        XCTAssertNotNil(keychain.previousKey, "nothing was opened yet, so nothing shows that it can go")
        _ = try later.decrypt(ciphertext)
        XCTAssertFalse(later.rotateKeyIfNeeded {})
        XCTAssertNil(keychain.previousKey)
        XCTAssertEqual(try later.decrypt(ciphertext), Data("after rotation".utf8))
    }

    func testPreviousKey_StaysWhileTheStoredDataNeedsIt() throws {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { now })
        let ciphertext = try manager.encrypt(Data("from a device that was offline".utf8))
        now = now.addingTimeInterval(91 * day)
        XCTAssertTrue(manager.rotateKeyIfNeeded {})

        now = now.addingTimeInterval(60 * day)
        let later = EncryptionManager(keychain: keychain, now: { now })
        _ = try later.decrypt(ciphertext)
        XCTAssertFalse(later.rotateKeyIfNeeded {})
        XCTAssertNotNil(keychain.previousKey)
        XCTAssertEqual(try later.decrypt(ciphertext), Data("from a device that was offline".utf8))
    }

    func testRotation_ReEncryptFailure_RollsBackToPreviousKey() {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { now })
        let oldKey = manager.getOrCreateKey().withUnsafeBytes { Data($0) }
        now = now.addingTimeInterval(120 * day)

        struct Boom: Error {}
        let rotated = manager.rotateKeyIfNeeded { throw Boom() }

        XCTAssertFalse(rotated)
        XCTAssertEqual(keychain.currentKey, oldKey, "a failed re-encryption must restore the old key")
    }

    // MARK: - Cross-device previous-key fallback

    func testDecrypt_FallsBackToPreviousKey() throws {
        // Device A encrypted with its key K1, then rotated to K2 (K1 kept as
        // previous). Data written by a device still on K1 must still open.
        let (deviceA, keychainA) = makeIsolatedEncryption()
        let k1 = deviceA.getOrCreateKey().withUnsafeBytes { Data($0) }

        let deviceStillOnK1 = InMemoryKeychain()
        deviceStillOnK1.setData(k1, forKey: keyID)
        let lagging = EncryptionManager(keychain: deviceStillOnK1)
        let ciphertext = try lagging.encrypt(Data("from lagging device".utf8))

        deviceA.forceKeyRotation {}
        XCTAssertNotEqual(keychainA.currentKey, k1)

        XCTAssertEqual(try deviceA.decrypt(ciphertext), Data("from lagging device".utf8))
    }

    func testDecrypt_NeitherKeyMatches_Throws() throws {
        let (a, _) = makeIsolatedEncryption()
        let (b, _) = makeIsolatedEncryption()
        b.forceKeyRotation {}
        let ciphertext = try a.encrypt(Data("x".utf8))

        XCTAssertThrowsError(try b.decrypt(ciphertext))
        XCTAssertNil(b.tryDecrypt(ciphertext))
    }

    // MARK: - resetKey

    func testResetKey_ReplacesKeyAndClearsPreviousSoOldDataIsUnreadable() throws {
        let (manager, keychain) = makeIsolatedEncryption()
        let ciphertext = try manager.encrypt(Data("old".utf8))
        manager.forceKeyRotation {}          // leaves a previous key behind
        XCTAssertNotNil(keychain.previousKey)
        let keyBeforeReset = keychain.currentKey

        manager.resetKey()

        XCTAssertNil(keychain.previousKey)
        XCTAssertNotNil(keychain.currentKey)
        XCTAssertNotEqual(keychain.currentKey, keyBeforeReset)
        XCTAssertNotNil(keychain.timestamp())
        XCTAssertThrowsError(try manager.decrypt(ciphertext))
    }

    // MARK: - DebtTracker rotation hooks

    func testDebtTracker_PerformKeyRotationIfNeeded_ReEncryptsStoreUnderNewKey() throws {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { now })
        let store = MockKeyValueStore()
        let tracker = DebtTracker([], store: store, encryption: manager)
        tracker.save(DebtFixtures.creditCard)
        let oldPayload = try XCTUnwrap(store.data(forKey: "EmbrDebtsEncrypted"))

        now = now.addingTimeInterval(100 * day)
        tracker.performKeyRotationIfNeeded()

        let newPayload = try XCTUnwrap(store.data(forKey: "EmbrDebtsEncrypted"))
        XCTAssertNotEqual(newPayload, oldPayload, "the payload must be rewritten")

        // Only the NEW key may be needed to read it: drop the previous key.
        keychain.delete(forKey: EncryptionManager.previousKeyIdentifier)
        let decoded = try manager.decrypt(newPayload, as: [Debt].self)
        XCTAssertEqual(decoded.map(\.id), tracker.debts.map(\.id))
        XCTAssertThrowsError(try manager.decrypt(oldPayload), "old payload was under the retired key")
    }

    func testDebtTracker_PerformKeyRotationIfNeeded_FreshKey_LeavesPayloadAlone() throws {
        let (manager, _) = makeIsolatedEncryption()
        let store = MockKeyValueStore()
        let tracker = DebtTracker([], store: store, encryption: manager)
        tracker.save(DebtFixtures.creditCard)
        let payload = store.data(forKey: "EmbrDebtsEncrypted")

        tracker.performKeyRotationIfNeeded()

        XCTAssertEqual(store.data(forKey: "EmbrDebtsEncrypted"), payload)
    }

    func testDebtTracker_InjectedStore_DoesNotRotateOnInit() {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (manager, keychain) = makeIsolatedEncryption(now: { now })
        let key = manager.getOrCreateKey().withUnsafeBytes { Data($0) }
        now = now.addingTimeInterval(400 * day)

        _ = DebtTracker([], store: MockKeyValueStore(), encryption: manager)

        XCTAssertEqual(keychain.currentKey, key, "test doubles must never trigger automatic rotation")
    }
}
