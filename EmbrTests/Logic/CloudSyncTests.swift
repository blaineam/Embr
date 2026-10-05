//
//  CloudSyncTests.swift
//  EmbrTests
//
//  iCloud KVS sync: when another device changes the store, the
//  didChangeExternally handler must pull debts, the extra payment and its
//  schedule, refresh the widget snapshot and tell observers (Spotlight).
//  Driven by calling notificationFromCloud directly on a mock store that a
//  "second device" (a second tracker sharing the store + key) mutates.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class CloudSyncTests: XCTestCase {

    private var store: MockKeyValueStore!
    private var encryption: EncryptionManager!
    private var snapshotSuite: String!

    override func setUp() {
        super.setUp()
        store = MockKeyValueStore()
        (encryption, _) = makeIsolatedEncryption()
        snapshotSuite = "EmbrTests.CloudSync.\(UUID().uuidString)"
    }

    override func tearDown() {
        DebtTracker.dataDidChangeHandler = nil
        UserDefaults().removePersistentDomain(forName: snapshotSuite)
        store = nil
        encryption = nil
        super.tearDown()
    }

    private func deliverCloudChange(to tracker: DebtTracker, expectedHandlerCalls: Int = 1) -> [[Debt]] {
        var received: [[Debt]] = []
        let handled = expectation(description: "cloud change handled")
        handled.expectedFulfillmentCount = expectedHandlerCalls
        DebtTracker.dataDidChangeHandler = { debts in
            received.append(debts)
            handled.fulfill()
        }
        tracker.notificationFromCloud(notification: NSNotification(name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil))
        wait(for: [handled], timeout: 5)
        DebtTracker.dataDidChangeHandler = nil
        return received
    }

    func testCloudChange_PullsDebtsFromSecondDevice() {
        let phone = DebtTracker([], store: store, encryption: encryption)
        phone.save(DebtFixtures.creditCard)

        let ipad = DebtTracker([], store: store, encryption: encryption)
        ipad.save(DebtFixtures.carLoan)
        var paid = ipad.debts[0]
        paid.balance = 1.23
        ipad.save(paid)

        XCTAssertEqual(phone.debts.count, 1, "precondition: phone is stale")
        let received = deliverCloudChange(to: phone)

        XCTAssertEqual(phone.debts.map(\.id), ipad.debts.map(\.id))
        XCTAssertEqual(phone.debts.first?.balance, 1.23)
        XCTAssertEqual(received.last?.map(\.id), ipad.debts.map(\.id), "Spotlight hook gets the new list")
    }

    func testCloudChange_PullsExtraPaymentAndSchedule() {
        let phone = DebtTracker([], store: store, encryption: encryption)
        XCTAssertEqual(phone.extraPayment, 0)

        store.set(275.5, forKey: "EmbrMonthlyExtraPayment")
        store.set(ExtraPaymentSchedule.quarterly.rawValue, forKey: "EmbrExtraPaymentSchedule")
        _ = deliverCloudChange(to: phone)

        XCTAssertEqual(phone.extraPayment, 275.5)
        XCTAssertEqual(phone.extraPaymentSchedule, .quarterly)
    }

    func testCloudChange_UnknownSchedule_FallsBackToMonthly() {
        store.set(ExtraPaymentSchedule.annually.rawValue, forKey: "EmbrExtraPaymentSchedule")
        let phone = DebtTracker([], store: store, encryption: encryption)
        XCTAssertEqual(phone.extraPaymentSchedule, .annually)

        store.set("Fortnightly-from-the-future", forKey: "EmbrExtraPaymentSchedule")
        _ = deliverCloudChange(to: phone)

        XCTAssertEqual(phone.extraPaymentSchedule, .monthly)
    }

    func testInit_UnknownStoredSchedule_FallsBackToMonthly() {
        store.set("weekly", forKey: "EmbrExtraPaymentSchedule")
        XCTAssertEqual(DebtTracker([], store: store, encryption: encryption).extraPaymentSchedule, .monthly)
    }

    func testCloudChange_RefreshesWidgetSnapshot() throws {
        let snapshots = WidgetSnapshotStore(defaults: UserDefaults(suiteName: snapshotSuite)!)
        let phone = DebtTracker([], store: store, snapshotStore: snapshots, encryption: encryption)
        var reloads = 0
        let originalReload = DebtTracker.widgetReloadHandler
        DebtTracker.widgetReloadHandler = { reloads += 1 }
        defer { DebtTracker.widgetReloadHandler = originalReload }

        let other = DebtTracker([], store: store, encryption: encryption)
        other.save(DebtFixtures.simpleDebt(name: "Synced", balance: 640, startingBalance: 1000))
        let reloadsBefore = reloads

        _ = deliverCloudChange(to: phone)

        let snapshot = try XCTUnwrap(snapshots.load())
        XCTAssertEqual(snapshot.totalBalance, 640, accuracy: 0.001)
        XCTAssertEqual(snapshot.debts.map(\.name), ["Synced"])
        XCTAssertEqual(reloads, reloadsBefore + 1, "WidgetKit is asked to reload once per cloud change")
    }

    func testCloudChange_EmptyStore_KeepsCurrentDebts() {
        let phone = DebtTracker([DebtFixtures.creditCard], store: store, encryption: encryption)
        let ids = phone.debts.map(\.id)

        _ = deliverCloudChange(to: phone)

        XCTAssertEqual(phone.debts.map(\.id), ids)
    }

    func testInjectedStore_DoesNotObserveRealKVSNotifications() {
        let phone = DebtTracker([], store: store, encryption: encryption)
        phone.save(DebtFixtures.creditCard)
        let other = DebtTracker([], store: store, encryption: encryption)
        other.save(DebtFixtures.carLoan)

        // (The host app's own DebtTracker.shared does observe this
        // notification; only the injected tracker's state is asserted.)
        NotificationCenter.default.post(name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil)

        // notificationFromCloud hops to the main queue; drain it before asserting.
        let drained = expectation(description: "main queue drained")
        DispatchQueue.main.async { drained.fulfill() }
        wait(for: [drained], timeout: 5)

        XCTAssertEqual(phone.debts.count, 1, "a tracker on an injected store must not register the KVS observer")
    }
}
