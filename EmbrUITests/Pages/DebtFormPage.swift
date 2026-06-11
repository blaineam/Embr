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
        app.textFields["debt-name-field"]
    }

    var currentBalanceField: XCUIElement {
        app.textFields["debt-current-balance-field"]
    }

    var startingBalanceField: XCUIElement {
        app.textFields["debt-starting-balance-field"]
    }

    var monthlyPaymentField: XCUIElement {
        app.textFields["debt-monthly-payment-field"]
    }

    var interestRateField: XCUIElement {
        // TextFieldDynamicWidth wraps the real TextField, so the identifier
        // may land on the container; fall back to the last field by position
        // (form order: name, current, starting, payment, interest).
        let byIdentifier = app.textFields["debt-interest-rate-field"]
        if byIdentifier.exists {
            return byIdentifier
        }
        return app.textFields.element(boundBy: 4)
    }

    // MARK: - Initializer

    init(_ app: XCUIApplication) {
        self.app = app
    }

    // MARK: - Actions

    func enterDebtName(_ name: String) {
        guard !name.isEmpty else { return }
        nameTextField.tap()
        nameTextField.typeText(name)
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
