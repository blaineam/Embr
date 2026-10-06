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

    func testTapCard_ShowsThatDebtsDetail() {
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
    }

    func testClose_ReturnsToDashboard() {
        carLoan.tap()
        XCTAssertTrue(detail.waitUntilShown())
        XCTAssertTrue(detail.remainingBalance.label.contains("$8,000.00"), detail.remainingBalance.label)
        detail.close()

        XCTAssertTrue(dashboard.addButton.isHittable)
        XCTAssertEqual(dashboard.cards.count, 2)
    }

    func testDeleteFromDetail_RemovesDebtAndDismisses() {
        creditCard.tap()
        XCTAssertTrue(detail.waitUntilShown())
        detail.deleteButton.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts["Are you sure you want to delete Sample Credit Card"].exists)
        alert.buttons["Delete"].tap()

        XCTAssertTrue(detail.title.waitForNonExistence(timeout: 10), "detail dismisses after deleting")
        XCTAssertTrue(creditCard.waitForNonExistence(timeout: 10))
        XCTAssertEqual(dashboard.cards.count, 1)
    }
}
