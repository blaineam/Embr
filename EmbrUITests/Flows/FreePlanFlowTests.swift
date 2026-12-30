//
//  FreePlanFlowTests.swift
//  EmbrUITests
//
//  The free plan: where it stops, what it says there, and that nothing
//  already in Embr is ever out of reach. Then buying Embr Plus for real,
//  with StoreKit's test session standing in for the App Store.
//
//  Every stop attaches a picture named "plans-…".
//

import StoreKitTest
import XCTest

class FreePlanTestCase: EmbrUITestCase {
    override var plan: Plan { .free }

    /// The plans screen is the Miller Suite's own; Embr's headline names the moment.
    func plansScreen(_ headline: String) -> XCUIElement { app.staticTexts[headline] }

    func closePlans(_ headline: String) {
        // The screen's own close button; the debt form underneath has one with an identifier.
        let close = app.buttons.matching(NSPredicate(format: "label == 'Close' AND identifier == ''")).firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.tap()
        XCTAssertTrue(plansScreen(headline).waitForNonExistence(timeout: 10))
    }

    func picture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "plans-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

/// The sample fixture is exactly the free plan's two debts.
final class FullFreePlanTests: FreePlanTestCase {

    func testAThirdDebtOpensThePlansAndTheDebtsStay() {
        dashboard.addButton.tap()
        XCTAssertTrue(plansScreen("Room for every debt").waitForExistence(timeout: 15))
        XCTAssertFalse(form.title.exists, "nobody fills in a form for nothing")
        picture("limit-count")
        closePlans("Room for every debt")

        XCTAssertTrue(dashboard.isListed(dashboard.card(FixtureID.creditCard)))
        let more = app.anyElement("dashboard.addMore")
        dashboard.scrollTo(more)
        XCTAssertTrue(more.exists)
        picture("dashboard-full")
        more.tap()
        XCTAssertTrue(plansScreen("Room for every debt").waitForExistence(timeout: 15))
    }

    func testPayingOneOffIsQuietAndMakesRoom() {
        dashboard.updateBalance(of: dashboard.card(FixtureID.creditCard), to: "0")
        let title = app.staticTexts["payoff.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "Sample Credit Card is paid off.")
        XCTAssertFalse(app.staticTexts["celebration.message"].exists)
        picture("payoff-note")

        app.buttons["payoff.celebrate"].tap()
        XCTAssertTrue(plansScreen("Celebrate every payoff").waitForExistence(timeout: 15))
        picture("celebration")
        closePlans("Celebrate every payoff")
        app.buttons["payoff.close"].tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 10))

        dashboard.addButton.tap()
        XCTAssertTrue(form.waitUntilShown(), "one paid off, one free place")
    }

    func testSchedulingAPaymentOpensThePlans() {
        dashboard.openContextMenu(on: dashboard.card(FixtureID.creditCard))
        app.buttons["Edit"].tap()
        XCTAssertTrue(form.waitUntilShown())
        if !form.autoApplyToggle.isHittable { app.swipeUp() }
        // iOS nests the knob in the row; a tap on the row's text changes nothing.
        let knob = form.autoApplyToggle.switches.firstMatch
        (knob.exists ? knob : form.autoApplyToggle).tap()
        XCTAssertTrue(plansScreen("Balances that keep up by themselves").waitForExistence(timeout: 15))
        picture("schedule")
        closePlans("Balances that keep up by themselves")
        XCTAssertEqual(form.autoApplyToggle.value as? String, "0", "it only turns on with Plus")
    }

    func testAboutSaysWhichPlanThisIs() {
        dashboard.aboutButton.tap()
        let line = app.anyElement("about.plan")
        XCTAssertTrue(line.waitForExistence(timeout: 10))
        XCTAssertEqual(line.label, "Free plan: two debts at a time, up to $30,000 in all.")
        app.anyElement("about.seePlans").tap()
        XCTAssertTrue(plansScreen("Every debt, all the way to zero").waitForExistence(timeout: 15))
        picture("browse")
    }
}

/// Three open debts on the free plan: what someone sees after a plan ends.
final class EndedPlanTests: FreePlanTestCase {
    override var fixture: Fixture { .nearlydone }

    func testEveryDebtStaysAndCanBeUpdated() {
        for id in [FixtureID.creditCard, FixtureID.carLoan, FixtureID.gymMembership] {
            XCTAssertTrue(dashboard.isListed(dashboard.card(id)), id)
        }
        dashboard.scrollTo(dashboard.card(FixtureID.carLoan))
        dashboard.updateBalance(of: dashboard.card(FixtureID.carLoan), to: "7000")
        XCTAssertTrue(dashboard.balance(of: dashboard.card(FixtureID.carLoan)).waitForLabel("==", "Balance $7,000.00"))
        dashboard.updateBalance(of: dashboard.card(FixtureID.carLoan), to: "14000")
        XCTAssertTrue(dashboard.balance(of: dashboard.card(FixtureID.carLoan)).waitForLabel("==", "Balance $14,000.00"))
    }
}

/// A schedule set up on Plus, now on the free plan.
final class PausedScheduleTests: FreePlanTestCase {
    override var fixture: Fixture { .autoapply }

    func testTheBalanceWaitsAndTheDetailSaysSo() {
        let card = dashboard.card(FixtureID.autoCard)
        XCTAssertTrue(dashboard.balance(of: card).waitForLabel("==", "Balance $1,000.00"), "no payment applied by itself")
        card.tap()
        XCTAssertTrue(detail.waitUntilShown())
        XCTAssertTrue(app.staticTexts["autoApply.paused"].waitForExistence(timeout: 10))
        picture("schedule-paused")
        app.buttons["autoApply.resume"].tap()
        XCTAssertTrue(plansScreen("Balances that keep up by themselves").waitForExistence(timeout: 15))
    }
}

final class FreeTotalLimitTests: FreePlanTestCase {
    override var fixture: Fixture { .empty }

    func testABigTotalOpensThePlansAndTheFormKeepsItsText() {
        dashboard.addButton.tap()
        XCTAssertTrue(form.waitUntilShown())
        form.fill(name: "Truck", balance: "45000", starting: "45000", payment: "700")
        form.saveButton.tap()
        XCTAssertTrue(plansScreen("Wherever you're starting from").waitForExistence(timeout: 15))
        picture("limit-total")
        closePlans("Wherever you're starting from")

        XCTAssertEqual(form.nameField.value as? String, "Truck")
        form.fill(balance: "29000")
        form.save()
        XCTAssertTrue(dashboard.card(named: "Truck").waitForExistence(timeout: 15))
    }
}

/// Buying, with real StoreKit calls against Suite.storekit.
final class BuyingPlusTests: FreePlanTestCase {
    override var plan: Plan { .store }
    override var fixture: Fixture { .empty }

    private var session: SKTestSession!

    override func setUpWithError() throws {
        let url = Bundle(for: Self.self).url(forResource: "Suite", withExtension: "storekit")
            ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Suite.storekit")
        session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        try super.setUpWithError()
    }

    override func tearDownWithError() throws {
        session?.clearTransactions()
        try super.tearDownWithError()
    }

    private func text(containing part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    func testEveryPlanShowsItsPrice() {
        dashboard.aboutButton.tap()
        app.anyElement("about.seePlans").tap()
        XCTAssertTrue(plansScreen("Every debt, all the way to zero").waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["SuiteRenewalLine"].waitForLabel("CONTAINS", "14.99", timeout: 30), "Embr Plus Yearly is preselected")
        picture("store-prices")
        for price in ["1.99", "14.99", "39.99", "9.99", "79.99", "17.99", "149.99", "499.99"] {
            for _ in 0..<6 where !text(containing: "$\(price)").exists { app.swipeUp(velocity: .slow) }
            XCTAssertTrue(text(containing: "$\(price)").exists, price)
        }
    }

    func testBuyingPlusSavesTheDebtThatWasWaiting() {
        dashboard.addButton.tap()
        XCTAssertTrue(form.waitUntilShown())
        form.fill(name: "Truck", balance: "45000", starting: "45000", payment: "700")
        form.saveButton.tap()
        XCTAssertTrue(plansScreen("Wherever you're starting from").waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["SuiteRenewalLine"].waitForLabel("CONTAINS", "14.99", timeout: 30))
        app.buttons["Unlock"].tap()

        XCTAssertTrue(dashboard.card(named: "Truck").waitForExistence(timeout: 30), "bought, closed and saved in one go")
        XCTAssertFalse(app.anyElement("dashboard.addMore").exists)
        dashboard.aboutButton.tap()
        XCTAssertTrue(app.anyElement("about.plan").waitForLabel("CONTAINS", "Embr Plus is active", timeout: 15))
        picture("about-plus")
    }
}
