//
//  PaymentLogicTests.swift
//  EmbrTests
//
//  Direct tests for the shared "log a payment" core used by the Siri intent
//  and the watch: clamping, validation, the paid-off threshold, and that the
//  payment is persisted through the tracker (encrypted) like any other edit.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class PaymentLogicTests: XCTestCase {

    private var store: MockKeyValueStore!
    private var encryption: EncryptionManager!
    private var tracker: DebtTracker!

    override func setUp() {
        super.setUp()
        store = MockKeyValueStore()
        (encryption, _) = makeIsolatedEncryption()
        tracker = DebtTracker([], store: store, encryption: encryption)
    }

    override func tearDown() {
        DebtTracker.significantActionHandler = nil
        tracker = nil
        encryption = nil
        store = nil
        super.tearDown()
    }

    @discardableResult
    private func add(_ debt: Debt) -> Debt {
        tracker.save(debt)
        return tracker.debts.last!
    }

    func testPartialPayment_ReducesBalance() throws {
        let debt = add(DebtFixtures.simpleDebt(name: "Visa", balance: 1000))

        let result = try PaymentLogic.applyPayment(of: 250, to: debt.id, in: tracker)

        XCTAssertEqual(result, PaymentResult(debtName: "Visa", amountApplied: 250, newBalance: 750, paidOff: false))
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 750)
    }

    func testOverpayment_IsClampedToBalance() throws {
        let debt = add(DebtFixtures.simpleDebt(balance: 120.5))

        let result = try PaymentLogic.applyPayment(of: 10_000, to: debt.id, in: tracker)

        XCTAssertEqual(result.amountApplied, 120.5)
        XCTAssertEqual(result.newBalance, 0)
        XCTAssertTrue(result.paidOff)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 0)
    }

    func testPaidOffThreshold_IsOneCent() throws {
        let debt = add(DebtFixtures.simpleDebt(balance: 100.005))

        let result = try PaymentLogic.applyPayment(of: 100.0, to: debt.id, in: tracker)

        XCTAssertEqual(result.newBalance, 0.005, accuracy: 1e-9)
        XCTAssertTrue(result.paidOff, "a balance at or under one cent counts as paid off")
        XCTAssertThrowsError(try PaymentLogic.applyPayment(of: 1, to: debt.id, in: tracker)) {
            XCTAssertEqual($0 as? PaymentError, .alreadyPaidOff)
        }
    }

    func testJustAboveThreshold_IsNotPaidOff() throws {
        let debt = add(DebtFixtures.simpleDebt(balance: 100.03))
        let result = try PaymentLogic.applyPayment(of: 100.0, to: debt.id, in: tracker)
        XCTAssertFalse(result.paidOff)
    }

    func testInvalidAmounts_AreRejectedWithoutChangingBalance() {
        let debt = add(DebtFixtures.simpleDebt(balance: 500))
        for amount in [0, -5, .nan, .infinity, -.infinity] as [Double] {
            XCTAssertThrowsError(try PaymentLogic.applyPayment(of: amount, to: debt.id, in: tracker), "\(amount)") {
                XCTAssertEqual($0 as? PaymentError, .invalidAmount)
            }
        }
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 500)
    }

    func testUnknownDebt_Throws() {
        add(DebtFixtures.simpleDebt())
        XCTAssertThrowsError(try PaymentLogic.applyPayment(of: 10, to: UUID(), in: tracker)) {
            XCTAssertEqual($0 as? PaymentError, .debtNotFound)
        }
    }

    func testAlreadyPaidOffDebt_Throws() {
        let debt = add(DebtFixtures.simpleDebt(balance: 0, startingBalance: 900))
        XCTAssertThrowsError(try PaymentLogic.applyPayment(of: 10, to: debt.id, in: tracker)) {
            XCTAssertEqual($0 as? PaymentError, .alreadyPaidOff)
        }
    }

    func testPayment_IsPersistedEncrypted() throws {
        let debt = add(DebtFixtures.simpleDebt(balance: 800))

        try PaymentLogic.applyPayment(of: 300, to: debt.id, in: tracker)

        let payload = try XCTUnwrap(store.data(forKey: "EmbrDebtsEncrypted"))
        let persisted = try encryption.decrypt(payload, as: [Debt].self)
        XCTAssertEqual(persisted.first(where: { $0.id == debt.id })?.balance, 500)
        let relaunched = DebtTracker([], store: store, encryption: encryption)
        XCTAssertEqual(relaunched.getDebt(debt.id)?.balance, 500)
    }

    func testPayingOff_FiresSignificantActionAndCelebration() throws {
        let debt = add(DebtFixtures.simpleDebt(balance: 40))
        var significant = 0
        DebtTracker.significantActionHandler = { significant += 1 }

        try PaymentLogic.applyPayment(of: 40, to: debt.id, in: tracker)

        XCTAssertEqual(significant, 1)
        XCTAssertTrue(tracker.showCelebration)
    }

    func testErrorDescriptions_AreNonEmpty() {
        for error in [PaymentError.invalidAmount, .debtNotFound, .alreadyPaidOff] {
            XCTAssertFalse((error.errorDescription ?? "").isEmpty)
        }
    }
}
