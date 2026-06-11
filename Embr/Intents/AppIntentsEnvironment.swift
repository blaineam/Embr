//
//  AppIntentsEnvironment.swift
//  Embr
//
//  Dependency seam for App Intents. Intents resolve their DebtTracker through
//  this provider so unit tests can swap in a tracker backed by a mock store.
//

import Foundation

enum AppIntentsEnvironment {
    /// Returns the tracker intents read from and write to.
    /// Tests override this with a mock-backed tracker.
    static var trackerProvider: () -> DebtTracker = { DebtTracker.shared }

    static func tracker() -> DebtTracker {
        trackerProvider()
    }
}
