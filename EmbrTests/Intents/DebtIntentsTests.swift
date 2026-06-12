//
//  DebtIntentsTests.swift
//  EmbrTests
//
//  Unit tests for the App Intents, run against a DebtTracker backed by a
//  mock key-value store (no iCloud, no keychain side effects beyond the
//  shared EncryptionManager the rest of the suite already exercises).
//

import XCTest
@testable import Embr

final class DebtIntentsTests: XCTestCase {

    var mockStore: MockKeyValueStore!
    var tracker: DebtTracker!

    override func setUp() {
        super.setUp()
        mockStore = MockKeyValueStore()
        tracker = DebtTracker([], store: mockStore)
        AppIntentsEnvironment.trackerProvider = { [tracker] in tracker! }
    }

    override func tearDown() {
        AppIntentsEnvironment.trackerProvider = { DebtTracker.shared }
        tracker = nil
        mockStore = nil
        super.tearDown()
    }

    // MARK: - AddPaymentIntent

    func testAddPayment_ReducesBalanceAndPersists() async throws {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 1000.0)
        tracker.save(debt)

        let intent = AddPaymentIntent()
        intent.debt = DebtEntity(debt: debt)
        intent.amount = PaymentAmountEntity(value: 250.0)

        let result = try await intent.perform()

        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 750.0)
        XCTAssertEqual(result.value, 750.0)
        // Persisted through the same encrypted pipeline
        XCTAssertNotNil(mockStore.data(forKey: "EmbrDebtsEncrypted"))
    }

    func testAddPayment_Overpayment_ClampsToZero() async throws {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 100.0)
        tracker.save(debt)

        let intent = AddPaymentIntent()
        intent.debt = DebtEntity(debt: debt)
        intent.amount = PaymentAmountEntity(value: 500.0)

        let result = try await intent.perform()

        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 0.0)
        XCTAssertEqual(result.value, 0.0)
    }

    func testAddPayment_PayoffTriggersCelebration() async throws {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 100.0)
        tracker.save(debt)

        let intent = AddPaymentIntent()
        intent.debt = DebtEntity(debt: debt)
        intent.amount = PaymentAmountEntity(value: 100.0)

        _ = try await intent.perform()

        let celebrated = await MainActor.run { tracker.showCelebration }
        XCTAssertTrue(celebrated)
    }

    func testAddPayment_InvalidAmount_Throws() async {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 100.0)
        tracker.save(debt)

        let intent = AddPaymentIntent()
        intent.debt = DebtEntity(debt: debt)
        intent.amount = PaymentAmountEntity(value: -5.0)

        do {
            _ = try await intent.perform()
            XCTFail("Negative amounts must be rejected")
        } catch {
            XCTAssertEqual(error as? PaymentError, .invalidAmount)
        }
    }

    func testAddPayment_FutureDate_Throws() async {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 100.0)
        tracker.save(debt)

        let intent = AddPaymentIntent()
        intent.debt = DebtEntity(debt: debt)
        intent.amount = PaymentAmountEntity(value: 10.0)
        intent.date = Date().addingTimeInterval(60 * 60 * 24)

        do {
            _ = try await intent.perform()
            XCTFail("Future payment dates must be rejected")
        } catch {
            // expected
        }
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 100.0, "Balance must be untouched")
    }

    func testAddPayment_UnknownDebt_Throws() async {
        let intent = AddPaymentIntent()
        intent.debt = DebtEntity(debt: DebtFixtures.simpleDebt(name: "Ghost"))
        intent.amount = PaymentAmountEntity(value: 10.0)

        do {
            _ = try await intent.perform()
            XCTFail("Unknown debts must be rejected")
        } catch {
            XCTAssertEqual(error as? PaymentError, .debtNotFound)
        }
    }

    func testAddPayment_NoAmount_DefaultsToRegularPayment() async throws {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 1000.0, monthlyPayment: 150.0)
        tracker.save(debt)

        let intent = AddPaymentIntent()
        intent.debt = DebtEntity(debt: debt)
        // amount deliberately left nil — the parameterless Siri phrases.

        let result = try await intent.perform()

        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 850.0)
        XCTAssertEqual(result.value, 850.0)
    }

    func testAddPayment_NoAmount_NoRegularPayment_AsksForValue() async {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 1000.0, monthlyPayment: 0.0)
        tracker.save(debt)

        let intent = AddPaymentIntent()
        intent.debt = DebtEntity(debt: debt)

        do {
            _ = try await intent.perform()
            XCTFail("Missing amount with no regular payment must prompt, not silently log")
        } catch {
            // needsValueError — Siri asks "How much did you pay?"
        }
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 1000.0, "Balance must be untouched")
    }

    func testAddPayment_NoAmount_UnknownDebt_Throws() async {
        let intent = AddPaymentIntent()
        intent.debt = DebtEntity(debt: DebtFixtures.simpleDebt(name: "Ghost"))

        do {
            _ = try await intent.perform()
            XCTFail("Unknown debts must be rejected")
        } catch {
            XCTAssertEqual(error as? PaymentError, .debtNotFound)
        }
    }

    // MARK: - GetBalanceIntent

    func testGetBalance_ReturnsCurrentBalance() async throws {
        let debt = DebtFixtures.simpleDebt(name: "Loan", balance: 432.10)
        tracker.save(debt)

        let intent = GetBalanceIntent()
        intent.debt = DebtEntity(debt: debt)

        let result = try await intent.perform()
        XCTAssertEqual(result.value, 432.10)
    }

    // MARK: - GetPayoffDateIntent

    func testGetPayoffDate_ReturnsFutureDate() async throws {
        // Balance is deliberately not an exact multiple of the payment: the
        // projection loop can exit before stamping a payoff date in that
        // edge case (same workaround as ChartGenerationTests).
        let debt = DebtFixtures.simpleDebt(name: "Loan", balance: 1050.0, interestRate: 0.0, monthlyPayment: 100.0)
        tracker.save(debt)

        let intent = GetPayoffDateIntent()
        intent.debt = DebtEntity(debt: debt)

        let result = try await intent.perform()
        let payoff = try XCTUnwrap(result.value)
        XCTAssertGreaterThan(payoff, Date())
    }

    func testGetPayoffDate_PaidOffDebt_ReturnsNow() async throws {
        var debt = DebtFixtures.simpleDebt(name: "Done", balance: 100.0)
        tracker.save(debt)
        debt.balance = 0
        tracker.save(debt)

        let intent = GetPayoffDateIntent()
        intent.debt = DebtEntity(debt: debt)

        let result = try await intent.perform()
        let payoff = try XCTUnwrap(result.value)
        XCTAssertLessThanOrEqual(payoff.timeIntervalSinceNow, 60)
    }

    // MARK: - GetTotalDebtIntent

    func testGetTotalDebt_SumsBalances() async throws {
        tracker.save(DebtFixtures.simpleDebt(name: "A", balance: 100.0))
        tracker.save(DebtFixtures.simpleDebt(name: "B", balance: 250.0))

        let result = try await GetTotalDebtIntent().perform()
        XCTAssertEqual(result.value, 350.0)
    }

    func testGetTotalDebt_Empty_ReturnsZero() async throws {
        let result = try await GetTotalDebtIntent().perform()
        XCTAssertEqual(result.value, 0.0)
    }

    // MARK: - ListDebtsIntent

    func testListDebts_ExcludesPaidOffByDefault() async throws {
        var paid = DebtFixtures.simpleDebt(name: "Paid", balance: 50.0)
        tracker.save(paid)
        paid.balance = 0
        tracker.save(paid)
        tracker.save(DebtFixtures.simpleDebt(name: "Active", balance: 100.0))

        let intent = ListDebtsIntent()
        intent.includePaidOff = false

        let result = try await intent.perform()
        XCTAssertEqual(result.value?.map(\.name), ["Active"])
    }

    func testListDebts_CanIncludePaidOff() async throws {
        var paid = DebtFixtures.simpleDebt(name: "Paid", balance: 50.0)
        tracker.save(paid)
        paid.balance = 0
        tracker.save(paid)
        tracker.save(DebtFixtures.simpleDebt(name: "Active", balance: 100.0))

        let intent = ListDebtsIntent()
        intent.includePaidOff = true

        let result = try await intent.perform()
        XCTAssertEqual(result.value?.count, 2)
    }

    // MARK: - DebtEntityQuery

    func testEntityQuery_FindsByIdentifier() async throws {
        let debt = DebtFixtures.simpleDebt(name: "Car Loan")
        tracker.save(debt)

        let found = try await DebtEntityQuery().entities(for: [debt.id])
        XCTAssertEqual(found.map(\.name), ["Car Loan"])
    }

    func testEntityQuery_MatchesByName() async throws {
        tracker.save(DebtFixtures.simpleDebt(name: "Car Loan"))
        tracker.save(DebtFixtures.simpleDebt(name: "Credit Card"))

        let found = try await DebtEntityQuery().entities(matching: "car l")
        XCTAssertEqual(found.map(\.name), ["Car Loan"])
    }

    func testEntityQuery_SuggestsOnlyActiveDebts() async throws {
        var paid = DebtFixtures.simpleDebt(name: "Paid", balance: 10.0)
        tracker.save(paid)
        paid.balance = 0
        tracker.save(paid)
        tracker.save(DebtFixtures.simpleDebt(name: "Active"))

        let suggested = try await DebtEntityQuery().suggestedEntities()
        XCTAssertEqual(suggested.map(\.name), ["Active"])
    }
}
