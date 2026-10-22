//
//  DebtFormPage.swift
//  EmbrUITests
//
//  Page object for MutatingDebtView (the add/edit debt sheet).
//

import XCTest

final class DebtFormPage {
    let app: XCUIApplication
    init(_ app: XCUIApplication) { self.app = app }

    var title: XCUIElement { app.staticTexts["form.title"] }
    var closeButton: XCUIElement { app.buttons["xmark.circle.fill"] }
    var saveButton: XCUIElement { app.buttons["checkmark.circle.fill"] }
    var nameField: XCUIElement { app.textFields["debt-name-field"] }
    var currentBalanceField: XCUIElement { app.textFields["debt-current-balance-field"] }
    var startingBalanceField: XCUIElement { app.textFields["debt-starting-balance-field"] }
    var paymentField: XCUIElement { app.textFields["debt-monthly-payment-field"] }
    var interestRateField: XCUIElement {
        // TextFieldDynamicWidth wraps the real TextField; if the identifier
        // lands on the wrapper, fall back to the fifth field (form order:
        // name, current, starting, payment, interest).
        let byIdentifier = app.textFields["debt-interest-rate-field"]
        return byIdentifier.exists ? byIdentifier : app.textFields.element(boundBy: 4)
    }
    var dueDatePicker: XCUIElement { app.buttons["form.dueDate"] }
    var autoApplyToggle: XCUIElement { app.switches["form.autoApply"] }
    var schedulePicker: XCUIElement { app.segmentedControls["form.schedule"] }

    @discardableResult
    func waitUntilShown() -> Bool {
        title.waitForExistence(timeout: 10) && saveButton.exists && closeButton.exists
    }

    func fill(name: String? = nil, balance: String? = nil, starting: String? = nil, payment: String? = nil, rate: String? = nil) {
        if let name { nameField.replaceText(name) }
        if let balance { currentBalanceField.replaceText(balance) }
        if let starting { startingBalanceField.replaceText(starting) }
        if let payment { paymentField.replaceText(payment) }
        if let rate { interestRateField.replaceText(rate) }
    }

    func save() {
        saveButton.tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 10), "form dismissed after save")
    }
}
