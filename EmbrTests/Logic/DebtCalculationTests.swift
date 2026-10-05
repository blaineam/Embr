//
//  DebtCalculationTests.swift
//  EmbrTests
//
//  Unit tests for DebtTracker calculation methods.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class DebtCalculationTests: XCTestCase {

    var sut: DebtTracker!
    var mockStore: MockKeyValueStore!

    override func setUp() {
        super.setUp()
        mockStore = MockKeyValueStore()
        sut = DebtTracker([], store: mockStore)
    }

    override func tearDown() {
        sut = nil
        mockStore = nil
        super.tearDown()
    }

    // MARK: - calculateCurrentBalance Tests

    func testCalculateCurrentBalance_EmptyDebts_ReturnsZero() {
        XCTAssertEqual(sut.calculateCurrentBalance(), 0)
    }

    func testCalculateCurrentBalance_SingleDebt_ReturnsBalance() {
        let debt = DebtFixtures.simpleDebt(balance: 1500.0)
        sut.save(debt)

        XCTAssertEqual(sut.calculateCurrentBalance(), 1500.0)
    }

    func testCalculateCurrentBalance_MultipleDebts_ReturnsSumOfBalances() {
        let debts = DebtFixtures.typicalPortfolio
        for debt in debts {
            sut.save(debt)
        }

        let expected = debts.reduce(0) { $0 + $1.balance }
        XCTAssertEqual(sut.calculateCurrentBalance(), expected)
    }

    func testCalculateCurrentBalance_WithZeroBalanceDebt() {
        sut.save(DebtFixtures.simpleDebt(balance: 1000.0))
        sut.save(DebtFixtures.zeroBalanceDebt)

        XCTAssertEqual(sut.calculateCurrentBalance(), 1000.0)
    }

    // MARK: - calculateStartingBalance Tests

    func testCalculateStartingBalance_EmptyDebts_ReturnsZero() {
        XCTAssertEqual(sut.calculateStartingBalance(), 0)
    }

    func testCalculateStartingBalance_SingleDebt() {
        let debt = DebtFixtures.simpleDebt(startingBalance: 5000.0)
        sut.save(debt)

        XCTAssertEqual(sut.calculateStartingBalance(), 5000.0)
    }

    func testCalculateStartingBalance_MultipleDebts_ReturnsSumOfStartingBalances() {
        let debts = DebtFixtures.typicalPortfolio
        for debt in debts {
            sut.save(debt)
        }

        let expected = debts.reduce(0) { $0 + $1.startingBalance }
        XCTAssertEqual(sut.calculateStartingBalance(), expected)
    }

    // MARK: - calculateMonthlyPayments Tests

    func testCalculateMonthlyPayments_EmptyDebts_ReturnsZero() {
        XCTAssertEqual(sut.calculateMonthlyPayments(false), 0)
    }

    func testCalculateMonthlyPayments_WithoutExtraPayment() {
        let debts = DebtFixtures.typicalPortfolio
        for debt in debts {
            sut.save(debt)
        }

        let expected = debts.reduce(0) { $0 + $1.monthlyPayment }
        XCTAssertEqual(sut.calculateMonthlyPayments(false), expected)
    }

    func testCalculateMonthlyPayments_WithExtraPayment_Monthly() {
        let debt = DebtFixtures.simpleDebt(monthlyPayment: 100.0)
        sut.save(debt)
        sut.updateExtraPayment(50.0)
        sut.updateExtraPaymentSchedule(.monthly)

        XCTAssertEqual(sut.calculateMonthlyPayments(true), 150.0)
    }

    func testCalculateMonthlyPayments_WithExtraPayment_Biweekly() {
        let debt = DebtFixtures.simpleDebt(monthlyPayment: 100.0)
        sut.save(debt)
        sut.updateExtraPayment(100.0)
        sut.updateExtraPaymentSchedule(.biweekly)

        let expectedExtra = 100.0 * (26.0 / 12.0)
        XCTAssertEqual(sut.calculateMonthlyPayments(true), 100.0 + expectedExtra, accuracy: 0.01)
    }

    func testCalculateMonthlyPayments_WithExtraPayment_Quarterly() {
        let debt = DebtFixtures.simpleDebt(monthlyPayment: 100.0)
        sut.save(debt)
        sut.updateExtraPayment(300.0)
        sut.updateExtraPaymentSchedule(.quarterly)

        let expectedExtra = 300.0 * (1.0 / 3.0)
        XCTAssertEqual(sut.calculateMonthlyPayments(true), 100.0 + expectedExtra, accuracy: 0.01)
    }

    func testCalculateMonthlyPayments_WithExtraPayment_Annually() {
        let debt = DebtFixtures.simpleDebt(monthlyPayment: 100.0)
        sut.save(debt)
        sut.updateExtraPayment(1200.0)
        sut.updateExtraPaymentSchedule(.annually)

        let expectedExtra = 1200.0 * (1.0 / 12.0)
        XCTAssertEqual(sut.calculateMonthlyPayments(true), 100.0 + expectedExtra, accuracy: 0.01)
    }

    func testCalculateMonthlyPayments_IncludeExtraFalse_IgnoresExtraPayment() {
        let debt = DebtFixtures.simpleDebt(monthlyPayment: 100.0)
        sut.save(debt)
        sut.updateExtraPayment(500.0)

        XCTAssertEqual(sut.calculateMonthlyPayments(false), 100.0)
    }

    // MARK: - calculateAmountPaid Tests

    func testCalculateAmountPaid_NoPaymentsMade_ReturnsZero() {
        let debt = DebtFixtures.simpleDebt(balance: 1000.0, startingBalance: 1000.0)
        sut.save(debt)

        XCTAssertEqual(sut.calculateAmountPaid(), 0)
    }

    func testCalculateAmountPaid_PartialPaymentMade() {
        let debt = DebtFixtures.simpleDebt(balance: 800.0, startingBalance: 1000.0)
        sut.save(debt)

        XCTAssertEqual(sut.calculateAmountPaid(), 200.0)
    }

    func testCalculateAmountPaid_FullyPaidOff() {
        let debt = DebtFixtures.simpleDebt(balance: 0.0, startingBalance: 1000.0)
        sut.save(debt)

        XCTAssertEqual(sut.calculateAmountPaid(), 1000.0)
    }

    func testCalculateAmountPaid_MultipleDebts() {
        // Debt 1: paid $200 of $1000
        sut.save(DebtFixtures.simpleDebt(name: "D1", balance: 800.0, startingBalance: 1000.0))
        // Debt 2: paid $500 of $2000
        sut.save(DebtFixtures.simpleDebt(name: "D2", balance: 1500.0, startingBalance: 2000.0))

        XCTAssertEqual(sut.calculateAmountPaid(), 700.0)
    }

    // MARK: - shouldDebtPaymentOccurThisMonth Tests

    func testShouldDebtPaymentOccurThisMonth_DueDateAfterToday_ReturnsTrue() {
        let calendar = Calendar.current
        let currentDay = calendar.component(.day, from: Date())

        // Skip test if we're near end of month
        guard currentDay < 25 else { return }

        let debt = DebtFixtures.simpleDebt(dueDate: currentDay + 5)

        XCTAssertTrue(sut.shouldDebtPaymentOccurThisMonth(debt))
    }

    func testShouldDebtPaymentOccurThisMonth_DueDateBeforeToday_ReturnsFalse() {
        let calendar = Calendar.current
        let currentDay = calendar.component(.day, from: Date())

        // Skip test if it's the 1st of the month
        guard currentDay > 1 else { return }

        let debt = DebtFixtures.simpleDebt(dueDate: currentDay - 1)

        XCTAssertFalse(sut.shouldDebtPaymentOccurThisMonth(debt))
    }

    func testShouldDebtPaymentOccurThisMonth_DueDateEqualsToday_ReturnsFalse() {
        let calendar = Calendar.current
        let currentDay = calendar.component(.day, from: Date())

        let debt = DebtFixtures.simpleDebt(dueDate: currentDay)

        // Due date must be > current day, not >=
        XCTAssertFalse(sut.shouldDebtPaymentOccurThisMonth(debt))
    }

    // MARK: - Edge Cases

    func testCalculations_WithZeroInterestDebt() {
        let debt = DebtFixtures.zeroInterestDebt
        sut.save(debt)

        XCTAssertEqual(sut.calculateCurrentBalance(), debt.balance)
        XCTAssertEqual(sut.calculateStartingBalance(), debt.startingBalance)
    }

    func testCalculations_WithVerySmallBalance() {
        let debt = DebtFixtures.verySmallBalance
        sut.save(debt)

        XCTAssertEqual(sut.calculateCurrentBalance(), 0.001, accuracy: 0.0001)
    }

    func testCalculations_WithLargePortfolio() {
        let debts = DebtFixtures.largePortfolio
        for debt in debts {
            sut.save(debt)
        }

        let expectedBalance = debts.reduce(0) { $0 + $1.balance }
        let expectedStarting = debts.reduce(0) { $0 + $1.startingBalance }
        let expectedPayments = debts.reduce(0) { $0 + $1.monthlyPayment }

        XCTAssertEqual(sut.calculateCurrentBalance(), expectedBalance)
        XCTAssertEqual(sut.calculateStartingBalance(), expectedStarting)
        XCTAssertEqual(sut.calculateMonthlyPayments(false), expectedPayments)
    }

    func testCalculations_WithMixedPaymentSchedules() {
        let debts = DebtFixtures.mixedPaymentSchedules
        for debt in debts {
            sut.save(debt)
        }

        // Should still sum balances correctly regardless of payment schedule
        let expectedBalance = debts.reduce(0) { $0 + $1.balance }
        XCTAssertEqual(sut.calculateCurrentBalance(), expectedBalance)
    }
}
