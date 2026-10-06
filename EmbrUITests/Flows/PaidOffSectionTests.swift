//
//  PaidOffSectionTests.swift
//  EmbrUITests
//
//  The collapsible "Paid Off (N)" section.
//

import XCTest

final class PaidOffSectionTests: EmbrUITestCase {
    override var fixture: Fixture { .paidoff }

    func testPaidOffDebtCountsTowardsAmountPaid() {
        XCTAssertTrue(dashboard.amountPaid.waitForExistence(timeout: 10))
        // $21,200 started − $10,500 left.
        XCTAssertEqual(dashboard.amountPaid.label, "$10,700.00 Paid so far!")
        XCTAssertEqual(dashboard.cards.count, 2, "only the active debts are listed")
    }
}
