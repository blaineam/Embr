//
//  KeychainManagerTests.swift
//  EmbrTests
//
//  KeychainManager against the REAL simulator keychain (the unit suite runs
//  signed, so the host has its keychain entitlement). Every item uses a
//  unique per-test account so nothing collides with Embr's real key, and
//  tearDown deletes them.
//

import XCTest
@testable import Embr

final class KeychainManagerTests: XCTestCase {

    private let keychain = KeychainManager.shared
    private var accounts: [String] = []

    private func makeAccount() -> String {
        let account = "embr-test-\(UUID().uuidString)"
        accounts.append(account)
        return account
    }

    override func tearDown() {
        accounts.forEach { keychain.delete(forKey: $0) }
        accounts = []
        super.tearDown()
    }

    func testSetThenGet_RoundTripsBytes() {
        let account = makeAccount()
        let payload = Data((0..<32).map { UInt8($0) })

        XCTAssertTrue(keychain.setData(payload, forKey: account))
        XCTAssertEqual(keychain.getData(forKey: account), payload)
    }

    func testSet_OverwritesExistingValue() {
        let account = makeAccount()
        keychain.setData(Data("first".utf8), forKey: account)

        XCTAssertTrue(keychain.setData(Data("second".utf8), forKey: account))
        XCTAssertEqual(keychain.getData(forKey: account), Data("second".utf8))
    }

    func testExists_ReflectsPresence() {
        let account = makeAccount()
        XCTAssertFalse(keychain.exists(forKey: account))

        keychain.setData(Data("x".utf8), forKey: account)
        XCTAssertTrue(keychain.exists(forKey: account))
    }

    func testDelete_RemovesItem() {
        let account = makeAccount()
        keychain.setData(Data("x".utf8), forKey: account)

        XCTAssertTrue(keychain.delete(forKey: account))
        XCTAssertNil(keychain.getData(forKey: account))
        XCTAssertFalse(keychain.exists(forKey: account))
    }

    func testDelete_MissingItem_ReportsSuccess() {
        XCTAssertTrue(keychain.delete(forKey: makeAccount()), "deleting an absent item is not an error")
    }

    func testGet_MissingItem_ReturnsNil() {
        XCTAssertNil(keychain.getData(forKey: makeAccount()))
    }

    func testItems_AreIsolatedByAccount() {
        let a = makeAccount(), b = makeAccount()
        keychain.setData(Data("a".utf8), forKey: a)
        keychain.setData(Data("b".utf8), forKey: b)

        keychain.delete(forKey: a)

        XCTAssertNil(keychain.getData(forKey: a))
        XCTAssertEqual(keychain.getData(forKey: b), Data("b".utf8))
    }

    func testKeysWithPrefix_FindsOnlyMatchingItems() {
        let prefix = "test-kept-\(UUID().uuidString)."
        let other = makeAccount()
        keychain.setData(Data("b".utf8), forKey: prefix + "b")
        keychain.setData(Data("a".utf8), forKey: prefix + "a")
        keychain.setData(Data("c".utf8), forKey: other)
        defer { ["a", "b"].forEach { keychain.delete(forKey: prefix + $0) } }

        XCTAssertEqual(keychain.keys(withPrefix: prefix), [prefix + "a", prefix + "b"])
        XCTAssertEqual(keychain.keys(withPrefix: prefix + "z"), [])
    }

    func testEncryptionManager_WithRealKeychain_KeyPersistsAcrossInstances() throws {
        // A real-keychain integration check of the seam: two managers on the
        // shared KeychainManager see the same key, so data written by one is
        // readable by the other (what the app + widgets + intents rely on).
        let first = EncryptionManager(keychain: keychain)
        let second = EncryptionManager(keychain: keychain)
        let ciphertext = try first.encrypt(Data("shared".utf8))
        XCTAssertEqual(try second.decrypt(ciphertext), Data("shared".utf8))
    }
}
