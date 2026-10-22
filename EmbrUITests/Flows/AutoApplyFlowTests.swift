//
//  AutoApplyFlowTests.swift
//  EmbrUITests
//
//  Per-debt auto-apply payments: the launch catch-up, the form toggle (off by
//  default), and the "why did the balance go up?" prompt that only appears for
//  balance increases on auto-apply debts.
//

import XCTest

final class AutoApplyFlowTests: EmbrUITestCase {

    override var fixture: Fixture { .autoapply }

    private var autoCard: XCUIElement { dashboard.card(FixtureID.autoCard) }

    func testLaunchCatchesUpEveryLapsedDueDate() {
        XCTAssertTrue(dashboard.balance(of: autoCard).waitForLabel("==", "Balance $700.00"))
        XCTAssertEqual(dashboard.amountPaid.label, "$300.00 Paid so far!")
    }

    func testIncrease_SpentMore_KeepsTotalPaidOff() {
        dashboard.openContextMenu(on: autoCard)
        app.buttons["Update Balance"].tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        alert.textFields.firstMatch.typeText("800")
        alert.tapAlertButton("Save")
        XCTAssertTrue(alert.waitForNonExistence(timeout: 10))

        XCTAssertTrue(app.staticTexts["Why did the balance go up?"].waitForExistence(timeout: 10))
        app.buttons["I spent more on this account"].tap()

        XCTAssertTrue(dashboard.balance(of: autoCard).waitForLabel("==", "Balance $800.00"))
        XCTAssertEqual(dashboard.amountPaid.label, "$300.00 Paid so far!")
    }

    func testIncrease_Correction_TakesBackProgress() {
        dashboard.openContextMenu(on: autoCard)
        app.buttons["Update Balance"].tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        alert.textFields.firstMatch.typeText("900")
        alert.tapAlertButton("Save")
        XCTAssertTrue(alert.waitForNonExistence(timeout: 10))

        XCTAssertTrue(app.staticTexts["Why did the balance go up?"].waitForExistence(timeout: 10))
        app.buttons["Correct the auto-applied payments"].tap()

        XCTAssertTrue(dashboard.balance(of: autoCard).waitForLabel("==", "Balance $900.00"))
        XCTAssertEqual(dashboard.amountPaid.label, "$100.00 Paid so far!")
    }

    func testDecrease_DoesNotPrompt() {
        dashboard.updateBalance(of: autoCard, to: "500")
        XCTAssertTrue(dashboard.balance(of: autoCard).waitForLabel("==", "Balance $500.00"))
        XCTAssertFalse(app.staticTexts["Why did the balance go up?"].exists)
    }

    func testDetailShowsAutoApplyNote() {
        autoCard.tap()
        XCTAssertTrue(detail.waitUntilShown())
        XCTAssertTrue(app.staticTexts["detail.autoApplyNote"].waitForExistence(timeout: 10)
                      || app.anyElement("detail.autoApplyNote").exists)
    }
}

final class AutoApplyOffByDefaultTests: EmbrUITestCase {

    func testToggleDefaultsOff_AndNoPromptForRegularDebts() {
        let card = dashboard.card(FixtureID.creditCard)
        dashboard.openContextMenu(on: card)
        app.buttons["Edit"].tap()
        XCTAssertTrue(form.waitUntilShown())
        if !form.autoApplyToggle.isHittable { app.swipeUp() }
        XCTAssertTrue(form.autoApplyToggle.waitForExistence(timeout: 10))
        XCTAssertEqual(form.autoApplyToggle.value as? String, "0")
        form.closeButton.tap()

        dashboard.updateBalance(of: card, to: "3000")
        XCTAssertFalse(app.staticTexts["Why did the balance go up?"].exists)
    }
}
