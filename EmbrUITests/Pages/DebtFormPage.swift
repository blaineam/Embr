//
//  DebtFormPage.swift
//  EmbrUITests
//
//  Page Object for the debt creation/editing form.
//

import XCTest

/// Page Object representing the MutatingDebtView (add/edit debt form)
class DebtFormPage {

    let app: XCUIApplication

    // MARK: - Elements

    var closeButton: XCUIElement {
        app.buttons["xmark.circle.fill"]
    }

    var saveButton: XCUIElement {
        app.buttons["checkmark.circle.fill"]
    }

    var nameTextField: XCUIElement {
        // The placeholder text for the name field
        app.textFields["Acme bank"]
    }

    // Text fields are accessed by index since they use NumberPad
    var currentBalanceField: XCUIElement {
        app.textFields.element(boundBy: 0)
    }

    var startingBalanceField: XCUIElement {
        app.textFields.element(boundBy: 1)
    }

    var monthlyPaymentField: XCUIElement {
        app.textFields.element(boundBy: 2)
    }

    var interestRateField: XCUIElement {
        app.textFields.element(boundBy: 3)
    }

    // MARK: - Initializer

    init(_ app: XCUIApplication) {
        self.app = app
    }

    // MARK: - Actions

    func enterDebtName(_ name: String) {
        // Find the name text field (first text field or by placeholder)
        let nameField = app.textFields.firstMatch
        nameField.tap()
        nameField.typeText(name)
    }

    func enterCurrentBalance(_ balance: String) {
        currentBalanceField.tap()
        currentBalanceField.clearAndEnterText(balance)
    }

    func enterStartingBalance(_ balance: String) {
        startingBalanceField.tap()
        startingBalanceField.clearAndEnterText(balance)
    }

    func enterMonthlyPayment(_ payment: String) {
        monthlyPaymentField.tap()
        monthlyPaymentField.clearAndEnterText(payment)
    }

    func enterInterestRate(_ rate: String) {
        interestRateField.tap()
        interestRateField.clearAndEnterText(rate)
    }

    func enterDebtDetails(
        name: String,
        balance: String,
        startingBalance: String,
        monthlyPayment: String,
        interestRate: String
    ) {
        enterDebtName(name)
        enterCurrentBalance(balance)
        enterStartingBalance(startingBalance)
        enterMonthlyPayment(monthlyPayment)
        enterInterestRate(interestRate)
    }

    func selectPaymentSchedule(_ schedule: String) {
        // Look for segmented control or picker
        if let button = app.buttons[schedule].firstMatch as XCUIElement?, button.exists {
            button.tap()
        }
    }

    func save() {
        saveButton.tap()
    }

    func cancel() {
        closeButton.tap()
    }

    // MARK: - Assertions

    func verifyFormIsDisplayed() -> Bool {
        return saveButton.waitForExistence(timeout: 2) && closeButton.exists
    }
}
