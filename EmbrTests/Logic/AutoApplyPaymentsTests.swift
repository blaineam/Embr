//
//  AutoApplyPaymentsTests.swift
//  EmbrTests
//
//  Opt-in per-debt auto-apply: lapsed due dates are replayed onto the balance
//  (several months if needed), manual balance corrections re-anchor so nothing
//  is double-applied, and debts that didn't opt in are never touched.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch
#else
@testable import Embr
#endif

final class AutoApplyPaymentsTests: XCTestCase {

    private var tracker: DebtTracker!
    private var calendar = Calendar(identifier: .gregorian)

    override func setUp() {
        super.setUp()
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let (encryption, _) = makeIsolatedEncryption()
        tracker = DebtTracker([], store: MockKeyValueStore(), encryption: encryption)
    }

    override func tearDown() {
        tracker = nil
        super.tearDown()
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    private func makeDebt(auto: Bool, balance: Double = 1000, rate: Double = 0, payment: Double = 100, due: Int = 15) -> Debt {
        var debt = Debt(name: "Card", balance: balance, interestRate: rate, monthlyPayment: payment, startingBalance: balance, dueDate: due)
        debt.autoApplyPayments = auto
        return debt
    }

    func testDefaultsOff() {
        XCTAssertFalse(Debt().autoApplyPayments)
        XCTAssertNil(Debt().lastAutoAppliedDate)
    }

    func testOptedOutDebtIsNeverTouched() {
        let debt = makeDebt(auto: false)
        tracker.save(debt)
        XCTAssertEqual(tracker.processAutoPayments(now: date(2030, 1, 20), calendar: calendar), 0)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 1000)
    }

    func testEnablingDoesNotReplayThePast() {
        var debt = makeDebt(auto: true)
        debt.lastAutoAppliedDate = nil
        tracker.save(debt)
        XCTAssertNotNil(tracker.getDebt(debt.id)?.lastAutoAppliedDate)
        XCTAssertEqual(tracker.processAutoPayments(), 0)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 1000)
    }

    func testAppliesEachLapsedMonth() {
        var debt = makeDebt(auto: true)
        debt.lastAutoAppliedDate = date(2026, 7, 15)
        tracker.debts = [debt]
        // Aug 15, Sep 15, Oct 15 have lapsed by Oct 20.
        XCTAssertEqual(tracker.processAutoPayments(now: date(2026, 10, 20), calendar: calendar), 3)
        let result = tracker.getDebt(debt.id)!
        XCTAssertEqual(result.balance, 700, accuracy: 0.001)
        XCTAssertEqual(result.lastAutoAppliedDate, date(2026, 10, 15))
    }

    func testIsIdempotent() {
        var debt = makeDebt(auto: true)
        debt.lastAutoAppliedDate = date(2026, 9, 15)
        tracker.debts = [debt]
        let now = date(2026, 10, 20)
        XCTAssertEqual(tracker.processAutoPayments(now: now, calendar: calendar), 1)
        XCTAssertEqual(tracker.processAutoPayments(now: now, calendar: calendar), 0)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance ?? 0, 900, accuracy: 0.001)
    }

    func testNotDueYetAppliesNothing() {
        var debt = makeDebt(auto: true)
        debt.lastAutoAppliedDate = date(2026, 10, 15)
        tracker.debts = [debt]
        XCTAssertEqual(tracker.processAutoPayments(now: date(2026, 11, 14), calendar: calendar), 0)
    }

    func testAccruesInterestAndClampsAtZero() {
        var debt = makeDebt(auto: true, balance: 150, rate: 12, payment: 100)
        debt.lastAutoAppliedDate = date(2026, 7, 15)
        tracker.debts = [debt]
        // Month 1: 150 + 1.50 - 100 = 51.50. Month 2: 51.50 + 0.52 - 100 -> 0.
        XCTAssertEqual(tracker.processAutoPayments(now: date(2026, 10, 20), calendar: calendar), 2)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 0)
        XCTAssertEqual(tracker.processAutoPayments(now: date(2026, 12, 20), calendar: calendar), 0)
    }

    func testManualBalanceCorrectionReanchorsSoNothingIsDoubleApplied() {
        var debt = makeDebt(auto: true)
        debt.lastAutoAppliedDate = date(2020, 1, 15)
        tracker.debts = [debt]
        // User corrects the balance today: the lapsed dates are already in it.
        var corrected = tracker.getDebt(debt.id)!
        corrected.balance = 640
        tracker.save(corrected)
        XCTAssertEqual(tracker.processAutoPayments(), 0)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 640)
        XCTAssertNotEqual(tracker.getDebt(debt.id)?.lastAutoAppliedDate, date(2020, 1, 15))
    }

    func testTurningOffClearsAnchorAndStopsApplying() {
        var debt = makeDebt(auto: true)
        debt.lastAutoAppliedDate = date(2026, 7, 15)
        tracker.debts = [debt]
        var off = tracker.getDebt(debt.id)!
        off.autoApplyPayments = false
        tracker.save(off)
        XCTAssertNil(tracker.getDebt(debt.id)?.lastAutoAppliedDate)
        XCTAssertEqual(tracker.processAutoPayments(now: date(2030, 1, 20), calendar: calendar), 0)
    }

    func testOldSavedDebtsDecodeWithFeatureOff() throws {
        let legacy = Debt(name: "Old", balance: 10, interestRate: 1, monthlyPayment: 1)
        var data = try JSONEncoder().encode(legacy)
        var obj = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        obj.removeValue(forKey: "autoApplyPayments")
        obj.removeValue(forKey: "lastAutoAppliedDate")
        data = try JSONSerialization.data(withJSONObject: obj)
        let decoded = try JSONDecoder().decode(Debt.self, from: data)
        XCTAssertFalse(decoded.autoApplyPayments)
        XCTAssertNil(decoded.lastAutoAppliedDate)
    }
}

final class AutoApplyBalanceIncreaseTests: XCTestCase {
    private var tracker: DebtTracker!

    override func setUp() {
        super.setUp()
        let (encryption, _) = makeIsolatedEncryption()
        tracker = DebtTracker([], store: MockKeyValueStore(), encryption: encryption)
    }

    private func seed(auto: Bool) -> Debt {
        var debt = Debt(name: "Card", balance: 600, interestRate: 0, monthlyPayment: 100, startingBalance: 1000, dueDate: 15)
        debt.autoApplyPayments = auto
        tracker.save(debt)
        return tracker.getDebt(debt.id)!
    }

    func testPromptOnlyForIncreasesOnAutoApplyDebts() {
        let on = seed(auto: true)
        XCTAssertTrue(tracker.balanceIncreaseNeedsReason(for: on.id, newBalance: 700))
        XCTAssertFalse(tracker.balanceIncreaseNeedsReason(for: on.id, newBalance: 500))
        XCTAssertFalse(tracker.balanceIncreaseNeedsReason(for: on.id, newBalance: 600))
        let off = seed(auto: false)
        XCTAssertFalse(tracker.balanceIncreaseNeedsReason(for: off.id, newBalance: 900))
    }

    func testNewSpendingKeepsTotalPaidOff() {
        var debt = seed(auto: true)
        debt.balance = 700
        tracker.saveBalanceIncrease(debt, isNewSpending: true)
        let saved = tracker.getDebt(debt.id)!
        XCTAssertEqual(saved.balance, 700)
        XCTAssertEqual(saved.startingBalance, 1100)
        XCTAssertEqual(saved.startingBalance - saved.balance, 400)
    }

    func testCorrectionTakesBackProgressAndCapsAtStarting() {
        var debt = seed(auto: true)
        debt.balance = 800
        tracker.saveBalanceIncrease(debt, isNewSpending: false)
        var saved = tracker.getDebt(debt.id)!
        XCTAssertEqual(saved.balance, 800)
        XCTAssertEqual(saved.startingBalance, 1000)
        debt = saved
        debt.balance = 5000
        tracker.saveBalanceIncrease(debt, isNewSpending: false)
        saved = tracker.getDebt(debt.id)!
        XCTAssertEqual(saved.balance, 1000)
    }
}
