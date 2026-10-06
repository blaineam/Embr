//
//  DeepLinkFlowTests.swift
//  EmbrUITests
//
//  Widget taps arrive as embr:// URLs. embr://debt/<uuid> must present that
//  debt's detail sheet — even when the add/edit sheet is already up — and
//  embr://summary must bring the dashboard back. The fixture debts have
//  fixed UUIDs so the links are deterministic.
//

import XCTest

final class DeepLinkFlowTests: EmbrUITestCase {

    private var creditCardIsListed: Bool { dashboard.card(FixtureID.creditCard).exists }

    private let carLoanURL = URL(string: "embr://debt/\(FixtureID.carLoan)")!

    func testDebtLink_OpensThatDebtsDetail() {
        app.open(carLoanURL)

        XCTAssertTrue(detail.waitUntilShown(), "detail sheet must open")
        XCTAssertTrue(detail.remainingBalance.label.contains("$8,000.00"), "the car loan's balance: \(detail.remainingBalance.label)")
        XCTAssertFalse(detail.remainingBalance.label.contains("$2,500.00"), "not the credit card's")
    }

    func testDebtLink_WhileAddSheetIsOpen_StillPresentsDetail() {
        dashboard.addButton.tap()
        XCTAssertTrue(form.waitUntilShown())

        app.open(carLoanURL)

        XCTAssertTrue(detail.waitUntilShown(), "the add sheet must not swallow the deep link")
        XCTAssertFalse(form.nameField.exists, "the add/edit sheet is dismissed first")
    }

    func testSummaryLink_DismissesDetail() {
        app.open(carLoanURL)
        XCTAssertTrue(detail.waitUntilShown())

        app.open(URL(string: "embr://summary")!)

        XCTAssertTrue(detail.title.waitForNonExistence(timeout: 10))
        XCTAssertTrue(dashboard.addButton.isHittable)
    }

    func testUnknownDebtLink_DoesNothing() {
        app.open(URL(string: "embr://debt/00000000-0000-0000-0000-000000000000")!)

        // Give the link the same window a real one gets, then check nothing opened.
        XCTAssertFalse(detail.title.waitForExistence(timeout: 3))
        XCTAssertTrue(dashboard.addButton.isHittable)
        XCTAssertTrue(creditCardIsListed, "dashboard unchanged")
    }
}
