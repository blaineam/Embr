//
//  WatchPaymentViewModelTests.swift
//  EmbrTests
//
//  Tests for the Apple Watch "Add Payment" flow, run against a mock store —
//  the same sync pipeline the wrist uses, with no iCloud involvement.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class WatchPaymentViewModelTests: XCTestCase {

    var mockStore: MockKeyValueStore!
    var tracker: DebtTracker!
    var sut: WatchPaymentViewModel!

    override func setUp() {
        super.setUp()
        mockStore = MockKeyValueStore()
        tracker = DebtTracker([], store: mockStore, encryption: makeIsolatedEncryption().0)
        sut = WatchPaymentViewModel(tracker: tracker)
    }

    override func tearDown() {
        sut = nil
        tracker = nil
        mockStore = nil
        super.tearDown()
    }

    func testPayableDebts_ExcludesPaidOff() {
        var paid = DebtFixtures.simpleDebt(name: "Paid", balance: 10.0)
        tracker.save(paid)
        paid.balance = 0
        tracker.save(paid)
        tracker.save(DebtFixtures.simpleDebt(name: "Active", balance: 100.0))

        XCTAssertEqual(sut.payableDebts.map(\.name), ["Active"])
    }

    func testSelect_SuggestsEffectiveMonthlyPayment() {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 1000.0, monthlyPayment: 150.0)
        tracker.save(debt)

        sut.select(debt)

        XCTAssertEqual(sut.step, .enterAmount)
        XCTAssertEqual(sut.selectedDebtID, debt.id)
        XCTAssertEqual(sut.amount, 150.0)
    }

    func testSelect_SuggestionNeverExceedsBalance() {
        let debt = DebtFixtures.simpleDebt(name: "Almost Done", balance: 40.0, monthlyPayment: 150.0)
        tracker.save(debt)

        sut.select(debt)

        XCTAssertEqual(sut.amount, 40.0)
    }

    func testClampAmount_RespectsBalanceAndRange() {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 300.0)
        tracker.save(debt)
        sut.select(debt)

        XCTAssertEqual(sut.clampAmount(-50), 0)
        XCTAssertEqual(sut.clampAmount(120.119), 120.12)
        XCTAssertEqual(sut.clampAmount(5000), 300.0, "Crown input can't exceed the open balance")
    }

    func testConfirmPayment_ReducesBalanceAndPersists() {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 500.0, monthlyPayment: 100.0)
        tracker.save(debt)
        sut.select(debt)
        sut.amount = 100.0

        sut.confirmPayment()

        guard case .confirmed(let result) = sut.step else {
            return XCTFail("Expected confirmation, got \(sut.step)")
        }
        XCTAssertEqual(result.newBalance, 400.0)
        XCTAssertFalse(result.paidOff)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 400.0)
        // Persisted via the same encrypted iCloud-KVS pipeline as the phone
        XCTAssertNotNil(mockStore.data(forKey: "EmbrDebtsEncrypted"))
    }

    func testConfirmPayment_FullBalance_MarksPaidOff() {
        let debt = DebtFixtures.simpleDebt(name: "Card", balance: 75.0)
        tracker.save(debt)
        sut.select(debt)
        sut.amount = 75.0

        sut.confirmPayment()

        guard case .confirmed(let result) = sut.step else {
            return XCTFail("Expected confirmation, got \(sut.step)")
        }
        XCTAssertTrue(result.paidOff)
        XCTAssertEqual(tracker.getDebt(debt.id)?.balance, 0.0)
    }

    func testConfirmPayment_NoSelection_Fails() {
        sut.confirmPayment()

        guard case .failed = sut.step else {
            return XCTFail("Expected failure, got \(sut.step)")
        }
    }

    func testReset_ReturnsToPickDebt() {
        let debt = DebtFixtures.simpleDebt(name: "Card")
        tracker.save(debt)
        sut.select(debt)

        sut.reset()

        XCTAssertEqual(sut.step, .pickDebt)
        XCTAssertNil(sut.selectedDebtID)
    }
}
