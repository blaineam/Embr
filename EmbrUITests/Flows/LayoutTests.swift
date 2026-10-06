//
//  LayoutTests.swift
//  EmbrUITests
//
//  When the window is wider than tall (iPhone landscape, iPad landscape) the
//  dashboard puts the chart on the left and the list on the right.
//

import XCTest

final class LayoutTests: EmbrUITestCase {

    func testLandscape_ChartBesideTheList() {
        XCUIDevice.shared.orientation = .landscapeLeft
        let window = app.windows.firstMatch
        let wide = NSPredicate { _, _ in window.frame.width > window.frame.height }
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: wide, object: nil)], timeout: 10), .completed,
                       "window is landscape")

        let chart = dashboard.chart
        let card = dashboard.card(FixtureID.creditCard)
        XCTAssertTrue(chart.waitForExistence(timeout: 10))
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        let side = NSPredicate { _, _ in chart.frame.maxX <= card.frame.minX }
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: side, object: nil)], timeout: 10), .completed,
                       "chart \(chart.frame) is left of the list \(card.frame)")
        XCTAssertTrue(dashboard.totalBalance.exists, "summary still shown in the wide layout")
        XCTAssertTrue(dashboard.totalBalance.frame.minX >= chart.frame.maxX, "summary sits in the list column")
    }

    func testPortrait_ChartAboveTheList() throws {
        let window = app.windows.firstMatch
        try XCTSkipIf(window.frame.width > window.frame.height, "this device is wide in portrait")
        let chart = dashboard.chart
        let card = dashboard.card(FixtureID.creditCard)
        XCTAssertTrue(chart.waitForExistence(timeout: 10))
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertLessThanOrEqual(chart.frame.maxY, card.frame.minY, "chart above the cards")
    }
}
