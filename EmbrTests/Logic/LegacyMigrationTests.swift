//
//  LegacyMigrationTests.swift
//  EmbrTests
//
//  Pre-encryption builds stored the debt list as a plaintext property list
//  under "EmbrDebts" — in iCloud KVS, and before that in UserDefaults. On
//  first launch of an encrypting build that data must be carried over,
//  re-saved encrypted, and the plaintext removed. Corrupt legacy data must
//  never crash or be thrown away.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class LegacyMigrationTests: XCTestCase {

    private let legacyKey = "EmbrDebts"
    private let encryptedKey = "EmbrDebtsEncrypted"
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "EmbrTests.LegacyMigration.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func plist(_ debts: [Debt]) throws -> Data {
        try PropertyListEncoder().encode(debts)
    }

    // MARK: - iCloud KVS legacy

    func testCloudLegacy_IsLoadedEncryptedAndRemoved() throws {
        let store = MockKeyValueStore()
        let legacy = DebtFixtures.typicalPortfolio
        store.set(try plist(legacy), forKey: legacyKey)
        let (encryption, _) = makeIsolatedEncryption()

        let tracker = DebtTracker([], store: store, encryption: encryption, defaults: defaults)

        XCTAssertEqual(tracker.debts.map(\.id), legacy.map(\.id))
        XCTAssertNil(store.data(forKey: legacyKey), "plaintext must be removed from iCloud")
        let payload = try XCTUnwrap(store.data(forKey: encryptedKey))
        XCTAssertNil(try? PropertyListDecoder().decode([Debt].self, from: payload), "migrated payload must be encrypted")
        let decrypted = try encryption.decrypt(payload, as: [Debt].self)
        XCTAssertEqual(decrypted.map(\.id), legacy.map(\.id))
        XCTAssertEqual(decrypted.map(\.balance), legacy.map(\.balance))
    }

    func testCloudLegacy_SurvivesRelaunchFromEncryptedCopy() throws {
        let store = MockKeyValueStore()
        let legacy = [DebtFixtures.mortgage]
        store.set(try plist(legacy), forKey: legacyKey)
        let (encryption, _) = makeIsolatedEncryption()
        _ = DebtTracker([], store: store, encryption: encryption, defaults: defaults)

        let relaunched = DebtTracker([], store: store, encryption: encryption, defaults: defaults)

        XCTAssertEqual(relaunched.debts.map(\.id), legacy.map(\.id))
    }

    // MARK: - UserDefaults legacy

    func testUserDefaultsLegacy_IsMigratedToCloudEncryptedAndRemoved() throws {
        let store = MockKeyValueStore()
        let legacy = [DebtFixtures.creditCard, DebtFixtures.studentLoan]
        defaults.set(try plist(legacy), forKey: legacyKey)
        let (encryption, _) = makeIsolatedEncryption()

        let tracker = DebtTracker([], store: store, encryption: encryption, defaults: defaults)

        XCTAssertEqual(tracker.debts.map(\.id), legacy.map(\.id))
        XCTAssertNil(defaults.data(forKey: legacyKey), "plaintext must be removed from UserDefaults")
        let payload = try XCTUnwrap(store.data(forKey: encryptedKey))
        XCTAssertEqual(try encryption.decrypt(payload, as: [Debt].self).map(\.name), legacy.map(\.name))
    }

    func testCloudLegacy_TakesPrecedenceOverUserDefaultsLegacy() throws {
        let store = MockKeyValueStore()
        let cloud = [DebtFixtures.carLoan]
        store.set(try plist(cloud), forKey: legacyKey)
        defaults.set(try plist([DebtFixtures.mortgage]), forKey: legacyKey)
        let (encryption, _) = makeIsolatedEncryption()

        let tracker = DebtTracker([], store: store, encryption: encryption, defaults: defaults)

        XCTAssertEqual(tracker.debts.map(\.id), cloud.map(\.id))
    }

    // MARK: - Precedence

    func testEncryptedPayload_TakesPrecedenceOverLegacy() throws {
        let store = MockKeyValueStore()
        let (encryption, _) = makeIsolatedEncryption()
        let current = [DebtFixtures.highInterestDebt]
        store.set(try encryption.encrypt(current), forKey: encryptedKey)
        let stale = try plist([DebtFixtures.mortgage, DebtFixtures.carLoan])
        store.set(stale, forKey: legacyKey)

        let tracker = DebtTracker([], store: store, encryption: encryption, defaults: defaults)

        XCTAssertEqual(tracker.debts.map(\.id), current.map(\.id))
        XCTAssertEqual(store.data(forKey: legacyKey), stale, "no migration runs when an encrypted payload exists")
    }

    // MARK: - Corrupt legacy data

    func testCorruptCloudLegacy_DoesNotCrashAndIsKept() throws {
        let store = MockKeyValueStore()
        let garbage = Data("definitely not a plist".utf8)
        store.set(garbage, forKey: legacyKey)
        let (encryption, _) = makeIsolatedEncryption()

        let tracker = DebtTracker([], store: store, encryption: encryption, defaults: defaults)

        XCTAssertTrue(tracker.debts.isEmpty)
        XCTAssertEqual(store.data(forKey: legacyKey), garbage, "unreadable legacy data must not be deleted")
        XCTAssertNil(store.data(forKey: encryptedKey), "nothing must be written over it")
    }

    func testCorruptUserDefaultsLegacy_DoesNotCrashAndIsKept() throws {
        let store = MockKeyValueStore()
        let garbage = Data([0xDE, 0xAD, 0xBE, 0xEF])
        defaults.set(garbage, forKey: legacyKey)
        let (encryption, _) = makeIsolatedEncryption()

        let tracker = DebtTracker([], store: store, encryption: encryption, defaults: defaults)

        XCTAssertTrue(tracker.debts.isEmpty)
        XCTAssertEqual(defaults.data(forKey: legacyKey), garbage)
        XCTAssertNil(store.data(forKey: encryptedKey))
    }

    // MARK: - Legacy data arriving via iCloud on another device

    func testCloudNotification_LegacyPayload_IsMigrated() throws {
        let store = MockKeyValueStore()
        let (encryption, _) = makeIsolatedEncryption()
        let tracker = DebtTracker([], store: store, encryption: encryption, defaults: defaults)
        let legacy = [DebtFixtures.zeroInterestDebt]
        store.set(try plist(legacy), forKey: legacyKey)

        let handled = expectation(description: "cloud change handled")
        // migrateToEncrypted fires the handler once, then notificationFromCloud fires it again.
        handled.expectedFulfillmentCount = 2
        DebtTracker.dataDidChangeHandler = { _ in handled.fulfill() }
        defer { DebtTracker.dataDidChangeHandler = nil }

        tracker.notificationFromCloud(notification: NSNotification(name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil))
        wait(for: [handled], timeout: 5)

        XCTAssertEqual(tracker.debts.map(\.id), legacy.map(\.id))
        XCTAssertNil(store.data(forKey: legacyKey))
        let payload = try XCTUnwrap(store.data(forKey: encryptedKey))
        XCTAssertEqual(try encryption.decrypt(payload, as: [Debt].self).map(\.id), legacy.map(\.id))
    }
}
