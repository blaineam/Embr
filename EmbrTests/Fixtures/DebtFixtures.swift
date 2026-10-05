//
//  DebtFixtures.swift
//  EmbrTests
//
//  Test data factory for creating consistent test fixtures.
//

import Foundation
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

/// Factory for creating test debt objects with various configurations
enum DebtFixtures {

    // MARK: - Configurable Debt Factory

    /// Creates a debt with customizable parameters
    static func simpleDebt(
        name: String = "Test Debt",
        balance: Double = 1000.0,
        interestRate: Double = 15.0,
        monthlyPayment: Double = 100.0,
        startingBalance: Double = 5000.0,
        dueDate: Int = 15,
        reminder: Bool = false,
        paymentSchedule: PaymentSchedule = .monthly
    ) -> Debt {
        return Debt(
            name: name,
            balance: balance,
            interestRate: interestRate,
            monthlyPayment: monthlyPayment,
            startingBalance: startingBalance,
            dueDate: dueDate,
            reminder: reminder,
            paymentSchedule: paymentSchedule
        )
    }

    // MARK: - Preset Debt Fixtures

    /// Credit card with high interest rate
    static var creditCard: Debt {
        Debt(
            name: "Chase Credit Card",
            balance: 5000.0,
            interestRate: 24.99,
            monthlyPayment: 200.0,
            startingBalance: 8000.0,
            dueDate: 5
        )
    }

    /// Car loan with moderate interest
    static var carLoan: Debt {
        Debt(
            name: "Car Loan",
            balance: 15000.0,
            interestRate: 6.5,
            monthlyPayment: 350.0,
            startingBalance: 25000.0,
            dueDate: 20
        )
    }

    /// Student loan with lower interest
    static var studentLoan: Debt {
        Debt(
            name: "Student Loan",
            balance: 35000.0,
            interestRate: 4.5,
            monthlyPayment: 400.0,
            startingBalance: 50000.0,
            dueDate: 1
        )
    }

    /// Large mortgage
    static var mortgage: Debt {
        Debt(
            name: "Mortgage",
            balance: 250000.0,
            interestRate: 7.0,
            monthlyPayment: 2000.0,
            startingBalance: 300000.0,
            dueDate: 1
        )
    }

    /// Fully paid off debt
    static var zeroBalanceDebt: Debt {
        Debt(
            name: "Paid Off Debt",
            balance: 0.0,
            interestRate: 15.0,
            monthlyPayment: 0.0,
            startingBalance: 5000.0,
            dueDate: 10
        )
    }

    /// Debt that's almost paid off
    static var almostPaidOffDebt: Debt {
        Debt(
            name: "Almost Paid",
            balance: 50.0,
            interestRate: 10.0,
            monthlyPayment: 100.0,
            startingBalance: 5000.0,
            dueDate: 15
        )
    }

    /// 0% APR promotional debt
    static var zeroInterestDebt: Debt {
        Debt(
            name: "0% APR Promo",
            balance: 3000.0,
            interestRate: 0.0,
            monthlyPayment: 250.0,
            startingBalance: 3000.0,
            dueDate: 28
        )
    }

    /// Very high interest debt (like payday loan)
    static var highInterestDebt: Debt {
        Debt(
            name: "Payday Loan",
            balance: 500.0,
            interestRate: 400.0,
            monthlyPayment: 100.0,
            startingBalance: 500.0,
            dueDate: 1
        )
    }

    /// Bi-weekly payment schedule debt
    static var biweeklyPaymentDebt: Debt {
        Debt(
            name: "Biweekly Car",
            balance: 10000.0,
            interestRate: 5.0,
            monthlyPayment: 200.0,
            startingBalance: 15000.0,
            dueDate: 15,
            paymentSchedule: .biweekly
        )
    }

    /// Quarterly payment schedule debt
    static var quarterlyPaymentDebt: Debt {
        Debt(
            name: "Quarterly Loan",
            balance: 5000.0,
            interestRate: 8.0,
            monthlyPayment: 500.0,
            startingBalance: 10000.0,
            dueDate: 1,
            paymentSchedule: .quarterly
        )
    }

    /// Annual payment schedule debt
    static var annualPaymentDebt: Debt {
        Debt(
            name: "Annual Insurance",
            balance: 2400.0,
            interestRate: 0.0,
            monthlyPayment: 2400.0,
            startingBalance: 2400.0,
            dueDate: 1,
            paymentSchedule: .annually
        )
    }

    // MARK: - Edge Case Fixtures

    /// Debt with empty name
    static var emptyNameDebt: Debt {
        Debt(
            name: "",
            balance: 1000.0,
            interestRate: 10.0,
            monthlyPayment: 100.0,
            startingBalance: 1000.0,
            dueDate: 1
        )
    }

    /// Debt with negative balance (overpaid)
    static var negativeBalanceDebt: Debt {
        Debt(
            name: "Overpaid",
            balance: -50.0,
            interestRate: 10.0,
            monthlyPayment: 100.0,
            startingBalance: 1000.0,
            dueDate: 1
        )
    }

    /// Debt with very small balance
    static var verySmallBalance: Debt {
        Debt(
            name: "Almost Zero",
            balance: 0.001,
            interestRate: 10.0,
            monthlyPayment: 100.0,
            startingBalance: 1000.0,
            dueDate: 1
        )
    }

    /// Debt with balance greater than starting (should auto-correct)
    static var balanceExceedsStarting: Debt {
        Debt(
            name: "Balance > Starting",
            balance: 2000.0,
            interestRate: 10.0,
            monthlyPayment: 100.0,
            startingBalance: 1000.0,
            dueDate: 1
        )
    }

    // MARK: - Collection Fixtures

    /// Typical portfolio with 3 debts
    static var typicalPortfolio: [Debt] {
        [creditCard, carLoan, studentLoan]
    }

    /// Single debt array
    static var singleDebt: [Debt] {
        [simpleDebt()]
    }

    /// Empty debt array
    static var emptyDebts: [Debt] {
        []
    }

    /// All debts paid off
    static var allPaidOff: [Debt] {
        [
            zeroBalanceDebt,
            Debt(
                name: "Paid Card",
                balance: 0.0,
                interestRate: 20.0,
                monthlyPayment: 0.0,
                startingBalance: 2000.0,
                dueDate: 5
            )
        ]
    }

    /// Mix of different payment schedules
    static var mixedPaymentSchedules: [Debt] {
        [
            simpleDebt(name: "Monthly Debt", paymentSchedule: .monthly),
            simpleDebt(name: "Biweekly Debt", paymentSchedule: .biweekly),
            simpleDebt(name: "Quarterly Debt", paymentSchedule: .quarterly),
            simpleDebt(name: "Annual Debt", paymentSchedule: .annually)
        ]
    }

    /// Large portfolio for stress testing
    static var largePortfolio: [Debt] {
        (1...10).map { index in
            let balance = Double(index) * 1000.0
            return simpleDebt(
                name: "Debt \(index)",
                balance: balance,
                interestRate: Double(index) + 5.0,
                monthlyPayment: Double(index) * 50.0,
                startingBalance: balance + 2000.0  // Ensure startingBalance > balance
            )
        }
    }
}

// MARK: - Chart Data Fixtures

enum ChartDataFixtures {

    /// Sample chart points for testing
    static var sampleChartPoints: [ChartPoint] {
        let now = Date()
        return [
            ChartPoint(category: .payingExtra, month: now.getStartofMonthWithOffset(0), amount: 5000.0),
            ChartPoint(category: .payingMinimums, month: now.getStartofMonthWithOffset(0), amount: 5000.0),
            ChartPoint(category: .payingExtra, month: now.getStartofMonthWithOffset(1), amount: 4500.0),
            ChartPoint(category: .payingMinimums, month: now.getStartofMonthWithOffset(1), amount: 4800.0),
            ChartPoint(category: .payingExtra, month: now.getStartofMonthWithOffset(2), amount: 4000.0),
            ChartPoint(category: .payingMinimums, month: now.getStartofMonthWithOffset(2), amount: 4600.0)
        ]
    }

    /// Empty chart data
    static var emptyChartData: [ChartPoint] {
        []
    }

    /// Chart data showing debt fully paid
    static var paidOffChartData: [ChartPoint] {
        let now = Date()
        return [
            ChartPoint(category: .payingExtra, month: now.getStartofMonthWithOffset(0), amount: 1000.0),
            ChartPoint(category: .payingMinimums, month: now.getStartofMonthWithOffset(0), amount: 1000.0),
            ChartPoint(category: .payingExtra, month: now.getStartofMonthWithOffset(1), amount: 0.0),
            ChartPoint(category: .payingMinimums, month: now.getStartofMonthWithOffset(2), amount: 0.0)
        ]
    }
}
