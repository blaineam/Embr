//
//  DebtModelTests.swift
//  EmbrTests
//
//  Unit tests for the Debt model.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class DebtModelTests: XCTestCase {

    // MARK: - Initialization Tests

    func testDefaultInitialization() {
        let debt = Debt()

        XCTAssertEqual(debt.name, "")
        XCTAssertEqual(debt.balance, 0)
        XCTAssertEqual(debt.interestRate, 0)
        XCTAssertEqual(debt.monthlyPayment, 0)
        XCTAssertEqual(debt.dueDate, 1)
        XCTAssertFalse(debt.reminder)
        XCTAssertEqual(debt.startingBalance, 0)
        XCTAssertEqual(debt.paymentSchedule, .monthly)
        XCTAssertNil(debt.payoffDate)
        XCTAssertTrue(debt.isolatedChartData.isEmpty)
        XCTAssertNil(debt.nextMonthlyPayment)
    }

    func testCustomInitialization() {
        let debt = DebtFixtures.creditCard

        XCTAssertEqual(debt.name, "Chase Credit Card")
        XCTAssertEqual(debt.balance, 5000.0)
        XCTAssertEqual(debt.interestRate, 24.99)
        XCTAssertEqual(debt.monthlyPayment, 200.0)
        XCTAssertEqual(debt.startingBalance, 8000.0)
        XCTAssertEqual(debt.dueDate, 5)
        XCTAssertEqual(debt.paymentSchedule, .monthly)
    }

    func testInitializationWithAllParameters() {
        let payoffDate = Date()
        let chartData = [ChartPoint(category: .payingExtra, month: Date(), amount: 100)]

        let debt = Debt(
            name: "Test",
            balance: 1000,
            interestRate: 15,
            monthlyPayment: 100,
            startingBalance: 2000,
            dueDate: 15,
            reminder: true,
            paymentSchedule: .biweekly,
            payoffDate: payoffDate,
            isolatedChartData: chartData,
            nextMonthlyPayment: 150
        )

        XCTAssertEqual(debt.name, "Test")
        XCTAssertEqual(debt.balance, 1000)
        XCTAssertEqual(debt.interestRate, 15)
        XCTAssertEqual(debt.monthlyPayment, 100)
        XCTAssertEqual(debt.startingBalance, 2000)
        XCTAssertEqual(debt.dueDate, 15)
        XCTAssertTrue(debt.reminder)
        XCTAssertEqual(debt.paymentSchedule, .biweekly)
        XCTAssertEqual(debt.payoffDate, payoffDate)
        XCTAssertEqual(debt.isolatedChartData.count, 1)
        XCTAssertEqual(debt.nextMonthlyPayment, 150)
    }

    // MARK: - Identifiable Tests

    func testIdentifiableConformance() {
        let debt1 = DebtFixtures.simpleDebt()
        let debt2 = DebtFixtures.simpleDebt()

        XCTAssertNotEqual(debt1.id, debt2.id, "Each debt should have a unique ID")
    }

    func testIdPersistsThroughCopy() {
        var debt = DebtFixtures.simpleDebt()
        let originalId = debt.id

        debt.name = "Modified"
        debt.balance = 999

        XCTAssertEqual(debt.id, originalId, "ID should remain the same after modification")
    }

    // MARK: - Codable Tests

    func testEncodingAndDecoding() throws {
        let originalDebt = DebtFixtures.creditCard

        let encoded = try PropertyListEncoder().encode(originalDebt)
        let decoded = try PropertyListDecoder().decode(Debt.self, from: encoded)

        XCTAssertEqual(decoded.id, originalDebt.id)
        XCTAssertEqual(decoded.name, originalDebt.name)
        XCTAssertEqual(decoded.balance, originalDebt.balance)
        XCTAssertEqual(decoded.interestRate, originalDebt.interestRate)
        XCTAssertEqual(decoded.monthlyPayment, originalDebt.monthlyPayment)
        XCTAssertEqual(decoded.startingBalance, originalDebt.startingBalance)
        XCTAssertEqual(decoded.dueDate, originalDebt.dueDate)
        XCTAssertEqual(decoded.reminder, originalDebt.reminder)
        XCTAssertEqual(decoded.paymentSchedule, originalDebt.paymentSchedule)
    }

    func testEncodingDebtArray() throws {
        let debts = DebtFixtures.typicalPortfolio

        let encoded = try PropertyListEncoder().encode(debts)
        let decoded = try PropertyListDecoder().decode([Debt].self, from: encoded)

        XCTAssertEqual(decoded.count, debts.count)
        for (original, decodedDebt) in zip(debts, decoded) {
            XCTAssertEqual(original.id, decodedDebt.id)
            XCTAssertEqual(original.name, decodedDebt.name)
        }
    }

    func testDecodingWithMissingOptionalFields() throws {
        // Create a minimal debt and encode it
        let minimalDebt = Debt(
            name: "Minimal",
            balance: 100,
            interestRate: 5,
            monthlyPayment: 10,
            startingBalance: 100,
            dueDate: 1,
            reminder: false
        )

        let encoded = try PropertyListEncoder().encode(minimalDebt)
        let decoded = try PropertyListDecoder().decode(Debt.self, from: encoded)

        // Verify optional fields have default values
        XCTAssertEqual(decoded.paymentSchedule, .monthly)
        XCTAssertNil(decoded.payoffDate)
        XCTAssertTrue(decoded.isolatedChartData.isEmpty)
        XCTAssertNil(decoded.nextMonthlyPayment)
    }

    // MARK: - Edge Case Tests

    func testDebtWithZeroBalance() {
        let debt = DebtFixtures.zeroBalanceDebt

        XCTAssertEqual(debt.balance, 0.0)
        XCTAssertEqual(debt.startingBalance, 5000.0)
    }

    func testDebtWithZeroInterestRate() {
        let debt = DebtFixtures.zeroInterestDebt

        XCTAssertEqual(debt.interestRate, 0.0)
        XCTAssertEqual(debt.balance, 3000.0)
    }

    func testDebtWithHighInterestRate() {
        let debt = DebtFixtures.highInterestDebt

        XCTAssertEqual(debt.interestRate, 400.0)
    }

    func testDebtWithEmptyName() {
        let debt = DebtFixtures.emptyNameDebt

        XCTAssertEqual(debt.name, "")
    }

    func testDebtWithVerySmallBalance() {
        let debt = DebtFixtures.verySmallBalance

        XCTAssertEqual(debt.balance, 0.001, accuracy: 0.0001)
    }

    // MARK: - Payment Schedule Tests

    func testDebtWithDifferentPaymentSchedules() {
        let monthlyDebt = DebtFixtures.simpleDebt(paymentSchedule: .monthly)
        let biweeklyDebt = DebtFixtures.biweeklyPaymentDebt
        let quarterlyDebt = DebtFixtures.quarterlyPaymentDebt
        let annualDebt = DebtFixtures.annualPaymentDebt

        XCTAssertEqual(monthlyDebt.paymentSchedule, .monthly)
        XCTAssertEqual(biweeklyDebt.paymentSchedule, .biweekly)
        XCTAssertEqual(quarterlyDebt.paymentSchedule, .quarterly)
        XCTAssertEqual(annualDebt.paymentSchedule, .annually)
    }
}
