//
//  EmbrWatchApp.swift
//  EmbrWatch
//
//  Apple Watch companion app for Embr. Read-mostly: payoff progress rings
//  for the total portfolio and top debts, plus a single write action —
//  logging a payment from the wrist.
//
//  Sync transport: the same iCloud Key-Value Store + iCloud Keychain pipeline
//  the iPhone app uses. The watch reuses DebtTracker/EncryptionManager
//  directly; the AES key arrives via iCloud Keychain (shared keychain access
//  group), and debt data arrives via NSUbiquitousKeyValueStore. No
//  WatchConnectivity session is required, so the watch works without the
//  phone nearby.
//

import SwiftUI

@main
struct EmbrWatchApp: App {
    @StateObject private var debtTracker = DebtTracker()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                WatchDashboardView(debtTracker: debtTracker)
            }
        }
    }
}
