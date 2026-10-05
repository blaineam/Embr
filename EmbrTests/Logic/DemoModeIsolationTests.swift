//
//  DemoModeIsolationTests.swift
//  EmbrTests
//
//  Screenshot/demo mode must never read or write the user's real data: the
//  demo debts ARE the data, nothing is loaded, nothing is synced, the
//  keychain is never touched while loading, and no iCloud KVS observer can
//  later replace the fictional debts with real ones.
//

import XCTest
@testable import Embr

final class DemoModeIsolationTests: XCTestCase {

    private let demoDebts = [DebtFixtures.creditCard, DebtFixtures.carLoan]

    func testDemoInit_NeverReadsPayloadOrSynchronizes() throws {
        let spy = SpyKeyValueStore()
        // A real payload is sitting in the store; demo mode must ignore it.
        let (encryption, keychain) = makeIsolatedEncryption()
        spy.set(try encryption.encrypt([DebtFixtures.mortgage]), forKey: "EmbrDebtsEncrypted")
        spy.set(try PropertyListEncoder().encode([DebtFixtures.studentLoan]), forKey: "EmbrDebts")
        let keychainOpsBefore = keychain.operationCount
        spy.reset(keepingData: true)

        let tracker = DebtTracker(demoDebts, store: spy, demoMode: true, encryption: encryption)

        XCTAssertEqual(tracker.debts.map(\.id), demoDebts.map(\.id), "demo debts are the data")
        XCTAssertEqual(spy.dataReads, 0, "demo mode must not read the debt payload")
        XCTAssertEqual(spy.synchronizeCallCount, 0, "demo mode must not synchronize iCloud")
        XCTAssertEqual(spy.totalWrites, 0, "demo mode init must not write")
        XCTAssertEqual(keychain.operationCount, keychainOpsBefore, "demo mode init must not touch the keychain")
    }

    func testNormalInit_DoesReadPayload_ControlForDemoTest() {
        // Control: proves the spy counts what the demo test claims is zero.
        let spy = SpyKeyValueStore()
        let (encryption, _) = makeIsolatedEncryption()
        _ = DebtTracker([], store: spy, encryption: encryption)
        XCTAssertGreaterThan(spy.dataReads, 0)
        XCTAssertGreaterThan(spy.synchronizeCallCount, 0)
    }

    func testDemoTracker_IgnoresCloudNotifications() {
        let tracker = DebtTracker(demoDebts, store: SpyKeyValueStore(), demoMode: true, encryption: makeIsolatedEncryption().0)
        let ids = tracker.debts.map(\.id)

        NotificationCenter.default.post(name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil)
        let drained = expectation(description: "main queue drained")
        DispatchQueue.main.async { drained.fulfill() }
        wait(for: [drained], timeout: 5)

        XCTAssertEqual(tracker.debts.map(\.id), ids)
    }

    func testDemoSave_StaysInInjectedStore_NeverReachesRealKVS() {
        let real = NSUbiquitousKeyValueStore.default
        let realPayloadBefore = real.data(forKey: "EmbrDebtsEncrypted")
        let realLegacyBefore = real.data(forKey: "EmbrDebts")
        let spy = SpyKeyValueStore()
        let tracker = DebtTracker(demoDebts, store: spy, demoMode: true, encryption: makeIsolatedEncryption().0)

        var edited = tracker.debts[0]
        edited.balance = 1
        tracker.save(edited)
        tracker.updateExtraPayment(99)

        XCTAssertEqual(real.data(forKey: "EmbrDebtsEncrypted"), realPayloadBefore)
        XCTAssertEqual(real.data(forKey: "EmbrDebts"), realLegacyBefore)
        XCTAssertNotEqual(real.double(forKey: "EmbrMonthlyExtraPayment"), 99, "demo extra payment must stay in memory")
        XCTAssertGreaterThan(spy.dataWrites, 0, "demo writes land in the in-memory store")
    }

    func testAppScreenshotDemoTracker_HasFictionalDebtsAndIsDemo() {
        let tracker = AppScreenshotMode.makeDemoTracker()

        XCTAssertEqual(tracker.debts.map(\.name), ["Chase Visa", "Auto Loan", "Student Loan"])
        XCTAssertTrue(tracker.debts.allSatisfy { $0.balance > 0 && $0.balance < $0.startingBalance },
                      "demo debts are mid-payoff for the progress views")
    }

    func testUnitTestHost_IsNotInScreenshotOrUITestMode() {
        XCTAssertFalse(AppScreenshotMode.isActive)
        XCTAssertNil(AppScreenshotMode.scene)
        XCTAssertFalse(TestingConfiguration.isUITesting)
    }
}
