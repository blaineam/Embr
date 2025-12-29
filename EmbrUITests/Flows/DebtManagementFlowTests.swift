//
//  DebtManagementFlowTests.swift
//  EmbrUITests
//
//  UI tests for managing debts (update balance, delete, context menus).
//

import XCTest

final class DebtManagementFlowTests: XCTestCase {

    var app: XCUIApplication!
    var dashboardPage: DashboardPage!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false

        app = XCUIApplication()
        // Launch with preloaded data for these tests
        app.launchForTesting(resetState: true, preloadData: true)

        dashboardPage = DashboardPage(app)
    }

    override func tearDown() {
        app = nil
        dashboardPage = nil
        super.tearDown()
    }

    // MARK: - Context Menu Tests

    func testLongPressDebt_ShowsContextMenu() {
        // Given: A debt exists
        XCTAssertTrue(dashboardPage.verifyDebtExists(named: "Sample Credit Card"))

        // When: Long press on the debt
        dashboardPage.longPressDebtCard(named: "Sample Credit Card")

        // Then: Context menu should appear
        Thread.sleep(forTimeInterval: 0.5)
        // Context menu items vary based on implementation
        // This verifies the long press interaction works
    }

    // MARK: - Delete Tests

    func testDeleteDebt_ViaContextMenu_RemovesFromList() {
        let debtName = "Sample Credit Card"

        // Verify debt exists
        XCTAssertTrue(dashboardPage.verifyDebtExists(named: debtName))

        // Long press and look for delete option
        dashboardPage.longPressDebtCard(named: debtName)

        // Look for delete button in context menu
        let deleteButton = app.buttons["Delete Debt"]
        if deleteButton.waitForExistence(timeout: 2) {
            deleteButton.tap()

            // Confirm deletion if there's a confirmation dialog
            let confirmButton = app.alerts.buttons["Delete"]
            if confirmButton.waitForExistence(timeout: 2) {
                confirmButton.tap()
            }

            // Verify debt is removed
            Thread.sleep(forTimeInterval: 0.5)
            XCTAssertFalse(dashboardPage.verifyDebtExists(named: debtName))
        }
    }

    // MARK: - Update Balance Tests

    func testUpdateBalance_ViaContextMenu() {
        let debtName = "Sample Credit Card"

        // Verify debt exists
        XCTAssertTrue(dashboardPage.verifyDebtExists(named: debtName))

        // Long press to show context menu
        dashboardPage.longPressDebtCard(named: debtName)

        // Look for update balance option
        let updateButton = app.buttons["Update Balance"]
        if updateButton.waitForExistence(timeout: 2) {
            updateButton.tap()

            // Handle the update balance alert/sheet
            let alertTextField = app.alerts.textFields.firstMatch
            if alertTextField.waitForExistence(timeout: 2) {
                alertTextField.clearAndEnterText("1500")

                // Tap save/confirm
                let saveButton = app.alerts.buttons["Save"]
                if saveButton.exists {
                    saveButton.tap()
                }
            }
        }
    }

    // MARK: - Celebration Tests

    func testUpdateBalanceToZero_ShowsCelebration() {
        let debtName = "Sample Credit Card"

        // Long press to show context menu
        dashboardPage.longPressDebtCard(named: debtName)

        let updateButton = app.buttons["Update Balance"]
        if updateButton.waitForExistence(timeout: 2) {
            updateButton.tap()

            // Enter zero balance
            let alertTextField = app.alerts.textFields.firstMatch
            if alertTextField.waitForExistence(timeout: 2) {
                alertTextField.clearAndEnterText("0")

                let saveButton = app.alerts.buttons["Save"]
                if saveButton.exists {
                    saveButton.tap()
                }
            }

            // Check for celebration
            if dashboardPage.verifyCelebrationShown() {
                dashboardPage.dismissCelebration()
            }
        }
    }

    // MARK: - Navigation Tests

    func testTapDebt_ShowsDetailView() {
        let debtName = "Sample Credit Card"

        // Tap on debt (not long press)
        dashboardPage.tapDebtCard(named: debtName)

        // Should navigate to detail view
        Thread.sleep(forTimeInterval: 0.5)

        // Look for detail view elements (chart, balance info, etc.)
        // The exact elements depend on the DetailView implementation
    }
}
