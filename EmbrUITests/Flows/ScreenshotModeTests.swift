//
//  ScreenshotModeTests.swift
//  EmbrUITests
//
//  Guards the App Store screenshot rig (scripts/capture_ios_screenshots.sh
//  launches the app with `-EmbrScreenshotScene <scene>`): every scene must
//  land on its screen with the fictional demo debts from AppScreenshotMode,
//  on an in-memory store. A regression here would silently ship broken or
//  empty store screenshots.
//

import XCTest

final class ScreenshotModeTests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    private func launch(scene: String) {
        app.launchArguments = [
            "-EmbrScreenshotScene", scene,
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
        app.launch()
    }

    /// The three demo debts: $1,840 + $7,350 + $11,900 owed of
    /// $4,600 + $14,200 + $21,500, at $220 + $310 + $180 a month.
    func testDashboardScene_ShowsTheDemoDebtsAndTotals() {
        launch(scene: "dashboard")
        let dashboard = DashboardPage(app)

        XCTAssertTrue(dashboard.totalBalance.waitForExistence(timeout: 15))
        XCTAssertTrue(dashboard.totalBalance.label.contains("$21,090.00"), dashboard.totalBalance.label)
        XCTAssertTrue(dashboard.totalMonthly.label.contains("$710.00"), dashboard.totalMonthly.label)
        XCTAssertEqual(dashboard.amountPaid.label, "$19,210.00 Paid so far!")
        XCTAssertTrue(dashboard.chart.exists, "the payoff chart is in the shot")

        let visa = dashboard.card(named: "Chase Visa")
        XCTAssertTrue(visa.waitForExistence(timeout: 10))
        XCTAssertEqual(dashboard.balance(of: visa).label, "Balance $1,840.00")
        let auto = dashboard.card(named: "Auto Loan")
        XCTAssertTrue(dashboard.isListed(auto))
        XCTAssertEqual(dashboard.balance(of: auto).label, "Balance $7,350.00")
        let student = dashboard.card(named: "Student Loan")
        XCTAssertTrue(dashboard.isListed(student))
        XCTAssertEqual(dashboard.balance(of: student).label, "Balance $11,900.00")
    }

    /// The payoff scene is the first demo debt's detail, full screen.
    func testPayoffScene_ShowsTheFirstDemoDebtsDetail() {
        launch(scene: "payoff")
        let detail = DetailPage(app)

        XCTAssertTrue(detail.title.waitForExistence(timeout: 15))
        XCTAssertEqual(detail.title.label, "Debt Details")
        XCTAssertTrue(detail.remainingBalance.label.contains("$1,840.00"), detail.remainingBalance.label)
        XCTAssertTrue(detail.monthlyPayment.label.contains("$"), detail.monthlyPayment.label)
        XCTAssertTrue(detail.payoffDate.label.range(of: #"Payoff Date.*[A-Z][a-z]+ 20\d\d"#, options: .regularExpression) != nil,
                      detail.payoffDate.label)
        XCTAssertEqual(app.staticTexts.matching(identifier: "debt-card-name").firstMatch.label, "Chase Visa")
        XCTAssertFalse(app.buttons["plus.rectangle.fill"].exists, "the detail is the root, not a sheet over the dashboard")
    }

    /// The add-payment scene opens the Update Balance alert for the first
    /// demo debt over the dashboard; Save just closes it.
    func testAddPaymentScene_OpensUpdateBalanceForTheFirstDemoDebt() {
        launch(scene: "addpayment")

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 15))
        XCTAssertTrue(alert.staticTexts["Update Balance for Chase Visa"].exists)
        XCTAssertTrue(alert.staticTexts["Enter the updated balance for this debt."].exists)
        XCTAssertTrue(alert.textFields.firstMatch.exists)
        alert.buttons["Save"].tap()

        XCTAssertTrue(alert.waitForNonExistence(timeout: 10))
        let dashboard = DashboardPage(app)
        XCTAssertTrue(dashboard.totalBalance.waitForExistence(timeout: 10))
        XCTAssertTrue(dashboard.totalBalance.label.contains("$21,090.00"), "the demo data is unchanged: \(dashboard.totalBalance.label)")
    }
}
