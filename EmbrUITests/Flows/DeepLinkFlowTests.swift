//
//  DeepLinkFlowTests.swift
//  EmbrUITests
//
//  Widget taps arrive as embr:// URLs. embr://debt/<uuid> must present that
//  debt's detail sheet — even when the add/edit sheet is already up — and
//  embr://summary must bring the dashboard back. The preloaded sample debts
//  have fixed UUIDs (TestingConfiguration) so the links are deterministic.
//

import XCTest

final class DeepLinkFlowTests: XCTestCase {

    private var app: XCUIApplication!
    private var dashboard: DashboardPage!
    private var form: DebtFormPage!

    private let carLoanURL = URL(string: "embr://debt/6E340B9C-FFB3-4A1F-8B5E-2C1D9C0F7A11")!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchForTesting(resetState: true, preloadData: true)
        dashboard = DashboardPage(app)
        form = DebtFormPage(app)
        XCTAssertTrue(dashboard.verifyDebtExists(named: "Sample Car Loan"))
    }

    override func tearDown() {
        app = nil
        super.tearDown()
    }

    private var detailTitle: XCUIElement { app.staticTexts["Debt Details"] }

    func testDebtLink_OpensThatDebtsDetail() {
        app.open(carLoanURL)

        XCTAssertTrue(detailTitle.waitForExistence(timeout: 10), "detail sheet must open")
        XCTAssertTrue(app.staticTexts["Sample Car Loan"].exists)
        // The detail header's "Remaining Balance" value is the car loan's,
        // not the credit card's (en_US simulator formatting).
        XCTAssertTrue(app.staticTexts["$8,000.00"].exists, "the car loan's remaining balance is shown")
        XCTAssertFalse(app.staticTexts["$2,500.00"].exists, "not the credit card's")
        XCTAssertTrue(app.staticTexts["Payoff Date"].exists)
    }

    func testDebtLink_WhileAddSheetIsOpen_StillPresentsDetail() {
        dashboard.tapAddDebt()
        XCTAssertTrue(form.verifyFormIsDisplayed())

        app.open(carLoanURL)

        XCTAssertTrue(detailTitle.waitForExistence(timeout: 10), "the add sheet must not swallow the deep link")
        XCTAssertFalse(form.nameTextField.exists, "the add/edit sheet is dismissed first")
    }

    func testSummaryLink_DismissesDetail() {
        app.open(carLoanURL)
        XCTAssertTrue(detailTitle.waitForExistence(timeout: 10))

        app.open(URL(string: "embr://summary")!)

        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: detailTitle)
        waitForExpectations(timeout: 10)
        XCTAssertTrue(dashboard.addDebtButton.exists)
    }

    func testUnknownDebtLink_DoesNothing() {
        app.open(URL(string: "embr://debt/00000000-0000-0000-0000-000000000000")!)
        XCTAssertFalse(detailTitle.waitForExistence(timeout: 3))
        XCTAssertTrue(dashboard.addDebtButton.exists)
    }
}
