//
//  ContextMenuFlowTests.swift
//  EmbrUITests
//
//  The debt card's long-press menu: Details, Edit, Update Balance, Delete.
//

import XCTest

final class ContextMenuFlowTests: EmbrUITestCase {

    private var creditCard: XCUIElement { dashboard.card(FixtureID.creditCard) }

    func testLongPress_ShowsAllFourActions_DetailsOpensThatDebt() {
        dashboard.openContextMenu(on: creditCard)
        for action in ["Details", "Edit", "Update Balance", "Delete Debt"] {
            XCTAssertTrue(app.buttons[action].exists, "menu offers \(action)")
        }
        app.buttons["Details"].tap()

        XCTAssertTrue(detail.waitUntilShown())
        XCTAssertTrue(detail.remainingBalance.label.contains("$2,500.00"), detail.remainingBalance.label)
    }

    func testUpdateBalance_ChangesCardAndSummary() {
        dashboard.updateBalance(of: creditCard, to: "1500")

        XCTAssertTrue(dashboard.balance(of: creditCard).waitForLabel("==", "Balance $1,500.00"))
        XCTAssertTrue(dashboard.totalBalance.label.contains("$9,500.00"), dashboard.totalBalance.label)
        XCTAssertEqual(dashboard.amountPaid.label, "$10,500.00 Paid so far!")
    }

    /// Both alerts name the debt, and Cancel changes nothing (one launch).
    func testUpdateBalanceAndDelete_Cancel_KeepTheDebt() {
        dashboard.openContextMenu(on: creditCard)
        app.buttons["Update Balance"].tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts["Update Balance for Sample Credit Card"].exists)
        alert.textFields.firstMatch.typeText("10")
        alert.tapAlertButton("Cancel")
        XCTAssertTrue(alert.waitForNonExistence(timeout: 10))
        XCTAssertEqual(dashboard.balance(of: creditCard).label, "Balance $2,500.00")

        dashboard.openContextMenu(on: creditCard)
        app.buttons["Delete Debt"].tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts["Delete Debt?"].exists)
        XCTAssertTrue(alert.staticTexts["Are you sure you want to delete Sample Credit Card"].exists)
        alert.tapAlertButton("Cancel")
        XCTAssertTrue(alert.waitForNonExistence(timeout: 10))
        XCTAssertTrue(creditCard.exists)
        XCTAssertEqual(dashboard.balance(of: creditCard).label, "Balance $2,500.00")
        XCTAssertTrue(dashboard.isListed(dashboard.card(FixtureID.carLoan)))
    }

    func testDelete_ConfirmRemovesTheCard() {
        dashboard.openContextMenu(on: creditCard)
        app.buttons["Delete Debt"].tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        alert.tapAlertButton("Delete")

        XCTAssertTrue(creditCard.waitForNonExistence(timeout: 10))
        XCTAssertTrue(dashboard.card(FixtureID.carLoan).exists, "the other debt stays")
        XCTAssertTrue(dashboard.totalBalance.label.contains("$8,000.00"), dashboard.totalBalance.label)
    }
}
