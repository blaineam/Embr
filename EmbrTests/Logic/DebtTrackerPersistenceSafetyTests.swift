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
        // KNOWN BUG (data loss): DebtTracker.init falls back to `sampleDebts`
        // ([]) when decrypt fails and does not remember that the store holds
        // data it could not read. The next save() — adding one debt on a new
        // device whose iCloud Keychain has not synced the key yet — encrypts
        // the in-memory list under this device's key and overwrites every
        // debt the user has. The fix (refusing to persist, or merging, while
        // an unreadable payload is present) changes save semantics and needs
        // a product decision, so this test documents the bug instead.
        XCTExpectFailure("DebtTracker overwrites undecryptable iCloud ciphertext on the next save (data-loss bug)")

        let store = MockKeyValueStore()
        let original = try foreignCiphertext(for: DebtFixtures.typicalPortfolio)
        store.set(original, forKey: debtsKey)
        let (encryption, _) = makeIsolatedEncryption()

        let tracker = DebtTracker([], store: store, encryption: encryption)
        tracker.save(DebtFixtures.simpleDebt(name: "Added on new device"))

        XCTAssertEqual(store.data(forKey: debtsKey), original,
                       "a device that cannot read the payload must not replace it")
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
