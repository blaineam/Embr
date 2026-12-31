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
        let close = app.buttons["SuiteShowcaseClose"]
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

    func testThePlansButtonOnTheMainScreenOpensThePlans() {
        let button = app.buttons["SuitePlansButton"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        picture("plans-button")
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        Thread.sleep(forTimeInterval: 3)   // the screen takes a moment to turn dark
        picture("plans-button-dark")
        button.tap()
        XCTAssertTrue(plansScreen("Every debt, all the way to zero").waitForExistence(timeout: 15))
        closePlans("Every debt, all the way to zero")
    }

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
        XCTAssertTrue(plansScreen("A finish worth cheering").waitForExistence(timeout: 15))
        picture("celebration")
        closePlans("A finish worth cheering")
        app.buttons["payoff.close"].tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 10))

        dashboard.addButton.tap()
        XCTAssertTrue(form.waitUntilShown(), "one paid off, one free place")
    }

    func testSchedulingAPaymentOpensThePlans() {
        dashboard.chooseFromContextMenu("Edit", on: dashboard.card(FixtureID.creditCard))
        XCTAssertTrue(form.waitUntilShown())
        if !form.autoApplyToggle.isHittable { app.swipeUp() }
        // iOS nests the knob in the row; a tap on the row's text changes nothing.
        let knob = form.autoApplyToggle.switches.firstMatch
        (knob.exists ? knob : form.autoApplyToggle).tap()
        XCTAssertTrue(plansScreen("Payments that log themselves").waitForExistence(timeout: 15))
        picture("schedule")
        closePlans("Payments that log themselves")
        XCTAssertEqual(form.autoApplyToggle.value as? String, "0", "it only turns on with Plus")
    }

    func testAboutSaysWhichPlanThisIs() {
        dashboard.aboutButton.tap()
        let line = app.anyElement("about.plan")
        XCTAssertTrue(line.waitForExistence(timeout: 10))
        XCTAssertEqual(line.label, "Free plan: two debts at a time, less than $30,000 in all.")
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
        XCTAssertTrue(plansScreen("Payments that log themselves").waitForExistence(timeout: 15))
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

    func testEveryPlanShowsItsPrice() {
        dashboard.aboutButton.tap()
        app.anyElement("about.seePlans").tap()
        XCTAssertTrue(plansScreen("Every debt, all the way to zero").waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["SuiteRenewalLine"].waitForLabel("CONTAINS", "14.99", timeout: 30), "Embr Plus Yearly is preselected")
        picture("store-prices")
        for (id, price) in [("plus.monthly", "1.99"), ("plus.yearly", "14.99"), ("plus.lifetime", "39.99")] {
            let offer = app.buttons["SuiteOffer.com.blaineam.Embr.\(id)"]
            XCTAssertTrue(offer.waitForLabel("CONTAINS", "$\(price)"), id)
            offer.tap()
            picture("review-\(id)")
        }
        for (tier, plans) in [("suite", [("monthly", "14.99"), ("yearly", "119.99")]),
                              ("ultimate", [("monthly", "17.99"), ("yearly", "149.99"), ("lifetime", "499.99")])] {
            openBundle(tier)
            for (period, price) in plans {
                let offer = app.buttons["SuiteOffer.com.blaineam.Embr.suite.\(tier).\(period)"]
                XCTAssertTrue(offer.waitForLabel("CONTAINS", "$\(price)"), "\(tier) \(period)")
                offer.tap()
                picture("review-suite.\(tier).\(period)")
            }
            picture("bundle-\(tier)")
            app.buttons["SuiteShowcaseBack"].tap()
        }
    }

    func testBuyingPlusSavesTheDebtThatWasWaiting() {
        dashboard.addButton.tap()
        XCTAssertTrue(form.waitUntilShown())
        form.fill(name: "Truck", balance: "45000", starting: "45000", payment: "700")
        form.saveButton.tap()
        XCTAssertTrue(plansScreen("Wherever you're starting from").waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["SuiteRenewalLine"].waitForLabel("CONTAINS", "14.99", timeout: 30))
        app.buttons["SuiteShowcaseBuy"].tap()

        XCTAssertTrue(dashboard.card(named: "Truck").waitForExistence(timeout: 30), "bought, closed and saved in one go")
        XCTAssertFalse(app.anyElement("dashboard.addMore").exists)
        dashboard.aboutButton.tap()
        XCTAssertTrue(app.anyElement("about.plan").waitForLabel("CONTAINS", "Embr Plus is active", timeout: 15))
        picture("about-plus")
    }

    /// Every bundle plan really buys and opens Embr Plus, and stays after a relaunch.
    private func buyBundle(_ tier: String, _ period: String, says line: String) {
        dashboard.aboutButton.tap()
        app.anyElement("about.seePlans").tap()
        XCTAssertTrue(app.staticTexts["SuiteRenewalLine"].waitForLabel("CONTAINS", "14.99", timeout: 30))
        openBundle(tier)
        app.buttons["SuiteOffer.com.blaineam.Embr.suite.\(tier).\(period)"].tap()
        app.buttons["SuiteShowcaseBuy"].tap()
        XCTAssertTrue(app.anyElement("about.plan").waitForLabel("CONTAINS", line, timeout: 30), "\(tier) \(period)")
        app.terminate()
        app.launch()
        dashboard.aboutButton.tap()
        XCTAssertTrue(app.anyElement("about.plan").waitForLabel("CONTAINS", line, timeout: 30), "\(tier) \(period) after a relaunch")
    }

    func testBuyingSuiteMonthly() { buyBundle("suite", "monthly", says: "Your Miller Suite membership is active") }
    func testBuyingSuiteYearly() { buyBundle("suite", "yearly", says: "Your Miller Suite membership is active") }
    func testBuyingUltimateMonthly() { buyBundle("ultimate", "monthly", says: "Your Ultimate membership is active") }
    func testBuyingUltimateYearly() { buyBundle("ultimate", "yearly", says: "Your Ultimate membership is active") }
    func testBuyingUltimateLifetime() { buyBundle("ultimate", "lifetime", says: "Ultimate Lifetime is yours") }

    private func buyPlus(_ plan: String, says line: String) {
        dashboard.aboutButton.tap()
        app.anyElement("about.seePlans").tap()
        XCTAssertTrue(app.staticTexts["SuiteRenewalLine"].waitForLabel("CONTAINS", "14.99", timeout: 30))
        app.buttons["SuiteOffer.com.blaineam.Embr.plus.\(plan)"].tap()
        app.buttons["SuiteShowcaseBuy"].tap()
        XCTAssertTrue(app.anyElement("about.plan").waitForLabel("CONTAINS", line, timeout: 30), plan)
    }

    /// The bundle cards scroll behind the pinned plan tiles, and XCUITest still calls a covered card hittable.
    private func openBundle(_ tier: String) {
        let bundle = app.buttons["SuiteBundle.\(tier)"]
        let pinned = app.buttons["SuiteOffer.com.blaineam.Embr.plus.monthly"]
        func covered() -> Bool {
            !bundle.exists || !bundle.isHittable
                || (bundle.frame.midY > pinned.frame.minY && bundle.frame.midX > pinned.frame.minX)
        }
        for _ in 0..<12 where covered() { app.swipeUp(velocity: .slow) }
        bundle.tap()
    }

    private func openPlans() {
        dashboard.aboutButton.tap()
        app.anyElement("about.seePlans").tap()
        XCTAssertTrue(app.staticTexts["SuiteRenewalLine"].waitForLabel("CONTAINS", "14.99", timeout: 30))
    }

    private func tapRestore() {
        let restore = app.buttons["SuiteShowcaseRestore"]
        for _ in 0..<8 where !restore.exists || !restore.isHittable { app.swipeUp() }
        restore.tap()
    }

    func testRestoreWithNothingBoughtStaysFree() {
        openPlans()
        tapRestore()
        let message = app.staticTexts["SuiteShowcaseMessage"]
        XCTAssertTrue(message.waitForExistence(timeout: 30))
        XCTAssertEqual(message.label, "Purchases restored.")
        app.buttons["SuiteShowcaseClose"].tap()
        XCTAssertTrue(app.anyElement("about.plan").waitForLabel("CONTAINS", "Free plan", timeout: 15))
    }

    /// Bought outside this launch, as on another device: open at the next launch, and Restore leaves it so.
    @MainActor
    func testAPlanBoughtElsewhereOpensAndRestoreKeepsIt() async throws {
        app.terminate()
        _ = try await session.buyProduct(identifier: "com.blaineam.Embr.plus.yearly")
        app.launch()
        dashboard.aboutButton.tap()
        let line = app.anyElement("about.plan")
        XCTAssertTrue(line.waitForLabel("CONTAINS", "Embr Plus is active", timeout: 30))
        app.anyElement("about.seePlans").tap()
        XCTAssertTrue(app.buttons["SuiteShowcaseClose"].waitForExistence(timeout: 15))
        tapRestore()
        app.buttons["SuiteShowcaseClose"].tap()
        XCTAssertTrue(line.waitForLabel("CONTAINS", "Embr Plus is active", timeout: 15))
    }

    func testBuyingPlusMonthly() { buyPlus("monthly", says: "Embr Plus is active") }
    func testBuyingPlusLifetime() { buyPlus("lifetime", says: "Embr Plus Lifetime is yours") }
}
