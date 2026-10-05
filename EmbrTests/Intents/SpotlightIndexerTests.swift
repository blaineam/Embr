//
//  SpotlightIndexerTests.swift
//  EmbrTests
//
//  DebtEntity is what Spotlight indexes and what Siri resolves. Its fields
//  must mirror the debt, and the searchable attributes must carry the name
//  and remaining balance so "car loan" finds the right debt.
//

import XCTest
import CoreSpotlight
@testable import Embr

final class SpotlightIndexerTests: XCTestCase {

    private let debt = Debt(name: "Honda Civic Loan", balance: 7350.25, interestRate: 6.4,
                            monthlyPayment: 310, startingBalance: 14200, dueDate: 9)

    func testEntity_MirrorsDebt() {
        let entity = DebtEntity(debt: debt)
        XCTAssertEqual(entity.id, debt.id)
        XCTAssertEqual(entity.name, "Honda Civic Loan")
        XCTAssertEqual(entity.balance, 7350.25)
        XCTAssertEqual(entity.startingBalance, 14200)
        XCTAssertEqual(entity.interestRate, 6.4)
        XCTAssertEqual(entity.monthlyPayment, 310)
        XCTAssertEqual(entity.dueDay, 9)
    }

    func testAttributeSet_CarriesNameBalanceAndKeywords() {
        let attributes = DebtEntity(debt: debt).attributeSet

        XCTAssertEqual(attributes.title, "Honda Civic Loan")
        XCTAssertTrue(attributes.contentDescription?.contains("7350.25") ?? false, attributes.contentDescription ?? "nil")
        XCTAssertEqual(attributes.keywords?.contains("Honda Civic Loan"), true)
        XCTAssertEqual(attributes.keywords?.contains("debt"), true)
    }

    func testDisplayRepresentation_SubtitleHasBalance() {
        let rep = DebtEntity(debt: debt).displayRepresentation
        let subtitle = rep.subtitle.map { String(localized: $0) } ?? ""
        XCTAssertTrue(subtitle.contains("7350.25"), subtitle)
        XCTAssertEqual(String(localized: rep.title), "Honda Civic Loan")
    }
}
