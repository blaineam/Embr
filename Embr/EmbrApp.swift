//
//  EmbrApp.swift
//  Embr
//
//  Created by Blaine Miller on 9/27/24.
//

import SwiftUI
import StoreKit
import AppIntents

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

        // Platform hooks: rating prompts on debt payoff, Spotlight donation
        // on data changes. (DebtTracker is shared with watchOS/extensions and
        // can't reference StoreKit/CoreSpotlight directly.)
        DebtTracker.significantActionHandler = {
            AppStoreRatingManager.shared.incrementSignificantActionCount()
            AppStoreRatingManager.shared.requestReviewIfAppropriate()
        }
        DebtTracker.dataDidChangeHandler = { debts in
            DebtSpotlightIndexer.reindex(debts)
        }

        // Make sure App Shortcuts phrases are registered with the system.
        EmbrAppShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            ContentView(debtTracker: DebtTracker.shared)
                .task {
                    // Donate debts to Spotlight and refresh widget snapshots
                    // with whatever state we launched with.
                    DebtSpotlightIndexer.reindex(DebtTracker.shared.getDebts())
                    DebtTracker.shared.refreshWidgetSnapshot()
                }
        }
    }
}
