//
//  WatchAppWiringTests.swift
//  EmbrWatchTests
//
//  watchOS-native guards for how the watch app is wired. These run on the
//  watchOS simulator inside the EmbrWatch host, so they exercise the watch
//  build of Shared/ (not the iOS one).
//

import XCTest
@testable import EmbrWatch

final class WatchAppWiringTests: XCTestCase {

    func testNormalLaunch_UsesSharedTrackerWithSnapshotStore() {
        // Build 7 regression: the watch app built a bare DebtTracker(), whose
        // snapshotStore is nil, so the complications never got a snapshot.
        XCTAssertFalse(WatchScreenshotMode.isActive, "the test host is not a screenshot run")

        let tracker = WatchScreenshotMode.launchTracker()

        XCTAssertTrue(tracker === DebtTracker.shared, "normal runs must use DebtTracker.shared")
        XCTAssertNotNil(tracker.snapshotStore, "the watch tracker must publish complication snapshots")
    }

    func testDemoTracker_IsInMemoryWithoutSnapshotStore() {
        let demo = WatchScreenshotMode.makeDemoTracker()

        XCTAssertFalse(demo === DebtTracker.shared)
        XCTAssertNil(demo.snapshotStore, "screenshot runs must never overwrite the real complication data")
        XCTAssertEqual(demo.debts.map(\.name), ["Chase Visa", "Auto Loan", "Student Loan"])
    }

    func testSharedTrackerSnapshot_RoundTripsThroughAppGroupStore() throws {
        // The watch writes the snapshot the EmbrWatchWidgets complications read.
        let suite = "EmbrWatchTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = WidgetSnapshotStore(defaults: defaults)
        let reload = DebtTracker.widgetReloadHandler
        var reloads = 0
        DebtTracker.widgetReloadHandler = { reloads += 1 }
        defer { DebtTracker.widgetReloadHandler = reload }

        let tracker = DebtTracker([], store: MockKeyValueStore(), snapshotStore: store,
                                  encryption: makeIsolatedEncryption().0)
        tracker.save(DebtFixtures.simpleDebt(name: "Wrist", balance: 420, startingBalance: 1000))

        let snapshot = try XCTUnwrap(store.load())
        XCTAssertEqual(snapshot.debts.map(\.name), ["Wrist"])
        XCTAssertEqual(snapshot.totalBalance, 420, accuracy: 0.001)
        XCTAssertGreaterThan(reloads, 0)
    }

    func testIntOverflowSafe_NeverPaysOffDateOnWatchArchitecture() {
        // calculatePayOffDate's "never pays off" branch once overflowed Int on
        // arm64_32. A debt whose payment never covers interest takes that path.
        let tracker = DebtTracker([], store: MockKeyValueStore(), encryption: makeIsolatedEncryption().0)
        tracker.save(Debt(name: "Underwater", balance: 10_000, interestRate: 30, monthlyPayment: 10,
                          startingBalance: 10_000, dueDate: 1))

        let date = tracker.calculatePayOffDate(tracker.debts[0])

        let years = (date?.timeIntervalSinceNow ?? 0) / (365 * 24 * 3600)
        XCTAssertGreaterThan(years, 40, "an underwater debt is projected as effectively never paid off")
    }
}
