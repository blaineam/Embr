//
//  TestingConfiguration.swift
//  Embr
//
//  Configuration for UI testing. Only compiled in DEBUG builds.
//
//  `--uitesting` used to clear and seed the developer's REAL iCloud KVS with
//  data encrypted under the REAL iCloud-keychain key, and still ran the
//  rating prompt, Spotlight, App Shortcuts and the widget snapshot. It now
//  hands the app a hermetic in-memory tracker (Shared/Testing/UITestFixtures)
//  and the app skips every platform side effect — see EmbrApp.init.
//

#if DEBUG
import Foundation
import UIKit

/// Handles test configuration based on launch arguments
struct TestingConfiguration {

    /// Whether the app is running in UI test mode
    static var isUITesting: Bool { UITestFixtures.isActive }

    /// `-UITestPlan store`: the plan comes from StoreKit's test session, so a
    /// test can buy one. Any other UI test never asks the App Store.
    static var usesTestStore: Bool { UITestFixtures.planName == "store" }

    /// The hermetic tracker for a UI-test launch (nil otherwise). Also turns
    /// UIKit animations off: XCUITest's wait-for-idle otherwise stalls on
    /// context-menu and sheet transitions.
    static func makeTracker() -> DebtTracker? {
        guard let tracker = UITestFixtures.makeTracker() else { return nil }
        print("🧪 UI Testing mode enabled (fixture: \(UITestFixtures.fixtureName))")
        UIView.setAnimationsEnabled(false)
        return tracker
    }
}
#endif
