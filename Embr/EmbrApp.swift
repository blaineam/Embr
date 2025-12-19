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
        // Track app launch for rating prompt
        AppStoreRatingManager.shared.incrementLaunchCount()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
