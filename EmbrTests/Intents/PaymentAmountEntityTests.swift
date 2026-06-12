//
//  PaymentAmountEntityTests.swift
//  EmbrTests
//
//  Tests for the Siri payment-amount entity: parsing of custom typed/spoken
//  amounts, the suggested phrase vocabulary (denominations + each active
//  debt's regular payment), id round-trips, and display formatting.
//

import XCTest
@testable import Embr

final class PaymentAmountEntityTests: XCTestCase {

    private let enUS = Locale(identifier: "en_US")
    private let deDE = Locale(identifier: "de_DE")

    private var tracker: DebtTracker!

    override func setUp() {
        super.setUp()
        tracker = DebtTracker([], store: MockKeyValueStore())
        AppIntentsEnvironment.trackerProvider = { [tracker] in tracker! }
    }

    override func tearDown() {
        AppIntentsEnvironment.trackerProvider = { DebtTracker.shared }
        tracker = nil
        super.tearDown()
    }

    // MARK: - Parsing custom amounts

    func testParse_PlainNumber() {
        XCTAssertEqual(PaymentAmountEntity.parse("50", locale: enUS), 50)
    }

    func testParse_CurrencySymbolStripped() {
        XCTAssertEqual(PaymentAmountEntity.parse("$50", locale: enUS), 50)
    }

    func testParse_GroupedThousandsWithCents() {
        XCTAssertEqual(PaymentAmountEntity.parse("1,000.25", locale: enUS), 1000.25)
    }

    func testParse_GermanLocaleSeparators() {
        XCTAssertEqual(PaymentAmountEntity.parse("1.000,25", locale: deDE), 1000.25)
    }

    func testParse_NonNumeric_IsNil() {
        XCTAssertNil(PaymentAmountEntity.parse("fifty", locale: enUS))
        XCTAssertNil(PaymentAmountEntity.parse("", locale: enUS))
    }

    func testParse_ZeroOrNegative_IsNil() {
        XCTAssertNil(PaymentAmountEntity.parse("0", locale: enUS))
        XCTAssertNil(PaymentAmountEntity.parse("-20", locale: enUS))
    }

    // MARK: - Suggested vocabulary

    func testSuggestedAmounts_IncludeDenominationsAndPayments() {
        let amounts = PaymentAmountEntity.suggestedAmounts(including: [85, 240])
        XCTAssertTrue(amounts.contains(50), "Common denominations must stay in the vocabulary")
        XCTAssertTrue(amounts.contains(85), "Each debt's regular payment must be sayable")
        XCTAssertTrue(amounts.contains(240))
    }

    func testSuggestedAmounts_DeduplicatedAndSorted() {
        let amounts = PaymentAmountEntity.suggestedAmounts(including: [50, 100, 50])
        XCTAssertEqual(amounts, amounts.sorted())
        XCTAssertEqual(amounts.filter { $0 == 50 }.count, 1)
    }

    func testSuggestedAmounts_DropInvalidPayments() {
        let amounts = PaymentAmountEntity.suggestedAmounts(including: [0, -10])
        XCTAssertEqual(amounts, PaymentAmountEntity.commonDenominations.sorted())
    }

    func testSuggestedEntities_IncludeActiveDebtRegularPayment() async throws {
        var paid = DebtFixtures.simpleDebt(name: "Paid", balance: 10.0, monthlyPayment: 77.0)
        tracker.save(paid)
        paid.balance = 0
        tracker.save(paid)
        tracker.save(DebtFixtures.simpleDebt(name: "Active", monthlyPayment: 123.0))

        let values = try await PaymentAmountQuery().suggestedEntities().map(\.value)
        XCTAssertTrue(values.contains(123), "Active debt's regular payment missing from Siri vocabulary")
        XCTAssertFalse(values.contains(77), "Paid-off debt's payment should not be suggested")
    }

    // MARK: - Query round trips

    func testQuery_EntitiesForIdentifiers_RoundTrip() async throws {
        let original = [PaymentAmountEntity(value: 50), PaymentAmountEntity(value: 62.5)]
        let restored = try await PaymentAmountQuery().entities(for: original.map(\.id))
        XCTAssertEqual(restored.map(\.value), [50, 62.5])
    }

    func testQuery_EntitiesForGarbageIdentifiers_Dropped() async throws {
        let restored = try await PaymentAmountQuery().entities(for: ["junk", "-5"])
        XCTAssertTrue(restored.isEmpty)
    }

    func testQuery_StringMatching_ResolvesCustomAmount() async throws {
        let matched = try await PaymentAmountQuery().entities(matching: "42.50")
        XCTAssertEqual(matched.map(\.value), [42.5])
    }

    func testQuery_StringMatching_NonNumeric_IsEmpty() async throws {
        let matched = try await PaymentAmountQuery().entities(matching: "a bunch")
        XCTAssertTrue(matched.isEmpty)
    }

    // MARK: - Display

    func testDisplayText_WholeAmount_NoCents() {
        XCTAssertEqual(PaymentAmountEntity.displayText(for: 50, locale: enUS), "$50")
    }

    func testDisplayText_FractionalAmount_ShowsCents() {
        XCTAssertEqual(PaymentAmountEntity.displayText(for: 62.5, locale: enUS), "$62.50")
    }

    func testID_Canonical() {
        XCTAssertEqual(PaymentAmountEntity(value: 50).id, "50")
        XCTAssertEqual(PaymentAmountEntity(value: 62.5).id, "62.5")
    }
}
