//
//  DebtTrackerTests.swift
//  EmbrTests
//
//  Unit tests for DebtTracker core functionality (CRUD operations, persistence).
//

import XCTest
@testable import Embr

final class DebtTrackerTests: XCTestCase {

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

    // MARK: - Initialization Tests

    func testInitialization_WithEmptyDebts() {
        XCTAssertTrue(sut.debts.isEmpty)
    }

    func testInitialization_WithSampleDebts() {
        let debts = DebtFixtures.typicalPortfolio
        sut = DebtTracker(debts, store: mockStore)

        XCTAssertEqual(sut.debts.count, debts.count)
    }

    func testInitialization_LoadsFromStore() throws {
        let debts = DebtFixtures.typicalPortfolio
        try mockStore.preloadDebts(debts)

        sut = DebtTracker([], store: mockStore)

        XCTAssertEqual(sut.debts.count, debts.count)
    }

    func testInitialization_CallsSynchronize() {
        XCTAssertTrue(mockStore.synchronizeCalled)
    }

    func testInitialization_LoadsExtraPaymentSettings() {
        mockStore.preloadExtraPayment(500.0, schedule: .biweekly)

        sut = DebtTracker([], store: mockStore)

        XCTAssertEqual(sut.extraPayment, 500.0)
        XCTAssertEqual(sut.extraPaymentSchedule, .biweekly)
    }

    // MARK: - Save Tests

    func testSave_NewDebt_AddsToList() {
        let debt = DebtFixtures.simpleDebt()

        sut.save(debt)

        XCTAssertEqual(sut.debts.count, 1)
        XCTAssertEqual(sut.debts.first?.name, debt.name)
    }

    func testSave_ExistingDebt_UpdatesInList() {
        var debt = DebtFixtures.simpleDebt()
        sut.save(debt)

        debt.balance = 500.0
        sut.save(debt)

        XCTAssertEqual(sut.debts.count, 1)
        XCTAssertEqual(sut.debts.first?.balance, 500.0)
    }

    func testSave_EmptyName_SetsDefaultName() {
        let debt = DebtFixtures.emptyNameDebt

        sut.save(debt)

        XCTAssertEqual(sut.debts.first?.name, "Unnamed Debt")
    }

    func testSave_BalanceGreaterThanStarting_UpdatesStartingBalance() {
        let debt = DebtFixtures.balanceExceedsStarting

        sut.save(debt)

        XCTAssertEqual(sut.debts.first?.startingBalance, 2000.0)
    }

    func testSave_PersistsToStore() {
        let debt = DebtFixtures.simpleDebt()

        sut.save(debt)

        // Debts are persisted encrypted under "EmbrDebtsEncrypted".
        // ("EmbrDebts" is the legacy unencrypted key, only read for migration.)
        XCTAssertNotNil(mockStore.data(forKey: "EmbrDebtsEncrypted"))
        XCTAssertNil(mockStore.data(forKey: "EmbrDebts"))
    }

    func testSave_SynchronizesStore() {
        let initialCount = mockStore.synchronizeCallCount
        let debt = DebtFixtures.simpleDebt()

        sut.save(debt)

        XCTAssertGreaterThan(mockStore.synchronizeCallCount, initialCount)
    }

    func testSave_MultipleDebts_AllPersisted() {
        let debts = DebtFixtures.typicalPortfolio

        for debt in debts {
            sut.save(debt)
        }

        XCTAssertEqual(sut.debts.count, debts.count)

        // Verify persistence by creating new tracker from same store
        let newTracker = DebtTracker([], store: mockStore)
        XCTAssertEqual(newTracker.debts.count, debts.count)
    }

    // MARK: - Delete Tests

    func testDelete_RemovesDebtFromList() {
        let debt = DebtFixtures.simpleDebt()
        sut.save(debt)

        sut.delete(debt)

        XCTAssertTrue(sut.debts.isEmpty)
    }

    func testDelete_NonExistentDebt_NoEffect() {
        let debt1 = DebtFixtures.simpleDebt(name: "Debt 1")
        let debt2 = DebtFixtures.simpleDebt(name: "Debt 2")
        sut.save(debt1)

        sut.delete(debt2)

        XCTAssertEqual(sut.debts.count, 1)
        XCTAssertEqual(sut.debts.first?.name, "Debt 1")
    }

    func testDelete_PersistsToStore() {
        let debt = DebtFixtures.simpleDebt()
        sut.save(debt)
        let countAfterSave = mockStore.synchronizeCallCount

        sut.delete(debt)

        XCTAssertGreaterThan(mockStore.synchronizeCallCount, countAfterSave)
    }

    func testDelete_OneOfMany_OnlyRemovesSpecified() {
        let debts = DebtFixtures.typicalPortfolio
        for debt in debts {
            sut.save(debt)
        }

        sut.delete(debts[0])

        XCTAssertEqual(sut.debts.count, debts.count - 1)
        XCTAssertFalse(sut.debts.contains { $0.id == debts[0].id })
    }

    // MARK: - Move Tests

    func testMove_ReordersDebts() {
        let debt1 = DebtFixtures.simpleDebt(name: "First")
        let debt2 = DebtFixtures.simpleDebt(name: "Second")
        let debt3 = DebtFixtures.simpleDebt(name: "Third")
        sut.save(debt1)
        sut.save(debt2)
        sut.save(debt3)

        sut.move(fromOffsets: IndexSet(integer: 0), toOffset: 3)

        XCTAssertEqual(sut.debts[0].name, "Second")
        XCTAssertEqual(sut.debts[1].name, "Third")
        XCTAssertEqual(sut.debts[2].name, "First")
    }

    func testMove_PersistsToStore() {
        let debt1 = DebtFixtures.simpleDebt(name: "First")
        let debt2 = DebtFixtures.simpleDebt(name: "Second")
        sut.save(debt1)
        sut.save(debt2)
        let countAfterSaves = mockStore.synchronizeCallCount

        sut.move(fromOffsets: IndexSet(integer: 0), toOffset: 2)

        XCTAssertGreaterThan(mockStore.synchronizeCallCount, countAfterSaves)
    }

    // MARK: - Extra Payment Tests

    func testUpdateExtraPayment_StoresValue() {
        sut.updateExtraPayment(500.0)

        XCTAssertEqual(sut.extraPayment, 500.0)
        XCTAssertEqual(mockStore.double(forKey: "EmbrMonthlyExtraPayment"), 500.0)
    }

    func testUpdateExtraPaymentSchedule_StoresValue() {
        sut.updateExtraPaymentSchedule(.biweekly)

        XCTAssertEqual(sut.extraPaymentSchedule, .biweekly)
        XCTAssertEqual(mockStore.string(forKey: "EmbrExtraPaymentSchedule"), "Bi-weekly")
    }

    func testGetExtraPayment_ReturnsStoredValue() {
        mockStore.preloadExtraPayment(250.0)

        let result = sut.getExtraPayment()

        XCTAssertEqual(result, 250.0)
    }

    func testUpdateExtraPayment_SynchronizesStore() {
        let initialCount = mockStore.synchronizeCallCount

        sut.updateExtraPayment(100.0)

        XCTAssertGreaterThan(mockStore.synchronizeCallCount, initialCount)
    }

    // MARK: - Getter Tests

    func testGetDebts_ReturnsAllDebts() {
        let debts = DebtFixtures.typicalPortfolio
        for debt in debts {
            sut.save(debt)
        }

        let result = sut.getDebts()

        XCTAssertEqual(result.count, debts.count)
    }

    func testGetDebt_ById_ReturnsCorrectDebt() {
        let debt = DebtFixtures.simpleDebt(name: "Target")
        sut.save(debt)

        let result = sut.getDebt(debt.id)

        XCTAssertEqual(result?.name, "Target")
    }

    func testGetDebt_NonExistentId_ReturnsNil() {
        let result = sut.getDebt(UUID())

        XCTAssertNil(result)
    }

    // MARK: - Celebration Tests

    func testSave_DebtPaidOff_ShowsCelebration() {
        var debt = DebtFixtures.simpleDebt(balance: 100.0)
        sut.save(debt)

        debt.balance = 0.0
        sut.save(debt)

        XCTAssertTrue(sut.showCelebration)
        XCTAssertNotNil(sut.celebrationMessage)
    }

    func testSave_AllDebtsPaidOff_ShowsDebtFreeMessage() {
        var debt = DebtFixtures.simpleDebt(balance: 100.0)
        sut.save(debt)

        debt.balance = 0.0
        sut.save(debt)

        XCTAssertTrue(sut.celebrationMessage?.contains("Debt Free") == true)
    }

    func testSave_SingleDebtPaidOff_WithOtherDebtsRemaining_ShowsProgressMessage() {
        var debt1 = DebtFixtures.simpleDebt(name: "Debt 1", balance: 100.0)
        let debt2 = DebtFixtures.simpleDebt(name: "Debt 2", balance: 1000.0)
        sut.save(debt1)
        sut.save(debt2)

        debt1.balance = 0.0
        sut.save(debt1)

        XCTAssertTrue(sut.showCelebration)
        XCTAssertTrue(sut.celebrationMessage?.contains("progress") == true)
    }

    func testSave_DebtNotPaidOff_NoCelebration() {
        var debt = DebtFixtures.simpleDebt(balance: 1000.0)
        sut.save(debt)

        debt.balance = 500.0
        sut.save(debt)

        XCTAssertFalse(sut.showCelebration)
    }

    func testSave_NewDebt_NoCelebration() {
        let debt = DebtFixtures.simpleDebt(balance: 1000.0)

        sut.save(debt)

        XCTAssertFalse(sut.showCelebration)
    }

    func testSave_DebtAlmostPaidOff_StillShowsCelebration() {
        var debt = DebtFixtures.simpleDebt(balance: 100.0)
        sut.save(debt)

        // Balance of 0.01 or less should trigger celebration
        debt.balance = 0.005
        sut.save(debt)

        XCTAssertTrue(sut.showCelebration)
    }
}
