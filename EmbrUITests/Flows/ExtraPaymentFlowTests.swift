//
//  ExtraPaymentFlowTests.swift
//  EmbrUITests
//
//  Setting an extra payment from the dashboard: the sheet saves the amount
//  and schedule, and the dashboard button switches from the pitch to the
//  "pay off at least X early" sentence for that schedule.
//

import XCTest

final class ExtraPaymentFlowTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchForTesting(resetState: true, preloadData: true)
    }

    override func tearDown() {
        app = nil
        super.tearDown()
    }

    private var pitch: XCUIElement {
        app.buttons["With extra payments, you can pay off your debts faster."]
    }

    private func sentence(_ fragment: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", fragment)).firstMatch
    }

    private func openSheetAndSave(amount: String, schedule: String?) {
        XCTAssertTrue(pitch.waitForExistence(timeout: 10), "fresh state shows the extra-payment pitch")
        pitch.tap()
        let field = app.textFields["Amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.clearAndEnterText(amount)
        if let schedule {
            app.buttons[schedule].tap()
        }
        app.navigationBars["Extra Payments"].buttons["Save"].tap()
    }

    func testMonthlyExtraPayment_ShowsImprovementSentence() {
        openSheetAndSave(amount: "250", schedule: nil)

        let text = sentence("Your extra monthly payment of $250.00")
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertTrue(text.label.contains("early"), text.label)
        XCTAssertFalse(pitch.exists)
    }

    func testQuarterlySchedule_UsesQuarterlySentence() {
        openSheetAndSave(amount: "900", schedule: "Quarterly")

        XCTAssertTrue(sentence("Your extra quarterly payment of $900.00").waitForExistence(timeout: 10))
    }

    func testCancel_DoesNotSave() {
        XCTAssertTrue(pitch.waitForExistence(timeout: 10))
        pitch.tap()
        let field = app.textFields["Amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.clearAndEnterText("500")
        app.navigationBars["Extra Payments"].buttons["Cancel"].tap()

        XCTAssertTrue(pitch.waitForExistence(timeout: 5))
        XCTAssertFalse(sentence("$500.00").exists)
    }
}
