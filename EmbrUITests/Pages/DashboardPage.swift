//
//  DashboardPage.swift
//  EmbrUITests
//
//  Page Object for the main dashboard screen.
//

import XCTest

/// Page Object representing the main dashboard/ContentView
class DashboardPage {

    let app: XCUIApplication

    // MARK: - Elements

    var logoImage: XCUIElement {
        app.images["logo"]
    }

    var addDebtButton: XCUIElement {
        app.buttons["plus.rectangle.fill"]
    }

    var emptyStateText: XCUIElement {
        app.staticTexts["Currently you don't have any debts."]
    }

    var addFirstDebtButton: XCUIElement {
        app.buttons["Add your first debt!"]
    }

    var debtList: XCUIElement {
        app.collectionViews.firstMatch
    }

    var continueButton: XCUIElement {
        app.buttons["Continue"]
    }

    // MARK: - Initializer

    init(_ app: XCUIApplication) {
        self.app = app
    }

    // MARK: - Actions

    func tapAddDebt() {
        if addDebtButton.exists {
            addDebtButton.tap()
        } else if addFirstDebtButton.exists {
            addFirstDebtButton.tap()
        }
    }

    func tapDebtCard(named name: String) {
        app.staticTexts[name].tap()
    }

    func longPressDebtCard(named name: String) {
        app.staticTexts[name].press(forDuration: 1.0)
    }

    func dismissCelebration() {
        if continueButton.waitForExistence(timeout: 2) {
            continueButton.tap()
        }
    }

    func swipeToDeleteDebt(named name: String) {
        let cell = app.cells.containing(.staticText, identifier: name).firstMatch
        cell.swipeLeft()
    }

    // MARK: - Assertions

    func verifyEmptyState() -> Bool {
        return emptyStateText.exists || addFirstDebtButton.exists
    }

    func verifyDebtExists(named name: String) -> Bool {
        let text = app.staticTexts[name]
        if text.waitForExistence(timeout: 2) { return true }

        // The dashboard List is lazy: cards below the fold aren't in the
        // accessibility hierarchy until scrolled into view.
        for _ in 0..<3 {
            app.swipeUp()
            if text.waitForExistence(timeout: 1) { return true }
        }
        return false
    }

    func verifyDebtCount(_ count: Int) -> Bool {
        // Wait a moment for UI to update
        Thread.sleep(forTimeInterval: 0.5)
        return app.cells.count == count
    }

    func verifyCelebrationShown() -> Bool {
        return continueButton.waitForExistence(timeout: 2)
    }
}
