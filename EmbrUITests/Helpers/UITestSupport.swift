//
//  UITestSupport.swift
//  EmbrUITests
//
//  Launching into the app's hermetic UI-test mode, plus the few waiting and
//  typing helpers every flow needs. No test sleeps: everything waits on an
//  element condition.
//

import XCTest

/// The fixtures the app seeds in UI-test mode (Shared/Testing/UITestFixtures).
enum Fixture: String {
    /// No debts.
    case empty
    /// "Sample Credit Card" $2,500 of $5,000 at $150/mo, due 15;
    /// "Sample Car Loan" $8,000 of $15,000 at $300/mo, due 1.
    case sample
    /// sample + "Old Store Card" paid off ($0 of $1,200).
    case paidoff
    /// Only "Old Store Card" at $0.
    case allpaid
    /// sample + "Gym Membership" with $20 left.
    case nearlydone
    /// sample + a saved $250 monthly extra payment.
    case extra
    /// Only "Auto Card": auto-apply on, three due dates behind ($1,000 → $700 on launch).
    case autoapply
}

/// The plan the app runs on (Shared/Testing/UITestFixtures).
enum Plan: String {
    /// Embr Plus: every flow is open.
    case plus
    /// The free plan.
    case free
    /// Starts free, then follows StoreKit's test session.
    case store
}

/// Fixed fixture identities (match UITestFixtures).
enum FixtureID {
    static let creditCard = "E3B0C442-98FC-1C14-9AFB-F4C8996FB924"
    static let carLoan = "6E340B9C-FFB3-4A1F-8B5E-2C1D9C0F7A11"
    static let oldStoreCard = "0A1B2C3D-4E5F-4061-8293-A4B5C6D7E8F9"
    static let autoCard = "A07A0A07-0000-4000-8000-000000000001"
    static let gymMembership = "5F4E3D2C-1B0A-4999-8877-665544332211"
}

extension XCUIApplication {

    /// Launch into UI-test mode with a fixture, pinned to US English so
    /// labels and currency formatting are stable.
    func launch(fixture: Fixture, plan: Plan = .plus) {
        launchArguments = [
            "--uitesting",
            "-UITestFixture", fixture.rawValue,
            "-UITestPlan", plan.rawValue,
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
        launch()
    }
}

extension XCUIElement {

    /// Any descendant (whatever its type) with this accessibility identifier.
    func anyElement(_ identifier: String) -> XCUIElement {
        descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Replace a text field's contents. Taps near the trailing edge so the
    /// caret lands after the existing text, then deletes all of it.
    func replaceText(_ text: String) {
        coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let current = (value as? String) ?? ""
        let placeholder = placeholderValue ?? ""
        let count = current == placeholder ? 0 : current.count
        if count > 0 {
            typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: count))
        }
        typeText(text)
    }

    /// Wait until the element's label satisfies `predicate` (e.g. `CONTAINS`).
    @discardableResult
    func waitForLabel(_ op: String = "CONTAINS", _ text: String, timeout: TimeInterval = 10) -> Bool {
        let predicate = NSPredicate(format: "label \(op) %@", text)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Press a button of this alert, robustly on iPad.
    ///
    /// iPad, text-field alert: about a second after the software keyboard
    /// comes up, the pointer-UI overlay (pointeruid) takes XCUITest's hit
    /// tests over the alert, so its buttons stop being hittable and taps
    /// there stop landing; and a tap caught while the alert is still moving
    /// for the keyboard gets an invalid activation point, after which
    /// XCTest's interruption handler cancels the app's own alert. So:
    ///  - a non-Cancel button with the iPad keyboard up is pressed with
    ///    Return, which submits the alert through its default action (Save);
    ///  - otherwise the button is tapped as soon as its frame sits inside
    ///    the alert and holds still between two consecutive snapshots
    ///    (a tight snapshot loop, well inside that one-second window).
    /// iPhone (no Hide-keyboard key) always takes the tap path.
    func tapAlertButton(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let keyboard = XCUIApplication().keyboards.firstMatch
        let field = textFields.firstMatch
        if label != "Cancel", field.exists, keyboard.exists, keyboard.buttons["Hide keyboard"].exists {
            field.typeText("\n")
            return
        }
        let button = buttons[label]
        var lastFrame = CGRect.null
        var settled = false
        for _ in 0..<100 where exists && button.exists {
            let frame = button.frame
            if !frame.isEmpty && self.frame.contains(frame) && frame == lastFrame {
                settled = true
                break
            }
            lastFrame = frame
        }
        XCTAssertTrue(settled, "alert button \(label) never settled inside its alert", file: file, line: line)
        button.tap()
    }

    /// Wait until the element's value equals `text`.
    @discardableResult
    func waitForValue(_ text: String, timeout: TimeInterval = 10) -> Bool {
        let predicate = NSPredicate(format: "value == %@", text)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

/// Base class: launches a fixture and fails fast.
class EmbrUITestCase: XCTestCase {
    var app: XCUIApplication!
    var dashboard: DashboardPage!
    var form: DebtFormPage!
    var detail: DetailPage!

    /// The fixture each test in the class launches with.
    var fixture: Fixture { .sample }

    /// The plan each test in the class runs on.
    var plan: Plan { .plus }

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        app.launch(fixture: fixture, plan: plan)
        dashboard = DashboardPage(app)
        form = DebtFormPage(app)
        detail = DetailPage(app)
        XCTAssertTrue(dashboard.addButton.waitForExistence(timeout: 15), "dashboard header is up")
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.orientation = .portrait
        app = nil
    }

    /// The current alert (Update Balance / Delete Debt?).
    var alert: XCUIElement { app.alerts.firstMatch }
}
