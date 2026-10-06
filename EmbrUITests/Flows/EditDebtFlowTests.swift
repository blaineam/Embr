//
//  EditDebtFlowTests.swift
//  EmbrUITests
//
//  Editing an existing debt, from the context menu and from the detail sheet.
//

import XCTest

final class EditDebtFlowTests: EmbrUITestCase {

    private var creditCard: XCUIElement { dashboard.card(FixtureID.creditCard) }

    func testEditFromContextMenu_IsPrefilled() {
        dashboard.openContextMenu(on: creditCard)
        app.buttons["Edit"].tap()

        XCTAssertTrue(form.waitUntilShown())
        XCTAssertEqual(form.nameField.value as? String, "Sample Credit Card")
        XCTAssertEqual(form.currentBalanceField.value as? String, "2500.00")
        XCTAssertEqual(form.startingBalanceField.value as? String, "5000.00")
        XCTAssertEqual(form.paymentField.value as? String, "150.00")
        XCTAssertEqual(form.interestRateField.value as? String, "19.99")
        XCTAssertTrue(form.dueDatePicker.label.contains("15"), form.dueDatePicker.label)
    }

    func testEditNameAndBalance_UpdatesTheCard() {
        dashboard.openContextMenu(on: creditCard)
        app.buttons["Edit"].tap()
        XCTAssertTrue(form.waitUntilShown())
        form.fill(name: "Renamed Card", balance: "2000")
        form.save()

        let name = creditCard.staticTexts["debt-card-name"]
        XCTAssertTrue(name.waitForLabel("==", "Renamed Card"))
        XCTAssertEqual(dashboard.balance(of: creditCard).label, "Balance $2,000.00")
        XCTAssertFalse(app.staticTexts["Sample Credit Card"].exists)
        XCTAssertTrue(dashboard.totalBalance.label.contains("$10,000.00"), dashboard.totalBalance.label)
    }

    func testEditFromDetail_UpdatesTheCard() {
        creditCard.tap()
        XCTAssertTrue(detail.waitUntilShown())
        detail.editButton.tap()
        XCTAssertTrue(form.waitUntilShown())
        XCTAssertEqual(form.nameField.value as? String, "Sample Credit Card")
        form.fill(name: "Edited In Detail")
        form.save()
        detail.close()

        XCTAssertTrue(creditCard.staticTexts["debt-card-name"].waitForLabel("==", "Edited In Detail"))
    }
}
