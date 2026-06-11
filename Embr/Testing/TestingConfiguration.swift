//
//  TestingConfiguration.swift
//  Embr
//
//  Configuration for UI testing. Only compiled in DEBUG builds.
//

#if DEBUG
import Foundation
import UIKit

/// Handles test configuration based on launch arguments
struct TestingConfiguration {

    // MARK: - Launch Arguments

    /// Whether the app is running in UI test mode
    static var isUITesting: Bool {
        CommandLine.arguments.contains("--uitesting")
    }

    /// Whether to reset all state before launching
    static var shouldResetState: Bool {
        CommandLine.arguments.contains("--reset-state")
    }

    /// Whether to preload sample data
    static var shouldPreloadSampleData: Bool {
        CommandLine.arguments.contains("--preload-sample-data")
    }

    // MARK: - Configuration

    /// Call this in the app's initialization to configure for testing
    static func configureForTesting() {
        guard isUITesting else { return }

        print("🧪 UI Testing mode enabled")

        // Disable UIKit animations so XCUITest "wait for idle" doesn't stall
        // (context menus and sheet transitions otherwise burn a 60s timeout
        // per interaction waiting for animations to settle).
        UIView.setAnimationsEnabled(false)

        if shouldResetState {
            print("🧪 Resetting all state")
            clearAllData()
        }

        if shouldPreloadSampleData {
            print("🧪 Preloading sample data")
            preloadSampleDebts()
        }
    }

    // MARK: - Private Helpers

    private static func clearAllData() {
        // Clear iCloud store (both encrypted and legacy keys)
        NSUbiquitousKeyValueStore.default.removeObject(forKey: "EmbrDebtsEncrypted")
        NSUbiquitousKeyValueStore.default.removeObject(forKey: "EmbrDebts")
        NSUbiquitousKeyValueStore.default.removeObject(forKey: "EmbrMonthlyExtraPayment")
        NSUbiquitousKeyValueStore.default.removeObject(forKey: "EmbrExtraPaymentSchedule")
        NSUbiquitousKeyValueStore.default.synchronize()

        // Clear UserDefaults
        UserDefaults.standard.removeObject(forKey: "EmbrDebts")

        // Reset app store rating manager
        AppStoreRatingManager.shared.resetForTesting()
    }

    private static func preloadSampleDebts() {
        let sampleDebts = [
            Debt(
                name: "Sample Credit Card",
                balance: 2500.0,
                interestRate: 19.99,
                monthlyPayment: 150.0,
                startingBalance: 5000.0,
                dueDate: 15
            ),
            Debt(
                name: "Sample Car Loan",
                balance: 8000.0,
                interestRate: 5.5,
                monthlyPayment: 300.0,
                startingBalance: 15000.0,
                dueDate: 1
            )
        ]

        if let encryptedData = try? EncryptionManager.shared.encrypt(sampleDebts) {
            NSUbiquitousKeyValueStore.default.set(encryptedData, forKey: "EmbrDebtsEncrypted")
            NSUbiquitousKeyValueStore.default.synchronize()
        }
    }
}
#endif
