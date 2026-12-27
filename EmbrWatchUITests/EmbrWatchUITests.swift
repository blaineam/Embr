//
//  EmbrWatchUITests.swift
//  EmbrWatchUITests
//
//  The Apple Watch app on the hermetic UI-test fixtures (--uitesting
//  -UITestFixture <name>, see Shared/Testing/UITestFixtures.swift): the
//  dashboard's three states and the Log Payment flow. The Digital Crown is
//  not driven; the flow uses the -10 / +10 buttons.
//

import XCTest

private enum FixtureID {
    static let creditCard = "E3B0C442-98FC-1C14-9AFB-F4C8996FB924"
    static let carLoan = "6E340B9C-FFB3-4A1F-8B5E-2C1D9C0F7A11"
    static let gymMembership = "5F4E3D2C-1B0A-4999-8877-665544332211"
}

final class EmbrWatchUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    private func launch(_ fixture: String) {
        app.launchArguments = [
            "--uitesting",
            "-UITestFixture", fixture,
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
        app.launch()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private var logPayment: XCUIElement { element("watch.logPayment") }

    /// watchOS tucks a List's toolbar button above the first row until the
    /// list is pulled down.
    private func revealLogPayment() {
        var swipes = 0
        while !logPayment.exists && swipes < 3 {
            app.swipeDown()
            swipes += 1
        }
        XCTAssertTrue(logPayment.waitForExistence(timeout: 5), "Log Payment button")
    }

    /// Rows below the fold don't exist until scrolled to.
    private func scrollTo(_ element: XCUIElement) {
        var swipes = 0
        while !element.exists && swipes < 4 {
            app.swipeUp()
            swipes += 1
        }
    }

    private func row(_ id: String) -> XCUIElement { element("watch-debt-row-\(id)") }

    private func waitForLabel(_ element: XCUIElement, contains text: String, timeout: TimeInterval = 10) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", text), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    // MARK: - Dashboard states

    func testEmpty_ShowsNoDebtsAndDisablesLogPayment() {
        launch("empty")

        let empty = element("watch.empty")
        XCTAssertTrue(empty.waitForExistence(timeout: 20))
        XCTAssertEqual(empty.label, "No debts yet")
        XCTAssertTrue(app.staticTexts["Add debts in Embr on your iPhone. They'll sync here through iCloud."].exists)
        // Nothing to pay: the toolbar button is disabled, and watchOS may not
        // draw it at all over this screen, which does not scroll.
        XCTAssertFalse(logPayment.exists && logPayment.isEnabled, "nothing to pay")
        XCTAssertFalse(element("watch.totalRing").exists)
    }

    func testSample_ShowsTotalRingAndDebtRows() {
        launch("sample")

        let ring = element("watch.totalRing")
        XCTAssertTrue(ring.waitForExistence(timeout: 20))
        // $9,500 of $20,000 paid; $10,500 left.
        XCTAssertTrue(ring.label.range(of: #"4[78]%"#, options: .regularExpression) != nil, ring.label)
        XCTAssertTrue(ring.label.contains("$10,500 to go"), ring.label)

        let card = row(FixtureID.creditCard)
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(card.label.contains("Sample Credit Card"), card.label)
        XCTAssertTrue(card.label.contains("$2,500.00"), card.label)
        let car = row(FixtureID.carLoan)
        scrollTo(car)
        XCTAssertTrue(car.waitForExistence(timeout: 10))
        XCTAssertTrue(car.label.contains("Sample Car Loan"), car.label)
        XCTAssertTrue(car.label.contains("$8,000.00"), car.label)
        revealLogPayment()
        XCTAssertTrue(logPayment.isEnabled)
        XCTAssertFalse(element("watch.allPaidOff").exists)
    }

    func testAllPaidOff_ShowsCelebrationRowAndDisablesLogPayment() {
        launch("allpaid")

        let done = element("watch.allPaidOff")
        XCTAssertTrue(done.waitForExistence(timeout: 20))
        XCTAssertTrue(done.label.hasPrefix("All paid off!"), done.label)
        let ring = element("watch.totalRing")
        XCTAssertTrue(ring.label.contains("100%"), ring.label)
        revealLogPayment()
        XCTAssertFalse(logPayment.isEnabled)
    }

    // MARK: - Log Payment

    func testLogPayment_PickAdjustConfirm_UpdatesTheRow() {
        launch("sample")
        XCTAssertTrue(element("watch.totalRing").waitForExistence(timeout: 20))
        revealLogPayment()
        logPayment.tap()

        let pick = element("watch.pick-\(FixtureID.creditCard)")
        XCTAssertTrue(pick.waitForExistence(timeout: 10))
        XCTAssertTrue(element("watch.pick-\(FixtureID.carLoan)").exists, "both debts are payable")
        pick.tap()

        // The amount starts at the debt's monthly payment.
        let amount = element("payment-amount")
        XCTAssertTrue(amount.waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(amount, contains: "$150.00"), amount.label)
        element("watch.amount.plus10").tap()
        XCTAssertTrue(waitForLabel(amount, contains: "$160.00"), amount.label)
        element("watch.amount.minus10").tap()
        element("watch.amount.minus10").tap()
        XCTAssertTrue(waitForLabel(amount, contains: "$140.00"), amount.label)

        element("watch.confirm").tap()
        let title = element("watch.result.title")
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "Payment logged")
        XCTAssertEqual(element("watch.result.detail").label, "$140.00 → $2,360.00 left")

        element("watch.done").tap()
        let ring = element("watch.totalRing")
        XCTAssertTrue(ring.waitForExistence(timeout: 10), "back on the dashboard")
        XCTAssertTrue(waitForLabel(ring, contains: "$10,360 to go"), ring.label)
        // The pulled-down toolbar pushes the rows below the fold.
        let card = row(FixtureID.creditCard)
        scrollTo(card)
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(card, contains: "$2,360.00"), card.label)
    }

    func testLogPayment_FullBalance_ShowsPaidOff() {
        launch("nearlydone")
        XCTAssertTrue(element("watch.totalRing").waitForExistence(timeout: 20))
        revealLogPayment()
        logPayment.tap()

        let pick = element("watch.pick-\(FixtureID.gymMembership)")
        XCTAssertTrue(pick.waitForExistence(timeout: 10))
        pick.tap()

        // $40/mo suggested, capped at the $20 left.
        let amount = element("payment-amount")
        XCTAssertTrue(waitForLabel(amount, contains: "$20.00"), amount.label)
        element("watch.amount.plus10").tap()
        XCTAssertTrue(waitForLabel(amount, contains: "$20.00"), "the amount never exceeds the balance: \(amount.label)")

        element("watch.confirm").tap()
        let title = element("watch.result.title")
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "Gym Membership paid off!")
        XCTAssertEqual(element("watch.result.detail").label, "$20.00 → $0.00 left")

        element("watch.done").tap()
        let ring = element("watch.totalRing")
        XCTAssertTrue(ring.waitForExistence(timeout: 10))
        XCTAssertTrue(waitForLabel(ring, contains: "$10,500 to go"), ring.label)
        XCTAssertFalse(row(FixtureID.gymMembership).exists, "paid-off debts leave the list")
    }

    // MARK: - Screenshot scenes (scripts/capture_screenshots.sh)

    /// `-EmbrScreenshotScene payment` lands on the amount step for the first
    /// demo debt (Chase Visa, $220/mo), pushed over the demo dashboard.
    func testScreenshotPaymentScene_LandsOnTheAmountStep() {
        app.launchArguments = ["-EmbrScreenshotScene", "payment", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let amount = element("payment-amount")
        XCTAssertTrue(amount.waitForExistence(timeout: 20))
        XCTAssertTrue(waitForLabel(amount, contains: "$220.00"), amount.label)
        XCTAssertTrue(app.staticTexts["Chase Visa"].exists)
        XCTAssertTrue(element("watch.confirm").isEnabled)
    }

    /// `-EmbrScreenshotScene dashboard`: the demo ring over three demo rows.
    func testScreenshotDashboardScene_ShowsTheDemoRing() {
        app.launchArguments = ["-EmbrScreenshotScene", "dashboard", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let ring = element("watch.totalRing")
        XCTAssertTrue(ring.waitForExistence(timeout: 20))
        // $19,210 of $40,300 paid; $21,090 left.
        XCTAssertTrue(ring.label.contains("$21,090 to go"), ring.label)
        XCTAssertTrue(ring.label.range(of: #"4[78]%"#, options: .regularExpression) != nil, ring.label)
    }
}
