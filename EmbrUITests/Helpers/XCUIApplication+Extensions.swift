//
//  XCUIApplication+Extensions.swift
//  EmbrUITests
//
//  Helper extensions for UI testing.
//

import XCTest

extension XCUIApplication {

    /// Launch the app configured for UI testing with a clean state
    func launchForTesting(resetState: Bool = true, preloadData: Bool = false) {
        launchArguments = ["--uitesting"]

        if resetState {
            launchArguments.append("--reset-state")
        }

        if preloadData {
            launchArguments.append("--preload-sample-data")
        }

        launch()
    }
}

extension XCUIElement {

    /// Clear existing text and enter new text
    func clearAndEnterText(_ text: String) {
        guard let currentValue = self.value as? String, !currentValue.isEmpty else {
            self.tap()
            self.typeText(text)
            return
        }

        self.tap()

        // Select all and delete
        let deleteString = String(repeating: XCUIKeyboardKey.delete.rawValue, count: currentValue.count)
        self.typeText(deleteString)
        self.typeText(text)
    }

    /// Wait for element to exist with timeout
    func waitForExistence(timeout: TimeInterval = 5) -> Bool {
        return self.waitForExistence(timeout: timeout)
    }

    /// Tap if the element exists
    func tapIfExists(timeout: TimeInterval = 2) {
        if self.waitForExistence(timeout: timeout) {
            self.tap()
        }
    }
}
