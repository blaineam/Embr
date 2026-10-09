//
//  ExtraPaymentFlowTests.swift
//  EmbrUITests
//
//  Setting an extra payment from the dashboard: the sheet saves the amount
//  and schedule, and the dashboard button switches from the pitch to the
//  "pay off at least X early" sentence for that schedule.
//

import XCTest

let extraPaymentPitch = "With extra payments, you can pay off your debts faster."

final class ExtraPaymentFlowTests: EmbrUITestCase {

    private var amountField: XCUIElement { app.textFields["extra.amount"] }

    private func openSheet() {
        XCTAssertTrue(dashboard.extraPaymentButton.waitForExistence(timeout: 10))
        dashboard.extraPaymentButton.tap()
        XCTAssertTrue(amountField.waitForExistence(timeout: 10))
        XCTAssertTrue(app.navigationBars["Extra Payments"].exists)
    }

    func testMonthlyExtraPayment_ShowsImprovementSentence() {
        XCTAssertEqual(dashboard.extraPaymentButton.label, extraPaymentPitch)
        openSheet()
        XCTAssertTrue(app.segmentedControls["extra.schedule"].buttons["Monthly"].isSelected, "no saved schedule → Monthly")
        amountField.replaceText("250")
        app.buttons["extra.save"].tap()

        XCTAssertTrue(dashboard.extraPaymentButton.waitForLabel("BEGINSWITH", "Your extra monthly payment of $250.00"))
        XCTAssertTrue(dashboard.extraPaymentButton.label.hasSuffix("early."), dashboard.extraPaymentButton.label)
        XCTAssertTrue(dashboard.totalMonthly.label.contains("$700.00"), "summary includes the extra payment: \(dashboard.totalMonthly.label)")
    }

    func testQuarterlySchedule_UsesQuarterlySentence() {
        openSheet()
        // Schedule first: with the iPad keyboard up, a tap only dismisses it.
        let quarterly = app.segmentedControls["extra.schedule"].buttons["Quarterly"]
        quarterly.tap()
        XCTAssertTrue(quarterly.isSelected)
        amountField.replaceText("900")
        app.buttons["extra.save"].tap()

        XCTAssertTrue(dashboard.extraPaymentButton.waitForLabel("BEGINSWITH", "Your extra quarterly payment of $900.00"),
                      dashboard.extraPaymentButton.label)
        // $900 a quarter is $300 a month on top of $450.
        XCTAssertTrue(dashboard.totalMonthly.label.contains("$750.00"), dashboard.totalMonthly.label)
    }

    func testCancel_DoesNotSave() {
        openSheet()
        amountField.replaceText("500")
        app.buttons["extra.cancel"].tap()

        XCTAssertTrue(amountField.waitForNonExistence(timeout: 10))
        XCTAssertEqual(dashboard.extraPaymentButton.label, extraPaymentPitch)
        XCTAssertTrue(dashboard.totalMonthly.label.contains("$450.00"), dashboard.totalMonthly.label)
    }
}

/// Starting from a saved $250/month extra payment.
final class SavedExtraPaymentTests: EmbrUITestCase {
    override var fixture: Fixture { .extra }

    /// The saved payment shows on the dashboard, and the sheet opens on the
    /// saved amount and schedule — read through the app's tracker, not
    /// straight from iCloud KVS.
    func testSavedExtraPayment_ShowsSentence_SheetPrefills() {
        XCTAssertTrue(dashboard.extraPaymentButton.waitForLabel("BEGINSWITH", "Your extra monthly payment of $250.00"))
        XCTAssertTrue(dashboard.totalMonthly.label.contains("$700.00"), dashboard.totalMonthly.label)

        dashboard.extraPaymentButton.tap()
        let field = app.textFields["extra.amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "250.00")
        XCTAssertTrue(app.segmentedControls["extra.schedule"].buttons["Monthly"].isSelected)
    }

    func testSavingZero_RestoresThePitch() {
        dashboard.extraPaymentButton.tap()
        let field = app.textFields["extra.amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        // The sheet fills the saved amount in onAppear; wait for it, or
        // replaceText can read the still-empty field, delete nothing, and
        // append (iPad, under load).
        XCTAssertTrue(field.waitForValue("250.00"), "prefilled: \(field.value ?? "nil")")
        field.replaceText("0")
        app.buttons["extra.save"].tap()

        XCTAssertTrue(dashboard.extraPaymentButton.waitForLabel("==", extraPaymentPitch))
        XCTAssertTrue(dashboard.totalMonthly.label.contains("$450.00"), dashboard.totalMonthly.label)
    }
}
