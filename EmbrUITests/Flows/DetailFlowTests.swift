//
//  DetailFlowTests.swift
//  EmbrUITests
//
//  The debt detail sheet: its header values and its actions.
//

import XCTest

final class DetailFlowTests: EmbrUITestCase {

    private var carLoan: XCUIElement { dashboard.card(FixtureID.carLoan) }
    private var creditCard: XCUIElement { dashboard.card(FixtureID.creditCard) }

    /// Read-only: each card opens its own debt's detail, and Close returns
    /// to the dashboard (one launch for both cards).
    func testTapCard_ShowsThatDebtsDetail_CloseReturns() {
        creditCard.tap()

        XCTAssertTrue(detail.waitUntilShown())
        XCTAssertEqual(detail.title.label, "Debt Details")
        XCTAssertTrue(detail.remainingBalance.label.contains("Remaining Balance"), detail.remainingBalance.label)
        XCTAssertTrue(detail.remainingBalance.label.contains("$2,500.00"), detail.remainingBalance.label)
        XCTAssertTrue(detail.monthlyPayment.label.contains("Monthly Payment"), detail.monthlyPayment.label)
        XCTAssertTrue(detail.monthlyPayment.label.contains("$"), detail.monthlyPayment.label)
        XCTAssertTrue(detail.payoffDate.label.range(of: #"Payoff Date.*[A-Z][a-z]+ 20\d\d"#, options: .regularExpression) != nil,
                      detail.payoffDate.label)
        XCTAssertTrue(detail.updateBalanceButton.exists)
        XCTAssertTrue(detail.editButton.exists)
        XCTAssertTrue(detail.deleteButton.exists)
        detail.close()

        dashboard.scrollTo(carLoan)
        carLoan.tap()
        XCTAssertTrue(detail.waitUntilShown())
        XCTAssertTrue(detail.remainingBalance.label.contains("$8,000.00"), detail.remainingBalance.label)
        detail.close()

        XCTAssertTrue(dashboard.addButton.isHittable)
        XCTAssertTrue(carLoan.isHittable, "back on the dashboard where the sheet was opened")
    }

    func testUpdateBalanceInDetail_RefreshesTheHeader() {
        creditCard.tap()
        XCTAssertTrue(detail.waitUntilShown())
        detail.updateBalanceButton.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        alert.textFields.firstMatch.typeText("1500")
        alert.tapAlertButton("Save")
        XCTAssertTrue(alert.waitForNonExistence(timeout: 10))

        XCTAssertTrue(detail.remainingBalance.waitForLabel("CONTAINS", "$1,500.00"),
                      "header shows the new balance: \(detail.remainingBalance.label)")
        detail.close()
        XCTAssertEqual(dashboard.balance(of: creditCard).label, "Balance $1,500.00")
    }

    func testEditInDetail_RefreshesTheHeader() {
        creditCard.tap()
        XCTAssertTrue(detail.waitUntilShown())
        detail.editButton.tap()
        XCTAssertTrue(form.waitUntilShown())
        form.fill(balance: "1200")
        form.save()

        XCTAssertTrue(detail.remainingBalance.waitForLabel("CONTAINS", "$1,200.00"),
                      "header shows the edited balance: \(detail.remainingBalance.label)")
    }

    func testDeleteFromDetail_RemovesDebtAndDismisses() {
        creditCard.tap()
        XCTAssertTrue(detail.waitUntilShown())
        detail.deleteButton.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts["Are you sure you want to delete Sample Credit Card"].exists)
        alert.tapAlertButton("Delete")

        XCTAssertTrue(detail.title.waitForNonExistence(timeout: 10), "detail dismisses after deleting")
        XCTAssertTrue(creditCard.waitForNonExistence(timeout: 10))
        XCTAssertTrue(dashboard.isListed(carLoan), "the other debt stays")
    }
}
