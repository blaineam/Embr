//
//  FreePlanTests.swift
//  EmbrTests
//
//  The free plan's two limits, and the promise around them: a debt that is
//  already in Embr is never blocked, hidden or locked, whatever the plan.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class FreePlanTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let limit = 30_000.0

    private func debt(_ balance: Double, addedHoursAgo hours: Double? = nil) -> Debt {
        var debt = Debt(name: "Debt", balance: balance, monthlyPayment: 100, startingBalance: balance)
        debt.addedAt = hours.map { now.addingTimeInterval(-$0 * 3600) }
        return debt
    }

    private func reason(_ debt: Debt, among debts: [Debt], access: PlusAccess = .free) -> FreePlan.Reason? {
        FreePlan.reason(toBlock: debt, among: debts, access: access, limit: limit, now: now)
    }

    // MARK: Adding

    func testTwoDebtsUnderTheLimitAreFree() {
        XCTAssertNil(reason(debt(10_000), among: []))
        XCTAssertNil(reason(debt(19_999.99), among: [debt(10_000)]))
    }

    func testAThirdDebtNeedsPlus() {
        XCTAssertEqual(reason(debt(1), among: [debt(100), debt(200)]), .debtCount)
    }

    func testTheTotalHasToStayBelowTheLimit() {
        XCTAssertEqual(reason(debt(30_000), among: []), .totalOwed, "30,000 is not below 30,000")
        XCTAssertNil(reason(debt(29_999.99), among: []))
        XCTAssertEqual(reason(debt(20_000), among: [debt(10_000)]), .totalOwed)
    }

    func testPaidOffDebtsTakeNoRoom() {
        let debts = [debt(5_000), debt(0), debt(0.005), debt(0)]
        XCTAssertNil(reason(debt(100), among: debts))
        XCTAssertEqual(FreePlan.debtsLeft(debts), 1)
        XCTAssertNil(reason(debt(0), among: [debt(100), debt(200)]), "a paid-off debt can always be kept")
    }

    func testPlusAndNotYetKnownHaveNoLimits() {
        for access in [PlusAccess.plus, .unknown] {
            XCTAssertNil(reason(debt(500_000), among: [debt(1), debt(2), debt(3)], access: access))
            XCTAssertNil(FreePlan.reasonToBlockAdding(to: [debt(90_000), debt(2), debt(3)], access: access, limit: limit))
        }
    }

    func testAddButtonAsksBeforeTheFormOpens() {
        XCTAssertNil(FreePlan.reasonToBlockAdding(to: [], access: .free, limit: limit))
        XCTAssertNil(FreePlan.reasonToBlockAdding(to: [debt(100)], access: .free, limit: limit))
        XCTAssertEqual(FreePlan.reasonToBlockAdding(to: [debt(100), debt(1)], access: .free, limit: limit), .debtCount)
        XCTAssertEqual(FreePlan.reasonToBlockAdding(to: [debt(31_000)], access: .free, limit: limit), .totalOwed)
        XCTAssertNil(FreePlan.reasonToBlockAdding(to: [debt(31_000)], access: .free, limit: nil))
    }

    // MARK: What is already there

    func testDebtsAlreadyInEmbrAlwaysSave() {
        // Five debts well past the limit, as after a plan ends.
        let debts = (0..<5).map { _ in debt(20_000, addedHoursAgo: 24 * 90) }
        for existing in debts {
            var raised = existing
            raised.balance = 26_000
            XCTAssertNil(reason(raised, among: debts), "interest or new spending")
            raised.balance = 10
            XCTAssertNil(reason(raised, among: debts), "a payment")
        }
        // Debts from before 1.6.0 carry no date and count as old.
        var old = debt(29_000)
        old.balance = 31_000
        XCTAssertNil(reason(old, among: [debt(29_000)].map { var d = $0; d.id = old.id; return d }))
    }

    func testAPaidOffCardCanBeUsedAgain() {
        let card = debt(0, addedHoursAgo: 24 * 30)
        var used = card
        used.balance = 400
        XCTAssertNil(reason(used, among: [debt(100), debt(200), card]))
    }

    func testRaisingAJustAddedDebtCountsAsAddingIt() {
        let fresh = debt(1, addedHoursAgo: 2)
        var raised = fresh
        raised.balance = 45_000
        XCTAssertEqual(reason(raised, among: [fresh]), .totalOwed)
        raised.balance = 25_000
        XCTAssertNil(reason(raised, among: [fresh]))

        let placeholder = debt(0, addedHoursAgo: 2)
        raised = placeholder
        raised.balance = 50
        XCTAssertEqual(reason(raised, among: [debt(100), debt(200), placeholder]), .debtCount)

        let dayOld = debt(1, addedHoursAgo: 24)
        raised = dayOld
        raised.balance = 45_000
        XCTAssertNil(reason(raised, among: [dayOld]), "after a day it is simply theirs")
    }

    func testLoweringAJustAddedDebtAlwaysSaves() {
        let first = debt(40_000, addedHoursAgo: 1)
        var lowered = first
        lowered.balance = 35_000
        XCTAssertNil(reason(lowered, among: [first]))
    }

    // MARK: Currency

    func testTheLimitFollowsTheCurrency() {
        XCTAssertEqual(FreePlan.totalLimit(currencyCode: "USD"), 30_000)
        XCTAssertEqual(FreePlan.totalLimit(currencyCode: "usd"), 30_000)
        XCTAssertGreaterThan(FreePlan.totalLimit(currencyCode: "JPY") ?? 0, 3_000_000)
        XCTAssertGreaterThan(FreePlan.totalLimit(currencyCode: "KRW") ?? 0, 30_000_000)
        XCTAssertNil(FreePlan.totalLimit(currencyCode: "XTS"))
        XCTAssertNil(FreePlan.totalLimit(currencyCode: nil))
    }

    func testTheLimitReadsAsWholeMoney() {
        XCTAssertEqual(FreePlan.totalLimitText(locale: Locale(identifier: "en_US")), "$30,000")
        XCTAssertNil(FreePlan.totalLimitText(locale: Locale(identifier: "en")))
    }

    // MARK: The kept answer

    func testAnswersAreKeptAndUnknownIsNot() {
        let (defaults, cloud) = (freshDefaults(), MockKeyValueStore())
        XCTAssertEqual(PlusRecord.last(in: defaults), .unknown)
        PlusRecord.keep(.unknown, defaults: defaults, cloud: cloud)
        XCTAssertEqual(PlusRecord.last(in: defaults), .unknown)
        PlusRecord.keep(.plus, defaults: defaults, cloud: cloud)
        XCTAssertEqual(PlusRecord.last(in: defaults), .plus)
        XCTAssertEqual(PlusRecord.last(in: cloud), .plus)
        PlusRecord.keep(.free, defaults: defaults, cloud: cloud)
        XCTAssertEqual(PlusRecord.last(in: cloud), .free, "a device takes back its own yes")
    }

    func testAnotherDevicesNoDoesNotLockTheWatch() {
        let cloud = MockKeyValueStore()
        PlusRecord.keep(.plus, defaults: freshDefaults(), cloud: cloud)
        PlusRecord.keep(.free, defaults: freshDefaults(), cloud: cloud)
        XCTAssertEqual(PlusRecord.last(in: cloud), .plus)
    }

    private func freshDefaults() -> UserDefaults {
        let name = "FreePlanTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        return defaults
    }
}

/// The same rules through the tracker, with scheduled payments and payoffs.
final class PlusTrackerTests: XCTestCase {

    private var calendar = Calendar(identifier: .gregorian)
    private var defaults: UserDefaults!
    private let suite = "PlusTrackerTests"

    override func setUp() {
        super.setUp()
        calendar.timeZone = TimeZone(identifier: "UTC")!
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func makeTracker(_ access: PlusAccess, store: KeyValueStoreProtocol = MockKeyValueStore()) -> DebtTracker {
        DebtTracker([], store: store, encryption: makeIsolatedEncryption().0, defaults: defaults, access: access)
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    private func scheduled(since anchor: Date) -> Debt {
        var debt = Debt(name: "Card", balance: 1000, monthlyPayment: 100, startingBalance: 1000, dueDate: 15)
        debt.autoApplyPayments = true
        debt.lastAutoAppliedDate = anchor
        return debt
    }

    func testTestDoublesStartOpen() {
        let tracker = DebtTracker([], store: MockKeyValueStore(), encryption: makeIsolatedEncryption().0, defaults: defaults)
        XCTAssertEqual(tracker.access, .unknown)
    }

    func testNewDebtsRememberWhenTheyWereAdded() {
        let tracker = makeTracker(.free)
        let debt = Debt(name: "Card", balance: 100, startingBalance: 100)
        tracker.save(debt)
        let added = tracker.getDebt(debt.id)?.addedAt
        XCTAssertNotNil(added)
        var changed = tracker.getDebt(debt.id)!
        changed.balance = 90
        tracker.save(changed)
        XCTAssertEqual(tracker.getDebt(debt.id)?.addedAt, added)
    }

    func testOldDebtsStillLoadWithoutADate() throws {
        let data = try PropertyListEncoder().encode(Debt(name: "Card", balance: 5))
        XCTAssertNil(try PropertyListDecoder().decode(Debt.self, from: data).addedAt)
    }

    func testAPlanEndingKeepsEveryDebtAndEveryEdit() {
        let tracker = makeTracker(.plus)
        let debts = (1...6).map { Debt(name: "Debt \($0)", balance: 9_000, monthlyPayment: 100, startingBalance: 9_000) }
        debts.forEach { tracker.save($0) }
        tracker.apply(access: .free)

        XCTAssertEqual(tracker.getDebts().count, 6)
        XCTAssertNotNil(tracker.freePlanReasonToBlockAdding)
        for debt in debts {
            var paid = tracker.getDebt(debt.id)!
            paid.balance = 8_000
            XCTAssertNil(tracker.freePlanReason(toBlock: paid))
            tracker.save(paid)
            XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 8_000)
        }
        XCTAssertNoThrow(try PaymentLogic.applyPayment(of: 50, to: debts[5].id, in: tracker))
        tracker.delete(debts[0])
        XCTAssertEqual(tracker.getDebts().count, 5)
    }

    func testScheduledPaymentsWaitWithoutPlusAndCatchUpWithIt() {
        let tracker = makeTracker(.free)
        let debt = scheduled(since: date(2026, 7, 15))
        tracker.debts = [debt]
        XCTAssertEqual(tracker.processAutoPayments(now: date(2026, 10, 20), calendar: calendar), 0)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 1000)
        XCTAssertEqual(tracker.getDebt(debt.id)?.autoApplyPayments, true, "the setting stays")

        tracker.apply(access: .plus)
        XCTAssertLessThanOrEqual(tracker.getDebt(debt.id)!.balance, 700, "it caught up by itself")
    }

    func testABalanceUpdatedMeanwhileIsNotPaidDownTwice() {
        let tracker = makeTracker(.free)
        let debt = scheduled(since: date(2026, 1, 15))
        tracker.debts = [debt]
        var updated = debt
        updated.balance = 640
        tracker.save(updated)
        tracker.apply(access: .plus)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 640)
    }

    func testPayoffIsQuietWithoutPlus() {
        let tracker = makeTracker(.free)
        let card = Debt(name: "Visa", balance: 10, startingBalance: 100)
        let loan = Debt(name: "Loan", balance: 10, startingBalance: 100)
        tracker.debts = [card, loan]
        XCTAssertNoThrow(try PaymentLogic.applyPayment(of: 10, to: card.id, in: tracker))
        XCTAssertFalse(tracker.showCelebration)
        XCTAssertEqual(tracker.payoffNote?.debtName, "Visa")
        XCTAssertEqual(tracker.payoffNote?.isDebtFree, false)
        XCTAssertNoThrow(try PaymentLogic.applyPayment(of: 10, to: loan.id, in: tracker))
        XCTAssertEqual(tracker.payoffNote?.isDebtFree, true)
    }

    func testChoosingPlusBringsTheCelebration() {
        let tracker = makeTracker(.free)
        let card = Debt(name: "Visa", balance: 10, startingBalance: 100)
        tracker.debts = [card]
        XCTAssertNoThrow(try PaymentLogic.applyPayment(of: 10, to: card.id, in: tracker))
        tracker.apply(access: .plus)
        XCTAssertNil(tracker.payoffNote)
        XCTAssertTrue(tracker.showCelebration)
        XCTAssertTrue(tracker.celebrationMessage?.contains("Debt Free") == true)
    }

    func testAnUnknownAnswerChangesNothing() {
        let store = MockKeyValueStore()
        let tracker = makeTracker(.plus, store: store)
        tracker.apply(access: .unknown)
        XCTAssertEqual(tracker.access, .plus)
        XCTAssertNil(store.string(forKey: PlusRecord.key))
        tracker.apply(access: .free)
        XCTAssertEqual(store.string(forKey: PlusRecord.key), "free")
    }
}
