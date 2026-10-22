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
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var debtTracker: DebtTracker
    @StateObject private var screenshotPaymentVM: WatchPaymentViewModel
    /// Screenshot scene "payment" starts with the payment screen pushed.
    @State private var screenshotPath: [String] =
        WatchScreenshotMode.scene == "payment" ? ["payment"] : []

    init() {
        // App Store screenshot automation (gated; never set in normal runs):
        // a demo tracker backed by an in-memory store so fictional, PII-free
        // debts render instead of (and never touch) the user's iCloud data.
        //
        // Normal runs MUST use DebtTracker.shared: it is the tracker wired to
        // WidgetSnapshotStore.shared, so debt changes get written into the
        // watch-side App Group container for the EmbrWatchWidgets
        // complications. (Build 7 regression: a bare DebtTracker() here has
        // snapshotStore == nil, so the watch never published a snapshot and
        // every complication sat in the empty state forever.)
        let tracker = WatchScreenshotMode.launchTracker()
        _debtTracker = StateObject(wrappedValue: tracker)

        let paymentVM = WatchPaymentViewModel(tracker: tracker)
        if WatchScreenshotMode.scene == "payment", let first = tracker.debts.first {
            paymentVM.select(first)   // jump straight to the crown amount step
        }
        _screenshotPaymentVM = StateObject(wrappedValue: paymentVM)
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $screenshotPath) {
                WatchDashboardView(debtTracker: debtTracker)
                    // Screenshot scene "payment": land on the add-payment
                    // screen *pushed*, exactly as a user reaches it (root
                    // presentation would draw the large nav title over the
                    // crown amount UI). Value-based on purpose: a
                    // `navigationDestination(isPresented:)` push re-created
                    // AddPaymentView on every frame under watchOS 27 — a
                    // render loop that never left the launch splash. The path
                    // is empty in normal runs, so this is inert there.
                    .navigationDestination(for: String.self) { _ in
                        AddPaymentView(viewModel: screenshotPaymentVM)
                    }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Republish the complication snapshot every time the app comes
            // forward: iCloud KVS data can have arrived while backgrounded
            // (didChangeExternally also republishes, but foreground is the
            // moment the user expects the complication to match the app).
            // No-op in screenshot mode (demo tracker has no snapshot store).
            if phase == .active {
                debtTracker.processAutoPayments()
                debtTracker.refreshWidgetSnapshot()
            }
        }
    }
}

/// Gated App Store screenshot flow for the watch app, following the iOS
/// app's launch-argument convention (`TestingConfiguration`): launching with
/// `-EmbrScreenshotScene dashboard|payment` lands on a deterministic demo
/// scene built from fictional debts. Reading only launch arguments keeps this
/// side-effect-free — no iCloud KVS, keychain, or real user data is touched.
enum WatchScreenshotMode {
    static var isActive: Bool { scene != nil }

    /// The requested scene ("dashboard" / "payment"), if any.
    static var scene: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let flag = args.firstIndex(of: "-EmbrScreenshotScene"),
              args.indices.contains(flag + 1) else { return nil }
        return args[flag + 1]
    }

    /// The tracker the watch app runs on: the in-memory demo tracker in
    /// screenshot mode, otherwise `DebtTracker.shared` (the one wired to the
    /// App Group snapshot store — see the build-7 note in `EmbrWatchApp.init`).
    static func launchTracker() -> DebtTracker {
        if isActive { return makeDemoTracker() }
        #if DEBUG
        // UI tests (`--uitesting`): the hermetic in-memory tracker from
        // Shared/Testing/UITestFixtures (no snapshot store, no iCloud).
        if let testTracker = UITestFixtures.makeTracker() { return testTracker }
        #endif
        return DebtTracker.shared
    }

    /// Fictional, PII-free demo debts in an in-memory store (nothing persists,
    /// nothing syncs). Rings land at flattering mid-payoff progress.
    static func makeDemoTracker() -> DebtTracker {
        let demoDebts = [
            Debt(name: "Chase Visa", balance: 1840, interestRate: 22.9,
                 monthlyPayment: 220, startingBalance: 4600, dueDate: 15),
            Debt(name: "Auto Loan", balance: 7350, interestRate: 6.4,
                 monthlyPayment: 310, startingBalance: 14200, dueDate: 1),
            Debt(name: "Student Loan", balance: 11900, interestRate: 4.8,
                 monthlyPayment: 180, startingBalance: 21500, dueDate: 22)
        ]
        return DebtTracker(demoDebts, store: ScreenshotKeyValueStore(), demoMode: true)
    }
}

/// Empty in-memory `KeyValueStoreProtocol` so the screenshot demo tracker
/// loads its sample debts (no stored data to decrypt) and any writes stay in
/// memory instead of reaching `NSUbiquitousKeyValueStore`.
private final class ScreenshotKeyValueStore: KeyValueStoreProtocol {
    private var dataValues: [String: Data] = [:]
    private var doubleValues: [String: Double] = [:]
    private var stringValues: [String: String] = [:]

    @discardableResult
    func synchronize() -> Bool { true }

    func data(forKey key: String) -> Data? { dataValues[key] }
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
