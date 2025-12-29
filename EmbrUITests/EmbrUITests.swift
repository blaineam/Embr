//
//  EmbrUITests.swift
//  EmbrUITests
//
//  Main UI test class for basic app launch and navigation tests.
//

import XCTest

final class EmbrUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    // MARK: - Launch Tests

    func testAppLaunches() throws {
        app.launchForTesting()

        // Verify app launches without crashing
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
    }

    func testAppLaunchesWithCleanState() throws {
        app.launchForTesting(resetState: true, preloadData: false)

        // Should show empty state
        let emptyStateText = app.staticTexts["Currently you don't have any debts."]
        let addFirstDebtButton = app.buttons["Add your first debt!"]

        XCTAssertTrue(emptyStateText.exists || addFirstDebtButton.exists, "Should show empty state")
    }

    func testAppLaunchesWithPreloadedData() throws {
        app.launchForTesting(resetState: true, preloadData: true)

        // Should show debts
        Thread.sleep(forTimeInterval: 1) // Wait for data to load

        let sampleDebt = app.staticTexts["Sample Credit Card"]
        XCTAssertTrue(sampleDebt.waitForExistence(timeout: 3), "Preloaded debt should exist")
    }

    // MARK: - Basic Navigation Tests

    func testAddDebtButtonExists() throws {
        app.launchForTesting()

        let addButton = app.buttons["plus.rectangle.fill"]
        let addFirstButton = app.buttons["Add your first debt!"]

        XCTAssertTrue(addButton.exists || addFirstButton.exists, "Add debt button should exist")
    }

    // MARK: - Accessibility Tests

    @available(iOS 17.0, *)
    func testAccessibilityAudit() throws {
        app.launchForTesting(resetState: true, preloadData: true)

        Thread.sleep(forTimeInterval: 1)

        // Perform accessibility audit
        try app.performAccessibilityAudit()
    }
}
