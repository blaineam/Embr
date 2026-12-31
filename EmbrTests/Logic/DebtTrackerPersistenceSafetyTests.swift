//
//  DebtTrackerPersistenceSafetyTests.swift
//  EmbrTests
//
//  The data-loss guard rails around DebtTracker's encrypted payload. The
//  scenario that matters: a device whose keychain cannot (yet) produce the
//  key that encrypted the iCloud payload — a brand-new phone before iCloud
//  Keychain syncs, the watch, or a locked keychain. Whatever that device
//  does, it must never replace the user's real ciphertext with an empty list.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class DebtTrackerPersistenceSafetyTests: XCTestCase {

    private let debtsKey = "EmbrDebtsEncrypted"

    /// Ciphertext of `debts` under a key this device's keychain does not hold.
    private func foreignCiphertext(for debts: [Debt]) throws -> Data {
        let (otherDevice, _) = makeIsolatedEncryption()
        return try otherDevice.encrypt(debts)
    }

    // MARK: - Load path

    func testInit_UndecryptablePayload_FallsBackToSampleDebtsWithoutTouchingStore() throws {
        let store = SpyKeyValueStore()
        let original = try foreignCiphertext(for: DebtFixtures.typicalPortfolio)
        store.set(original, forKey: debtsKey)
        let (encryption, _) = makeIsolatedEncryption()
        let writesBefore = store.dataWrites

        let tracker = DebtTracker([], store: store, encryption: encryption)

        XCTAssertTrue(tracker.debts.isEmpty, "undecryptable data cannot be shown")
        XCTAssertEqual(store.dataWrites, writesBefore, "loading must never write the payload")
        XCTAssertEqual(store.data(forKey: debtsKey), original, "the user's ciphertext must be untouched after load")
    }

    func testInit_UndecryptablePayload_ThenSave_MustNotClobberCloudCiphertext() throws {
        // DebtTracker remembers that the store holds a payload it could not
        // read and refuses to persist over it (a brand-new device whose iCloud
        // Keychain has not synced the key yet must not wipe the user's debts).
        let store = MockKeyValueStore()
        let original = try foreignCiphertext(for: DebtFixtures.typicalPortfolio)
        store.set(original, forKey: debtsKey)
        let (encryption, _) = makeIsolatedEncryption()

        let tracker = DebtTracker([], store: store, encryption: encryption)
        tracker.save(DebtFixtures.simpleDebt(name: "Added on new device"))

        XCTAssertEqual(store.data(forKey: debtsKey), original,
                       "a device that cannot read the payload must not replace it")
    }

    func testUnreadablePayload_SaveReportsNotPersisted_AndKeepsInMemoryDebt() throws {
        let store = MockKeyValueStore()
        store.set(try foreignCiphertext(for: DebtFixtures.typicalPortfolio), forKey: debtsKey)
        let (encryption, _) = makeIsolatedEncryption()
        let tracker = DebtTracker([], store: store, encryption: encryption)

        XCTAssertFalse(tracker.canPersist)
        XCTAssertFalse(tracker.save(DebtFixtures.simpleDebt(name: "Local only")))
        XCTAssertEqual(tracker.debts.count, 1)
    }

    func testUnreadablePayload_KeyArrivesLater_AdoptsStoredAndKeepsLocalDebts() throws {
        let store = MockKeyValueStore()
        let (remote, _) = makeIsolatedEncryption()
        let remoteKeyData = remote.getOrCreateKey().withUnsafeBytes { Data($0) }
        store.set(try remote.encrypt(DebtFixtures.typicalPortfolio), forKey: debtsKey)

        let keychain = InMemoryKeychain()
        let tracker = DebtTracker([], store: store, encryption: EncryptionManager(keychain: keychain))
        XCTAssertTrue(tracker.debts.isEmpty)
        XCTAssertFalse(tracker.save(DebtFixtures.simpleDebt(name: "Local only")))

        // iCloud Keychain syncs the real key.
        keychain.setData(remoteKeyData, forKey: KeychainManager.encryptionKeyIdentifier)
        XCTAssertTrue(tracker.save(DebtFixtures.simpleDebt(name: "Second local")))

        let names = Set(tracker.debts.map(\.name))
        XCTAssertTrue(names.isSuperset(of: DebtFixtures.typicalPortfolio.map(\.name)))
        XCTAssertTrue(names.contains("Local only") && names.contains("Second local"))
        let persisted = try remote.decrypt(try XCTUnwrap(store.data(forKey: debtsKey)), as: [Debt].self)
        XCTAssertEqual(persisted.count, DebtFixtures.typicalPortfolio.count + 2)
    }

    func testUnreadablePayload_ForegroundRetryLoadsDebtsOnceKeyArrives() throws {
        let store = MockKeyValueStore()
        let (remote, _) = makeIsolatedEncryption()
        let remoteKeyData = remote.getOrCreateKey().withUnsafeBytes { Data($0) }
        store.set(try remote.encrypt(DebtFixtures.typicalPortfolio), forKey: debtsKey)
        let keychain = InMemoryKeychain()
        let tracker = DebtTracker([], store: store, encryption: EncryptionManager(keychain: keychain))
        XCTAssertTrue(tracker.debts.isEmpty)

        keychain.setData(remoteKeyData, forKey: KeychainManager.encryptionKeyIdentifier)
        tracker.processAutoPayments()

        XCTAssertEqual(tracker.debts.count, DebtFixtures.typicalPortfolio.count)
        XCTAssertTrue(tracker.canPersist)
    }

    func testUnreadablePayload_RotationDoesNotRun() throws {
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let (encryption, keychain) = makeIsolatedEncryption(now: { now })
        _ = encryption.getOrCreateKey()
        let store = MockKeyValueStore()
        let original = try foreignCiphertext(for: DebtFixtures.typicalPortfolio)
        store.set(original, forKey: debtsKey)
        let tracker = DebtTracker([], store: store, encryption: encryption)
        let key = keychain.currentKey
        now = now.addingTimeInterval(120 * 24 * 60 * 60)

        tracker.performKeyRotationIfNeeded()

        XCTAssertEqual(store.data(forKey: debtsKey), original)
        XCTAssertEqual(keychain.currentKey, key)
    }

    // MARK: - Fresh device with a stored list

    /// The list as another device stored it, and that device's key.
    private func otherDevice(_ debts: [Debt] = DebtFixtures.typicalPortfolio) throws -> (payload: Data, key: Data) {
        let (encryption, keychain) = makeIsolatedEncryption()
        return (try encryption.encrypt(debts), try XCTUnwrap(keychain.currentKey))
    }

    func testFreshDevice_StoredListWithoutItsKey_WritesNothingToTheKeychain() throws {
        let (payload, realKey) = try otherDevice()
        let store = MockKeyValueStore()
        store.set(payload, forKey: debtsKey)
        let (encryption, keychain) = makeIsolatedEncryption()

        let tracker = DebtTracker([], store: store, encryption: encryption)
        XCTAssertFalse(tracker.canPersist)
        XCTAssertFalse(tracker.save(DebtFixtures.simpleDebt(name: "Added too early")))
        tracker.processAutoPayments()
        tracker.retryUnreadablePayload()
        tracker.performKeyRotationIfNeeded()
        let reloaded = expectation(description: "notification handled")
        DebtTracker.dataDidChangeHandler = { _ in reloaded.fulfill() }
        defer { DebtTracker.dataDidChangeHandler = nil }
        tracker.notificationFromCloud(notification: NSNotification(name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil))
        wait(for: [reloaded], timeout: 5)

        XCTAssertEqual(keychain.setCount, 0, "no key, no timestamp")
        XCTAssertEqual(store.data(forKey: debtsKey), payload)

        // The key arrives.
        keychain.setData(realKey, forKey: KeychainManager.encryptionKeyIdentifier)
        tracker.retryUnreadablePayload()
        XCTAssertEqual(tracker.debts.count, DebtFixtures.typicalPortfolio.count + 1, "their debts, and the one added meanwhile")
        XCTAssertEqual(keychain.currentKey, realKey)
        XCTAssertTrue(tracker.canPersist)
    }

    func testFreshDevice_ListArrivesWhileOpen_SavingMakesNoKey() throws {
        let store = MockKeyValueStore()
        let (encryption, keychain) = makeIsolatedEncryption()
        let tracker = DebtTracker([], store: store, encryption: encryption)
        // iCloud delivers the list; its notification has not been handled yet and the key is not here.
        let (payload, _) = try otherDevice()
        store.set(payload, forKey: debtsKey)

        XCTAssertFalse(tracker.canPersist)
        XCTAssertFalse(tracker.save(DebtFixtures.simpleDebt(name: "Added too early")))

        XCTAssertEqual(keychain.setCount, 0)
        XCTAssertEqual(store.data(forKey: debtsKey), payload)
    }

    func testBrandNewUser_FirstSaveMakesTheKey() throws {
        let store = MockKeyValueStore()
        let (encryption, keychain) = makeIsolatedEncryption()
        let tracker = DebtTracker([], store: store, encryption: encryption)
        XCTAssertEqual(keychain.setCount, 0, "opening the app makes no key")

        XCTAssertTrue(tracker.save(DebtFixtures.creditCard))

        XCTAssertNotNil(keychain.currentKey)
        XCTAssertEqual(DebtTracker([], store: store, encryption: encryption).debts.count, 1)
    }

    func testDifferentCurrentKey_KeptCopyStillOpensAndSaves() throws {
        let store = MockKeyValueStore()
        let (encryption, keychain) = makeIsolatedEncryption()
        DebtTracker([], store: store, encryption: encryption).save(DebtFixtures.creditCard)
        let (_, wrongKey) = try otherDevice()
        keychain.setData(wrongKey, forKey: KeychainManager.encryptionKeyIdentifier)

        let relaunched = DebtTracker([], store: store, encryption: EncryptionManager(keychain: keychain))
        XCTAssertEqual(relaunched.debts.map(\.name), [DebtFixtures.creditCard.name])
        XCTAssertTrue(relaunched.save(DebtFixtures.carLoan))
        XCTAssertEqual(DebtTracker([], store: store, encryption: EncryptionManager(keychain: keychain)).debts.count, 2)
    }

    // MARK: - Legacy migration must not lose the plaintext copy

    func testLegacyMigration_KeyUnavailable_KeepsPlaintextCopy() throws {
        let legacy = try PropertyListEncoder().encode(DebtFixtures.typicalPortfolio)
        let store = MockKeyValueStore()
        store.set(legacy, forKey: "EmbrDebts")
        let (encryption, keychain) = makeIsolatedEncryption()
        keychain.failReads = true

        let tracker = DebtTracker([], store: store, encryption: encryption)

        XCTAssertEqual(tracker.debts.count, DebtFixtures.typicalPortfolio.count)
        XCTAssertEqual(store.data(forKey: "EmbrDebts"), legacy, "plaintext is the only copy until encryption succeeds")
        XCTAssertNil(store.data(forKey: debtsKey))
    }

    // MARK: - Payments must not report success when nothing can be stored

    func testApplyPayment_KeyUnavailable_ThrowsAndLeavesBalance() throws {
        let store = MockKeyValueStore()
        let (encryption, keychain) = makeIsolatedEncryption()
        let tracker = DebtTracker([], store: store, encryption: encryption)
        let debt = DebtFixtures.creditCard
        tracker.save(debt)
        keychain.failReads = true

        XCTAssertThrowsError(try PaymentLogic.applyPayment(of: 10, to: debt.id, in: tracker)) {
            XCTAssertEqual($0 as? PaymentError, .storageUnavailable)
        }
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, debt.balance)
    }

    // MARK: - Cloud notification path

    func testCloudNotification_UndecryptablePayload_KeepsCurrentDebts() throws {
        let store = MockKeyValueStore()
        let (encryption, _) = makeIsolatedEncryption()
        let tracker = DebtTracker([], store: store, encryption: encryption)
        tracker.save(DebtFixtures.creditCard)
        tracker.save(DebtFixtures.carLoan)
        let idsBefore = tracker.debts.map(\.id)

        // Another device (different key) pushes a payload we cannot read.
        let foreign = try foreignCiphertext(for: [DebtFixtures.mortgage])
        store.set(foreign, forKey: debtsKey)

        let reloaded = expectation(description: "notification handled")
        DebtTracker.dataDidChangeHandler = { _ in reloaded.fulfill() }
        defer { DebtTracker.dataDidChangeHandler = nil }

        tracker.notificationFromCloud(notification: NSNotification(name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil))
        wait(for: [reloaded], timeout: 5)

        XCTAssertEqual(tracker.debts.map(\.id), idsBefore, "an unreadable cloud payload must not wipe the visible debts")
        XCTAssertEqual(store.data(forKey: debtsKey), foreign, "handling the notification must not rewrite the payload")
    }

    // MARK: - Happy path round trip through the injected encryption

    func testSave_PayloadDecryptsOnlyWithTheTrackersKey() throws {
        let store = MockKeyValueStore()
        let (encryption, _) = makeIsolatedEncryption()
        let tracker = DebtTracker([], store: store, encryption: encryption)
        tracker.save(DebtFixtures.studentLoan)

        let payload = try XCTUnwrap(store.data(forKey: debtsKey))
        XCTAssertNil(try? PropertyListDecoder().decode([Debt].self, from: payload), "payload must not be plaintext")
        let decoded = try encryption.decrypt(payload, as: [Debt].self)
        XCTAssertEqual(decoded.map(\.id), tracker.debts.map(\.id))
        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded.first?.name, DebtFixtures.studentLoan.name)

        let (stranger, _) = makeIsolatedEncryption()
        XCTAssertThrowsError(try stranger.decrypt(payload, as: [Debt].self))

        // A second tracker on the same store + key sees the same data.
        let relaunched = DebtTracker([], store: store, encryption: encryption)
        XCTAssertEqual(relaunched.debts.map(\.id), tracker.debts.map(\.id))
    }
}
