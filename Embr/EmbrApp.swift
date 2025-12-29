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

        // Track app launch for rating prompt
        AppStoreRatingManager.shared.incrementLaunchCount()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
