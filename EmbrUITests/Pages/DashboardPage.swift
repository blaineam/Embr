//
//  DashboardPage.swift
//  EmbrUITests
//
//  Page object for ContentView (the dashboard).
//

import XCTest

final class DashboardPage {
    let app: XCUIApplication
    init(_ app: XCUIApplication) { self.app = app }

    // MARK: Header
    var addButton: XCUIElement { app.buttons["plus.rectangle.fill"] }
    var aboutButton: XCUIElement { app.buttons["info.circle"] }

    // MARK: Body
    var emptyState: XCUIElement { app.staticTexts["dashboard.emptyState"] }
    var extraPaymentButton: XCUIElement { app.buttons["dashboard.extraPayment"] }
    var chart: XCUIElement { app.anyElement("dashboard.chart") }
    var totalBalance: XCUIElement { app.anyElement("summary.totalBalance") }
    var totalMonthly: XCUIElement { app.anyElement("summary.totalMonthly") }
    var payoffDate: XCUIElement { app.anyElement("summary.payoffDate") }
    var amountPaid: XCUIElement { app.staticTexts["summary.amountPaid"] }
    var paidOffHeader: XCUIElement { app.buttons["dashboard.paidOffHeader"] }

    /// Every debt card on screen.
    var cards: XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier MATCHES %@", "debt-card-[0-9A-F-]{36}"))
    }

    /// The card for a fixture debt.
    func card(_ id: String) -> XCUIElement { app.anyElement("debt-card-\(id)") }

    /// The card whose name label is `name` (debts added during a test).
    func card(named name: String) -> XCUIElement {
        cards.containing(NSPredicate(format: "identifier == 'debt-card-name' AND label == %@", name)).firstMatch
    }

    func balance(of card: XCUIElement) -> XCUIElement { card.staticTexts["debt-card-balance"] }

    /// Scroll the dashboard list until `element` is on screen (the List is
    /// lazy, so rows below the fold don't exist until scrolled to).
    func scrollTo(_ element: XCUIElement, maxSwipes: Int = 6) {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < maxSwipes {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        // Not found going down: the row may sit ABOVE the viewport (the List is
        // lazy and drops rows that scrolled off), so walk back up as well.
        swipes = 0
        while !(element.exists && element.isHittable) && swipes < maxSwipes * 2 {
            app.swipeDown(velocity: .slow)
            swipes += 1
        }
    }

    /// Whether a card is in the list, scrolling to it if needed (on an iPad
    /// in portrait the chart pushes the second card below the fold). The
    /// card gets time to appear first: a just-saved debt reaches the list
    /// asynchronously, and on a loaded machine that took longer than a
    /// swipe-and-check pass, which then gave up too early.
    func isListed(_ card: XCUIElement) -> Bool {
        if card.waitForExistence(timeout: 15), card.isHittable { return true }
        scrollTo(card)
        return card.waitForExistence(timeout: 10)
    }

    /// Long-press a card and wait for its context menu.
    func openContextMenu(on card: XCUIElement) {
        XCTAssertTrue(card.waitForExistence(timeout: 10), "card to long-press")
        card.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Details"].waitForExistence(timeout: 10), "context menu opened")
    }

    /// Long-press the card and pick an item. On a slow simulator a tap made
    /// while the menu is still animating in is lost and the menu stays open,
    /// so an open menu gets the tap once more.
    func chooseFromContextMenu(_ item: String, on card: XCUIElement) {
        openContextMenu(on: card)
        app.buttons[item].tap()
        if !app.buttons["Details"].waitForNonExistence(timeout: 5) { app.buttons[item].tap() }
    }

    /// Context menu → Update Balance → type → Save.
    func updateBalance(of card: XCUIElement, to amount: String) {
        chooseFromContextMenu("Update Balance", on: card)
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10), "update balance alert")
        let field = alert.textFields.firstMatch
        field.typeText(amount)
        alert.tapAlertButton("Save")
        XCTAssertTrue(alert.waitForNonExistence(timeout: 10))
    }
}
