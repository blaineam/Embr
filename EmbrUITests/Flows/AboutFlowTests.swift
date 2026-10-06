//
//  AboutFlowTests.swift
//  EmbrUITests
//
//  About & Support, reachable from the header in every state. (Outbound
//  links and the rating row are not tapped.)
//

import XCTest

final class AboutFlowTests: EmbrUITestCase {
    override var fixture: Fixture { .empty }

    func testInfoButton_OpensAboutWithVersion_DoneDismisses() {
        dashboard.aboutButton.tap()

        let bar = app.navigationBars["About & Support"]
        XCTAssertTrue(bar.waitForExistence(timeout: 10))
        let version = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Version'")).firstMatch
        XCTAssertTrue(version.waitForExistence(timeout: 5))
        XCTAssertTrue(version.label.range(of: #"\d+\.\d+"#, options: .regularExpression) != nil, version.label)
        XCTAssertTrue(app.buttons["Privacy Policy"].exists)

        app.buttons["about.done"].tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 10))
        XCTAssertTrue(dashboard.emptyState.exists)
    }
}
