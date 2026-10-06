//
//  CelebrationFlowTests.swift
//  EmbrUITests
//
//  Paying a debt down to zero: the celebration overlay, then the debt moves
//  into the collapsible Paid Off section.
//

import XCTest

final class CelebrationFlowTests: EmbrUITestCase {

    private var creditCard: XCUIElement { dashboard.card(FixtureID.creditCard) }

    func testPayingOffOneDebt_CelebratesThenMovesToPaidOff() {
        dashboard.updateBalance(of: creditCard, to: "0")

        let message = app.staticTexts["celebration.message"]
        XCTAssertTrue(message.waitForExistence(timeout: 10), "celebration overlay")
        XCTAssertEqual(message.label, "Congratulations on your progress towards debt freedom, keep up the great work!")
        app.buttons["celebration.continue"].tap()
        XCTAssertTrue(message.waitForNonExistence(timeout: 10))

        dashboard.scrollTo(dashboard.paidOffHeader)
        XCTAssertTrue(dashboard.paidOffHeader.exists)
        XCTAssertTrue(dashboard.paidOffHeader.label.contains("Paid Off (1)"), dashboard.paidOffHeader.label)
        XCTAssertFalse(creditCard.exists, "paid-off debts are collapsed by default")
        XCTAssertTrue(dashboard.totalBalance.label.contains("$8,000.00"), dashboard.totalBalance.label)
    }

    func testPayingOffEveryDebt_ShowsDebtFreeMessage() {
        dashboard.updateBalance(of: creditCard, to: "0")
        let message = app.staticTexts["celebration.message"]
        XCTAssertTrue(message.waitForExistence(timeout: 10))
        app.buttons["celebration.continue"].tap()
        XCTAssertTrue(message.waitForNonExistence(timeout: 10))

        dashboard.updateBalance(of: dashboard.card(FixtureID.carLoan), to: "0")
        XCTAssertTrue(message.waitForExistence(timeout: 10))
        XCTAssertEqual(message.label, "You Did It!!! You're Debt Free!!!!")
    }
}
