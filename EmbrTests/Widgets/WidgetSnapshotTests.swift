//
//  WidgetSnapshotTests.swift
//  EmbrTests
//
//  Tests for the widget snapshot model, the App Group store (against an
//  ephemeral UserDefaults suite), the timeline builder, and DebtTracker's
//  snapshot refresh.
//

import XCTest
@testable import Embr

final class WidgetSnapshotTests: XCTestCase {

    private let suiteName = "EmbrWidgetSnapshotTests"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func info(
        name: String = "Debt",
        balance: Double = 500,
        starting: Double = 1000,
        dueDay: Int = 15,
        nextPayment: Double? = 100
    ) -> DebtWidgetInfo {
        DebtWidgetInfo(
            id: UUID(),
            name: name,
            balance: balance,
            startingBalance: starting,
            payoffDate: nil,
            nextPaymentAmount: nextPayment,
            dueDay: dueDay
        )
    }

    private func snapshot(debts: [DebtWidgetInfo]) -> WidgetSnapshot {
        WidgetSnapshot(
            generatedAt: Date(),
            totalBalance: debts.reduce(0) { $0 + $1.balance },
            totalStartingBalance: debts.reduce(0) { $0 + $1.startingBalance },
            projectedPayoffDate: nil,
            debts: debts
        )
    }

    // MARK: - DebtWidgetInfo

    func testProgress_HalfPaid() {
        XCTAssertEqual(info(balance: 500, starting: 1000).progress, 0.5, accuracy: 0.0001)
    }

    func testProgress_ZeroStartingBalance() {
        XCTAssertEqual(info(balance: 0, starting: 0).progress, 1)
        XCTAssertEqual(info(balance: 10, starting: 0).progress, 0)
    }

    func testNextDueDate_LaterThisMonth() {
        let now = date(2026, 6, 10)
        let due = info(dueDay: 15).nextDueDate(after: now)
        XCTAssertEqual(due, Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15)))
    }

    func testNextDueDate_DueDayPassed_RollsToNextMonth() {
        let now = date(2026, 6, 20)
        let due = info(dueDay: 15).nextDueDate(after: now)
        XCTAssertEqual(due, Calendar.current.date(from: DateComponents(year: 2026, month: 7, day: 15)))
    }

    func testNextDueDate_DueToday_IsToday() {
        let now = date(2026, 6, 15)
        let due = info(dueDay: 15).nextDueDate(after: now)
        XCTAssertEqual(due, Calendar.current.date(from: DateComponents(year: 2026, month: 6, day: 15)))
    }

    func testNextDueDate_PaidOffDebt_IsNil() {
        XCTAssertNil(info(balance: 0).nextDueDate(after: date(2026, 6, 10)))
    }

    // MARK: - WidgetSnapshot

    func testTotalProgress() {
        let snap = snapshot(debts: [info(balance: 250, starting: 1000), info(balance: 250, starting: 1000)])
        XCTAssertEqual(snap.totalProgress, 0.75, accuracy: 0.0001)
    }

    func testNextPaymentDue_PicksSoonest() {
        let now = date(2026, 6, 10)
        let later = info(name: "Later", dueDay: 25)
        let sooner = info(name: "Sooner", dueDay: 12)
        let snap = snapshot(debts: [later, sooner])

        let next = snap.nextPaymentDue(after: now)
        XCTAssertEqual(next?.debt.name, "Sooner")
    }

    func testNextPaymentDue_IgnoresPaidOffDebts() {
        let now = date(2026, 6, 10)
        let paid = info(name: "Paid", balance: 0, dueDay: 11)
        let active = info(name: "Active", dueDay: 20)
        let snap = snapshot(debts: [paid, active])

        XCTAssertEqual(snap.nextPaymentDue(after: now)?.debt.name, "Active")
    }

    // MARK: - Store round trip

    func testStore_RoundTripsSnapshot() {
        let store = WidgetSnapshotStore(defaults: defaults)
        let snap = snapshot(debts: [info(name: "Card")])

        store.save(snap)
        let loaded = store.load()

        XCTAssertEqual(loaded, snap)
    }

    func testStore_LoadWithoutData_ReturnsNil() {
        XCTAssertNil(WidgetSnapshotStore(defaults: defaults).load())
    }

    // MARK: - Timeline builder

    func testRelevance_DueToday_IsHighest() {
        let now = date(2026, 6, 15)
        let snap = snapshot(debts: [info(dueDay: 15)])
        XCTAssertEqual(WidgetTimelineBuilder.relevanceScore(for: snap, at: now), 100)
    }

    func testRelevance_DueTomorrow() {
        let now = date(2026, 6, 14)
        let snap = snapshot(debts: [info(dueDay: 15)])
        XCTAssertEqual(WidgetTimelineBuilder.relevanceScore(for: snap, at: now), 75)
    }

    func testRelevance_FarFromDueDate_IsNil() {
        let now = date(2026, 6, 1)
        let snap = snapshot(debts: [info(dueDay: 25)])
        XCTAssertNil(WidgetTimelineBuilder.relevanceScore(for: snap, at: now))
    }

    func testRelevance_NoSnapshot_IsNil() {
        XCTAssertNil(WidgetTimelineBuilder.relevanceScore(for: nil, at: Date()))
    }

    func testNextRefreshDate_NoSnapshot_IsNextMidnight() {
        let now = date(2026, 6, 10)
        let refresh = WidgetTimelineBuilder.nextRefreshDate(for: nil, after: now)
        XCTAssertEqual(refresh, Calendar.current.startOfDay(for: now).addingTimeInterval(86400))
    }

    func testNextRefreshDate_NeverInThePast() {
        let now = date(2026, 6, 15) // due today at midnight is already past noon
        let snap = snapshot(debts: [info(dueDay: 15)])
        let refresh = WidgetTimelineBuilder.nextRefreshDate(for: snap, after: now)
        XCTAssertGreaterThan(refresh, now)
    }

    func testTimeline_HasSingleEntryWithSnapshot() {
        let now = date(2026, 6, 10)
        let snap = snapshot(debts: [info(name: "Card")])
        let timeline = WidgetTimelineBuilder.timeline(from: snap, at: now)

        XCTAssertEqual(timeline.entries.count, 1)
        XCTAssertEqual(timeline.entries.first?.snapshot, snap)
        XCTAssertEqual(timeline.entries.first?.date, now)
    }

    // MARK: - DebtTracker integration

    func testTrackerRefresh_WritesSnapshotForWidgets() {
        let store = WidgetSnapshotStore(defaults: defaults)
        let tracker = DebtTracker([], store: MockKeyValueStore(), snapshotStore: store)

        tracker.save(DebtFixtures.simpleDebt(name: "Card", balance: 400.0, monthlyPayment: 100.0, startingBalance: 1000.0))

        let snap = store.load()
        XCTAssertNotNil(snap)
        XCTAssertEqual(snap?.debts.map(\.name), ["Card"])
        XCTAssertEqual(snap?.totalBalance, 400.0)
        XCTAssertEqual(snap?.totalStartingBalance, 1000.0)
        XCTAssertNotNil(snap?.projectedPayoffDate)
    }

    func testTrackerWithoutSnapshotStore_WritesNothing() {
        let tracker = DebtTracker([], store: MockKeyValueStore())
        tracker.save(DebtFixtures.simpleDebt(name: "Card"))
        XCTAssertNil(WidgetSnapshotStore(defaults: defaults).load())
    }
}
