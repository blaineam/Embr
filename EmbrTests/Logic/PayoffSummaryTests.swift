//
//  PayoffSummaryTests.swift
//  EmbrTests
//
//  Known-answer tests for the numbers the dashboard prints: the portfolio
//  payoff date, per-debt payoff dates, the next payment, the "X sooner"
//  improvement sentence, and that list order drives the Paying Extra plan.
//
//  Every debt here is due on day 1, so "has this month's payment happened"
//  (`dueDate > today`) is false on every calendar day and the projection is
//  independent of when the suite runs. Interest is 0% so the answers are
//  exact months.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class PayoffSummaryTests: XCTestCase {

    private var store: MockKeyValueStore!
    private var tracker: DebtTracker!

    override func setUp() {
        super.setUp()
        store = MockKeyValueStore()
        tracker = DebtTracker([], store: store, encryption: makeIsolatedEncryption().0)
    }

    override func tearDown() {
        tracker = nil
        store = nil
        super.tearDown()
    }

    private func month(_ offset: Int) -> Date { Date().getStartofMonthWithOffset(offset) }

    private func flatDebt(_ name: String, balance: Double, payment: Double) -> Debt {
        Debt(name: name, balance: balance, interestRate: 0, monthlyPayment: payment,
             startingBalance: balance, dueDate: 1)
    }

    // MARK: - Portfolio payoff date

    func testPortfolioPayoffDate_WithExtra_IsExactMonth() {
        tracker.save(flatDebt("Card", balance: 1200, payment: 100))
        tracker.updateExtraPayment(100)

        // 200/month against 1,200 → paid off with the 6th payment.
        XCTAssertEqual(tracker.calculatePayOffDate(), month(6))
        XCTAssertEqual(tracker.calculatePayOffDate(tracker.debts[0]), month(6))
    }

    func testPortfolioPayoffDate_IsLatestDebtPayoff() {
        tracker.save(flatDebt("Short", balance: 1200, payment: 100))
        tracker.save(flatDebt("Long", balance: 3000, payment: 50))
        tracker.updateExtraPayment(300)

        let perDebt = tracker.debts.compactMap { tracker.calculatePayOffDate($0) }
        XCTAssertEqual(perDebt.count, 2)
        XCTAssertEqual(tracker.calculatePayOffDate(), perDebt.max())
        // Short: 400/month → month 3. Long pays 50 until then (2,850 left),
        // then 450/month → month 10.
        XCTAssertEqual(perDebt.first, month(3))
        XCTAssertEqual(perDebt.last, month(10))
    }

    func testPayoffDate_DebtFinishingAsAnotherEnds_IsStillProjected() {
        // KNOWN BUG (projection truncated early): generateChartData stops when
        // the Paying Minimums total is unchanged from the previous month — a
        // "the debt isn't shrinking" guard. When one debt's final payment
        // exactly offsets the next month's drop (here Short finishes in month
        // 3 and the total sits at 400 two months running) the loop stops while
        // Long still owes money, so Long has NO payoff date: the debt card and
        // Siri fall back to "today", and the widget shows today as the
        // debt-free date. Fixing it means changing the loop's termination in
        // the CPA-reviewed projection, so it is documented here, not patched.
        XCTExpectFailure("generateChartData's stall check stops the projection while debts are still being paid")

        tracker.save(flatDebt("Short", balance: 300, payment: 100))
        tracker.save(flatDebt("Long", balance: 900, payment: 100))
        tracker.updateExtraPayment(50)

        XCTAssertNotNil(tracker.calculatePayOffDate(tracker.debts[1]), "Long is paid off in month 6 paying extra")
        XCTAssertEqual(tracker.calculatePayOffDate(), month(6))
    }

    func testPayoffDate_WithoutExtra_IsTheFinalPaymentMonth() {
        // KNOWN BUG (off by one month): generateChartData breaks out as soon
        // as the *look-ahead* minimums balance (remaining − next payment) hits
        // 0, i.e. one month before the final payment is simulated. With no
        // extra payment both plans stop there, the last debt never reaches 0,
        // its payoffDate stays nil and calculatePayOffDate() returns Date() —
        // every user without an extra payment sees "debt free: this month".
        XCTExpectFailure("the final payment month is never simulated when there is no extra payment")

        tracker.save(flatDebt("Card", balance: 1200, payment: 100))

        // 100/month against 1,200 → the 12th payment clears it.
        XCTAssertEqual(tracker.calculatePayOffDate(tracker.debts[0]), month(12))
        XCTAssertEqual(tracker.calculatePayOffDate(), month(12))
    }

    // MARK: - Next payment

    func testNextPayment_IncludesExtraOnFirstDebtOnly() {
        tracker.save(flatDebt("First", balance: 1000, payment: 100))
        tracker.save(flatDebt("Second", balance: 1000, payment: 80))
        tracker.updateExtraPayment(150)

        XCTAssertEqual(tracker.calculateNextPaymentAmount(tracker.debts[0]) ?? -1, 250, accuracy: 0.001)
        XCTAssertEqual(tracker.calculateNextPaymentAmount(tracker.debts[1]) ?? -1, 80, accuracy: 0.001)
    }

    func testNextPayment_UnknownDebt_IsNil() {
        tracker.save(flatDebt("First", balance: 1000, payment: 100))
        XCTAssertNil(tracker.calculateNextPaymentAmount(flatDebt("Ghost", balance: 1, payment: 1)))
    }

    func testNextPayment_HonoursExtraSchedule() {
        tracker.save(flatDebt("First", balance: 10_000, payment: 100))
        tracker.updateExtraPayment(300)
        tracker.updateExtraPaymentSchedule(.quarterly)   // 300 a quarter = 100 a month

        XCTAssertEqual(tracker.calculateNextPaymentAmount(tracker.debts[0]) ?? -1, 200, accuracy: 0.001)
    }

    // MARK: - Order drives Paying Extra

    func testReorder_ChangesWhichDebtPaysOffFirst() {
        tracker.save(flatDebt("A", balance: 1000, payment: 50))
        tracker.save(flatDebt("B", balance: 1000, payment: 50))
        tracker.updateExtraPayment(200)

        let a = tracker.debts[0], b = tracker.debts[1]
        XCTAssertLessThan(tracker.calculatePayOffDate(a)!, tracker.calculatePayOffDate(b)!, "the first debt gets the extra")

        tracker.move(fromOffsets: IndexSet(integer: 1), toOffset: 0)

        XCTAssertEqual(tracker.debts.map(\.name), ["B", "A"])
        XCTAssertLessThan(tracker.calculatePayOffDate(b)!, tracker.calculatePayOffDate(a)!, "after reordering B gets the extra")
        XCTAssertEqual(tracker.calculateNextPaymentAmount(b) ?? -1, 250, accuracy: 0.001)
        XCTAssertEqual(tracker.calculateNextPaymentAmount(a) ?? -1, 50, accuracy: 0.001)
    }

    func testReorder_PersistsAcrossRelaunch() {
        let encryption = makeIsolatedEncryption().0
        let t = DebtTracker([], store: store, encryption: encryption)
        t.save(flatDebt("A", balance: 1, payment: 1))
        t.save(flatDebt("B", balance: 1, payment: 1))
        t.save(flatDebt("C", balance: 1, payment: 1))

        t.move(fromOffsets: IndexSet(integer: 2), toOffset: 0)

        XCTAssertEqual(DebtTracker([], store: store, encryption: encryption).debts.map(\.name), ["C", "A", "B"])
    }

    // MARK: - Improvement

    func testImprovement_ExtraPaymentShortensPayoff() {
        tracker.save(flatDebt("Card", balance: 2400, payment: 100))   // 24 months on minimums
        tracker.updateExtraPayment(100)                               // 12 months paying extra

        let text = tracker.calculatePayOffImprovement()

        XCTAssertFalse(text.isEmpty)
        if Locale.current.language.languageCode == .english {
            XCTAssertNotEqual(text, "0 days")
            XCTAssertTrue(text.hasSuffix("months") || text.hasSuffix("year"), text)
        }
    }

    func testImprovement_GrowsWithLargerExtraPayment() {
        tracker.save(flatDebt("Card", balance: 6000, payment: 100))   // 60 months on minimums

        tracker.updateExtraPayment(50)                                // 40 months → 20 sooner
        let small = tracker.calculatePayOffImprovement()
        tracker.updateExtraPayment(500)                               // 10 months → 50 sooner
        let large = tracker.calculatePayOffImprovement()

        XCTAssertNotEqual(small, large)
        if Locale.current.language.languageCode == .english {
            // One unit, rounded: 20 months → "2 years", 50 months → "4 years".
            XCTAssertEqual(small, "2 years")
            XCTAssertEqual(large, "4 years")
        }
    }

    func testImprovement_NoExtra_IsZeroDuration() throws {
        // The expected text is English; on a non-English simulator this test
        // would otherwise assert nothing and pass silently, so skip visibly.
        try XCTSkipUnless(Locale.current.language.languageCode == .english,
                          "known-answer text is English; simulator locale is \(Locale.current.identifier)")
        tracker.save(flatDebt("Card", balance: 1200, payment: 100))
        XCTAssertEqual(tracker.calculatePayOffImprovement(), "0 days")
    }
}
