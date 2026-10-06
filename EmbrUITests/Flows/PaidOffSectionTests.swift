//
//  PaidOffSectionTests.swift
//  EmbrUITests
//
//  The collapsible "Paid Off (N)" section.
//

import XCTest

final class PaidOffSectionTests: EmbrUITestCase {
    override var fixture: Fixture { .paidoff }

    func testHeaderTogglesPaidOffCards() {
        let header = dashboard.paidOffHeader
        dashboard.scrollTo(header)
        XCTAssertTrue(header.exists)
        XCTAssertTrue(header.label.contains("Paid Off (1)"), header.label)

        let oldCard = dashboard.card(FixtureID.oldStoreCard)
        XCTAssertFalse(oldCard.exists, "collapsed by default")

        header.tap()
        dashboard.scrollTo(oldCard)
        XCTAssertTrue(oldCard.waitForExistence(timeout: 10), "expanded")
        XCTAssertEqual(dashboard.balance(of: oldCard).label, "Balance $0.00")
        XCTAssertEqual(oldCard.staticTexts["debt-card-name"].label, "Old Store Card")

        dashboard.scrollTo(header)
        header.tap()
        XCTAssertTrue(oldCard.waitForNonExistence(timeout: 10), "collapsed again")
    }

    func testPaidOffDebtCountsTowardsAmountPaid() {
        XCTAssertTrue(dashboard.amountPaid.waitForExistence(timeout: 10))
        // $21,200 started − $10,500 left.
        XCTAssertEqual(dashboard.amountPaid.label, "$10,700.00 Paid so far!")
        XCTAssertTrue(dashboard.card(FixtureID.creditCard).exists)
        XCTAssertFalse(dashboard.card(FixtureID.oldStoreCard).exists, "the paid-off debt is collapsed")
    }
}
