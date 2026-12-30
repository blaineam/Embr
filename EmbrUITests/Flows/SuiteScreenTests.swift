//
//  SuiteScreenTests.swift
//  EmbrUITests
//
//  About & Support → Miller Suite, with StoreKit's test session standing in
//  for the App Store (Suite.storekit).
//

import StoreKitTest
import XCTest

final class SuiteScreenTests: XCTestCase {

    func testSuiteScreenShowsAllPlans() throws {
        continueAfterFailure = false
        let url = Bundle(for: Self.self).url(forResource: "Suite", withExtension: "storekit")
            ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Suite.storekit")
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true

        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch(fixture: .sample)

        let about = app.buttons["info.circle"]
        XCTAssertTrue(about.waitForExistence(timeout: 15), "dashboard header is up")
        about.tap()

        let entry = app.anyElement("about.suite")
        XCTAssertTrue(entry.waitForExistence(timeout: 30), "the row shows once the products load")
        entry.tap()

        let plans = [
            ("suite.plan.suite.monthly", "14.99"),
            ("suite.plan.suite.yearly", "119.99"),
            ("suite.plan.ultimate.monthly", "17.99"),
            ("suite.plan.ultimate.yearly", "149.99"),
            ("suite.plan.ultimate.lifetime", "499.99"),
        ]
        for (identifier, price) in plans {
            let plan = app.anyElement(identifier)
            XCTAssertTrue(plan.waitForExistence(timeout: 15), "\(identifier) is listed")
            XCTAssertTrue(plan.label.contains(price), "\(identifier) shows the StoreKit price, got \(plan.label)")
        }

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "suite-screen"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
