//
//  DetailPage.swift
//  EmbrUITests
//
//  Page object for DebtDetailView (the debt detail sheet).
//

import XCTest

final class DetailPage {
    let app: XCUIApplication
    init(_ app: XCUIApplication) { self.app = app }

    var title: XCUIElement { app.staticTexts["detail.title"] }
    var closeButton: XCUIElement { app.buttons["detail.close"] }
    var remainingBalance: XCUIElement { app.anyElement("detail.remainingBalance") }
    var monthlyPayment: XCUIElement { app.anyElement("detail.monthlyPayment") }
    var payoffDate: XCUIElement { app.anyElement("detail.payoffDate") }
    var updateBalanceButton: XCUIElement { app.buttons["detail.updateBalance"] }
    var editButton: XCUIElement { app.buttons["detail.edit"] }
    var deleteButton: XCUIElement { app.buttons["detail.delete"] }

    @discardableResult
    func waitUntilShown() -> Bool { title.waitForExistence(timeout: 10) }

    func close() {
        closeButton.tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 10), "detail dismissed")
    }
}
