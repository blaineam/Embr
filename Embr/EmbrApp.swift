//
//  EmbrApp.swift
//  Embr
//
//  Created by Blaine Miller on 9/27/24.
//

import SwiftUI
import StoreKit

@main
struct EmbrApp: App {
    init() {
        #if DEBUG
        // Configure for UI testing if needed
        TestingConfiguration.configureForTesting()
        #endif

        // Initialize encryption (generates key on first launch if needed)
        _ = EncryptionManager.shared.getOrCreateKey()

        // Track app launch for rating prompt
        AppStoreRatingManager.shared.incrementLaunchCount()
    }

    var body: some Scene {
        WindowGroup {
            // Screenshot automation injects an in-memory demo tracker (no real
            // financial data); normal launches use the default iCloud-backed one.
            ContentView(debtTracker: ScreenshotMode.makeDebtTracker())
        }
    }
}
