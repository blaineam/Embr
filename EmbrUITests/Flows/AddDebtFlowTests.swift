//
//  AddDebtFlowTests.swift
//  EmbrUITests
//
//  UI tests for adding debts.
//

import XCTest

final class AddDebtFlowTests: XCTestCase {

    var app: XCUIApplication!
    var dashboardPage: DashboardPage!
    var debtFormPage: DebtFormPage!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false

        app = XCUIApplication()
        app.launchForTesting(resetState: true, preloadData: false)

        dashboardPage = DashboardPage(app)
        debtFormPage = DebtFormPage(app)
    }

    override func tearDown() {
        app = nil
        dashboardPage = nil
        debtFormPage = nil
        super.tearDown()
    }

    // MARK: - Happy Path Tests

    func testAddDebt_WithValidData_AppearsOnDashboard() {
        // Given: Empty dashboard
        XCTAssertTrue(dashboardPage.verifyEmptyState(), "Dashboard should show empty state")

        // When: Add a new debt
        dashboardPage.tapAddDebt()
        XCTAssertTrue(debtFormPage.verifyFormIsDisplayed(), "Form should be displayed")

        debtFormPage.enterDebtDetails(
            name: "Test Credit Card",
            balance: "5000",
            startingBalance: "5000",
            monthlyPayment: "200",
            interestRate: "15"
        )
        debtFormPage.save()

        // Then: Debt appears on dashboard
        XCTAssertTrue(dashboardPage.verifyDebtExists(named: "Test Credit Card"), "Debt should appear on dashboard")
        XCTAssertFalse(dashboardPage.verifyEmptyState(), "Dashboard should no longer show empty state")
    }

    func testAddMultipleDebts_AllAppearOnDashboard() {
        // Add first debt
        dashboardPage.tapAddDebt()
        debtFormPage.enterDebtDetails(
            name: "Debt One",
            balance: "1000",
            startingBalance: "1000",
            monthlyPayment: "50",
            interestRate: "10"
        )
        debtFormPage.save()

        // Wait for sheet to dismiss
        Thread.sleep(forTimeInterval: 0.5)

        // Add second debt
        dashboardPage.tapAddDebt()
        debtFormPage.enterDebtDetails(
            name: "Debt Two",
            balance: "2000",
            startingBalance: "2000",
            monthlyPayment: "100",
            interestRate: "15"
        )
        debtFormPage.save()

        // Verify both debts exist
        XCTAssertTrue(dashboardPage.verifyDebtExists(named: "Debt One"))
        XCTAssertTrue(dashboardPage.verifyDebtExists(named: "Debt Two"))
    }

    // MARK: - Edge Case Tests

    func testAddDebt_CancelWithoutSaving_ReturnsToEmptyDashboard() {
        // Given: Empty dashboard
        XCTAssertTrue(dashboardPage.verifyEmptyState())

        // When: Open form, enter data, then cancel
        dashboardPage.tapAddDebt()
        debtFormPage.enterDebtDetails(
            name: "Unsaved Debt",
            balance: "1000",
            startingBalance: "1000",
            monthlyPayment: "50",
            interestRate: "10"
        )
        debtFormPage.cancel()

        // Then: Dashboard should still be empty
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(dashboardPage.verifyEmptyState())
        XCTAssertFalse(dashboardPage.verifyDebtExists(named: "Unsaved Debt"))
    }

    func testAddDebt_WithEmptyName_ShowsOnDashboard() {
        // When: Add debt without a name
        dashboardPage.tapAddDebt()
        debtFormPage.enterDebtDetails(
            name: "",
            balance: "1000",
            startingBalance: "1000",
            monthlyPayment: "50",
            interestRate: "10"
        )
        debtFormPage.save()

        // Then: Debt should appear with default name
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(dashboardPage.verifyDebtExists(named: "Unnamed Debt"))
    }

    // MARK: - Form Navigation Tests

    func testAddDebtForm_SaveButtonExists() {
        dashboardPage.tapAddDebt()

        XCTAssertTrue(debtFormPage.saveButton.exists)
    }

    func testAddDebtForm_CloseButtonExists() {
        dashboardPage.tapAddDebt()

        XCTAssertTrue(debtFormPage.closeButton.exists)
    }
}
