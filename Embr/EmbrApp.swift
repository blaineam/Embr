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
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var debtTracker: DebtTracker

    init() {
        // App Store screenshot automation (gated; never set in normal runs):
        // a demo tracker backed by an in-memory store so fictional, PII-free
        // debts render instead of (and never touch) the user's iCloud data.
        if AppScreenshotMode.isActive {
            _debtTracker = StateObject(wrappedValue: AppScreenshotMode.makeDemoTracker())
        } else {
            #if DEBUG
            // UI tests (`--uitesting`): a hermetic in-memory tracker, and none
            // of the platform side effects below — no keychain key, no rating
            // prompt, no Spotlight, no widget snapshot, no App Shortcuts.
            if let testTracker = TestingConfiguration.makeTracker() {
                _debtTracker = StateObject(wrappedValue: testTracker)
                return
            }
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
                // Never within a week of the plans.
                Task { @MainActor in
                    if PlansOffer.center.mayAskForReview { AppStoreRatingManager.shared.requestReviewIfAppropriate() }
                }
            }
            DebtTracker.dataDidChangeHandler = { debts in
                DebtSpotlightIndexer.reindex(debts)
            }

            // App Shortcuts registration happens in AppShortcutsRegistrar via
            // scenePhase — calling updateAppShortcutParameters() here races
            // linkd's first-install indexing and fails silently (9004), which
            // leaves Siri voice phrases unregistered. See AppShortcutsRegistrar.

            _debtTracker = StateObject(wrappedValue: DebtTracker.shared)
        }
    }

    var body: some Scene {
        WindowGroup {
            if AppScreenshotMode.isActive {
                // Screenshot mode: inject demo tracker, navigate to the
                // requested scene, skip Spotlight donation + App Shortcuts.
                AppScreenshotMode.rootView(debtTracker: debtTracker)
            } else {
                ContentView(debtTracker: debtTracker)
                    .task {
                        #if DEBUG
                        guard !TestingConfiguration.isUITesting else {
                            if TestingConfiguration.usesTestStore { SuiteStore.shared.start(for: debtTracker) }
                            return
                        }
                        #endif
                        // Donate debts to Spotlight and refresh widget snapshots
                        // with whatever state we launched with.
                        DebtSpotlightIndexer.reindex(DebtTracker.shared.getDebts())
                        DebtTracker.shared.refreshWidgetSnapshot()
                        SuiteStore.shared.start(for: DebtTracker.shared)
                    }
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            #if DEBUG
            guard !TestingConfiguration.isUITesting else { return }
            #endif
            if phase == .active && !AppScreenshotMode.isActive {
                DebtTracker.shared.processAutoPayments()
                // A plan can start or end while the app is closed.
                Task { await SuiteStore.shared.refresh() }
                // (Re-)register App Shortcuts with Siri every time we come
                // to the foreground, with retries that outlast linkd's
                // post-install indexing window.
                AppShortcutsRegistrar.refresh()
            }
        }
    }
}

// MARK: - App Store Screenshot Mode

/// Gated App Store screenshot flow for the iOS app. Launching with
/// `-EmbrScreenshotScene <scene>` lands on a deterministic, PII-free demo
/// screen. Reading only launch arguments keeps this side-effect-free — no
/// iCloud KVS, keychain, or real user data is touched.
///
/// Scenes:
///   dashboard   — main debt list / portfolio overview (chart + summary card)
///   payoff      — payoff projection chart in the detail sheet for the first debt
///   addpayment  — update-balance alert with the first demo debt pre-selected
enum AppScreenshotMode {
    static var isActive: Bool { scene != nil }

    /// The requested scene ("dashboard" / "payoff" / "addpayment"), if any.
    static var scene: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let flag = args.firstIndex(of: "-EmbrScreenshotScene"),
              args.indices.contains(flag + 1) else { return nil }
        return args[flag + 1]
    }

    /// Fictional, PII-free demo debts in an in-memory store (nothing persists,
    /// nothing syncs). Balances are mid-payoff for a flattering progress view.
    static func makeDemoTracker() -> DebtTracker {
        let demoDebts = [
            Debt(name: "Chase Visa",    balance: 1840,  interestRate: 22.9,
                 monthlyPayment: 220,  startingBalance: 4600,  dueDate: 15),
            Debt(name: "Auto Loan",     balance: 7350,  interestRate: 6.4,
                 monthlyPayment: 310,  startingBalance: 14200, dueDate: 1),
            Debt(name: "Student Loan",  balance: 11900, interestRate: 4.8,
                 monthlyPayment: 180,  startingBalance: 21500, dueDate: 22),
        ]
        return DebtTracker(demoDebts, store: ScreenshotKeyValueStore(), demoMode: true)
    }

    /// Root view for the requested scene.
    @MainActor
    @ViewBuilder
    static func rootView(debtTracker: DebtTracker) -> some View {
        switch scene {
        case "payoff":
            // Debt detail sheet (chart + payoff projection) for the first debt.
            // Presented as root content so it fills the full screen.
            if let first = debtTracker.debts.first {
                DebtDetailView(debt: first, debtTracker: debtTracker)
            } else {
                ContentView(debtTracker: debtTracker)
            }
        case "addpayment":
            // Update-balance flow: ContentView with the alert pre-triggered
            // for the first debt. Handled inside ContentView via environment.
            ScreenshotAddPaymentView(debtTracker: debtTracker)
        default:
            // "dashboard" and any unknown scenes → the main debt list.
            ContentView(debtTracker: debtTracker)
        }
    }
}

/// Thin wrapper that presents ContentView with the update-balance alert
/// already open for the first demo debt — used by the "addpayment" scene.
private struct ScreenshotAddPaymentView: View {
    @ObservedObject var debtTracker: DebtTracker
    @State private var showAlert = false
    @State private var debtPayment: String = ""

    var body: some View {
        ContentView(debtTracker: debtTracker)
            .onAppear { showAlert = true }
            .alert(
                "Update Balance for \(debtTracker.debts.first?.name ?? "Debt")",
                isPresented: $showAlert
            ) {
                TextField("New balance", text: $debtPayment)
                    .keyboardType(.decimalPad)
                Button("Save") { showAlert = false }
                Button("Cancel", role: .cancel) { showAlert = false }
            } message: {
                Text("Enter the updated balance for this debt.")
            }
    }
}

/// Empty in-memory `KeyValueStoreProtocol` so the screenshot demo tracker
/// loads its sample debts (no stored data to decrypt) and any writes stay in
/// memory instead of reaching `NSUbiquitousKeyValueStore`.
private final class ScreenshotKeyValueStore: KeyValueStoreProtocol {
    private var dataValues:   [String: Data]   = [:]
    private var doubleValues: [String: Double]  = [:]
    private var stringValues: [String: String]  = [:]

    @discardableResult
    func synchronize() -> Bool { true }

    func data(forKey key: String) -> Data?   { dataValues[key] }
    func set(_ data: Data?, forKey key: String) { dataValues[key] = data }

    func double(forKey key: String) -> Double { doubleValues[key] ?? 0 }
    func set(_ value: Double, forKey key: String) { doubleValues[key] = value }

    func string(forKey key: String) -> String? { stringValues[key] }
    func set(_ aString: String?, forKey key: String) { stringValues[key] = aString }

    func removeObject(forKey key: String) {
        dataValues[key] = nil
        doubleValues[key] = nil
        stringValues[key] = nil
    }
}
