//
//  UITestFixtures.swift
//  Embr
//
//  Hermetic UI-test mode, shared by the iOS app and the watch app. DEBUG
//  builds only: none of this is compiled into a Release build.
//
//  Launching with `--uitesting` swaps the real tracker for one that runs the
//  NORMAL persistence path (load → decrypt, save → encrypt) entirely in
//  memory: an in-memory key-value store instead of iCloud KVS, an in-memory
//  keychain instead of the iCloud keychain, a throwaway UserDefaults suite for
//  the legacy-migration read, and no widget snapshot store. Nothing a test
//  does can reach the developer's real debts, keychain or widgets, and every
//  launch starts from the same fixture.
//
//  Fixture: `-UITestFixture <name>`, one of
//    empty     no debts (default)
//    sample    "Sample Credit Card" $2,500/$5,000 + "Sample Car Loan" $8,000/$15,000
//    paidoff   sample + "Old Store Card" at $0 (the collapsible Paid Off section)
//    allpaid   only "Old Store Card" at $0 (the watch's "All paid off!" state)
//    nearlydone sample + "Gym Membership" with $20 left (a one-step payoff)
//    extra     sample + a saved $250 monthly extra payment
//    autoapply  "Auto Card" $1,000/$1,000 at $100/mo due the 15th with auto-apply on,
//               last applied 3 due dates ago (launch catches up to $700)
//
//  Plan: `-UITestPlan <name>`, one of
//    plus      Embr Plus (default, so every flow is reachable)
//    free      the free plan
//    store     starts free, then follows StoreKit's test session
//  The legacy flags still work: `--preload-sample-data` means `sample`.
//  (`--reset-state` is now implied — every launch is a fresh in-memory store.)
//

#if DEBUG
import Foundation

enum UITestFixtures {

    static let launchArgument = "--uitesting"
    static let fixtureArgument = "-UITestFixture"

    /// Whether this process was launched by the UI tests.
    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(launchArgument)
    }

    /// The requested fixture name (see the file header).
    static var fixtureName: String {
        let args = ProcessInfo.processInfo.arguments
        if let flag = args.firstIndex(of: fixtureArgument), args.indices.contains(flag + 1) {
            return args[flag + 1]
        }
        return args.contains("--preload-sample-data") ? "sample" : "empty"
    }

    static let planArgument = "-UITestPlan"

    /// The requested plan (see the file header).
    static var planName: String {
        let args = ProcessInfo.processInfo.arguments
        guard let flag = args.firstIndex(of: planArgument), args.indices.contains(flag + 1) else { return "plus" }
        return args[flag + 1]
    }

    // Fixed identities so tests can open widget deep links (embr://debt/<uuid>)
    // and find a specific card by its accessibility identifier.
    static let sampleCreditCardID = UUID(uuidString: "E3B0C442-98FC-1C14-9AFB-F4C8996FB924")!
    static let sampleCarLoanID = UUID(uuidString: "6E340B9C-FFB3-4A1F-8B5E-2C1D9C0F7A11")!
    static let oldStoreCardID = UUID(uuidString: "0A1B2C3D-4E5F-4061-8293-A4B5C6D7E8F9")!
    static let autoCardID = UUID(uuidString: "A07A0A07-0000-4000-8000-000000000001")!
    static let gymMembershipID = UUID(uuidString: "5F4E3D2C-1B0A-4999-8877-665544332211")!

    static func debts(for fixture: String) -> [Debt] {
        func debt(_ id: UUID, _ name: String, balance: Double, rate: Double, payment: Double, starting: Double, due: Int) -> Debt {
            var d = Debt(name: name, balance: balance, interestRate: rate, monthlyPayment: payment, startingBalance: starting, dueDate: due)
            d.id = id
            return d
        }
        let sample = [
            debt(sampleCreditCardID, "Sample Credit Card", balance: 2500, rate: 19.99, payment: 150, starting: 5000, due: 15),
            debt(sampleCarLoanID, "Sample Car Loan", balance: 8000, rate: 5.5, payment: 300, starting: 15000, due: 1),
        ]
        let oldStoreCard = debt(oldStoreCardID, "Old Store Card", balance: 0, rate: 24.99, payment: 0, starting: 1200, due: 10)
        switch fixture {
        case "sample", "extra": return sample
        case "paidoff": return sample + [oldStoreCard]
        case "allpaid": return [oldStoreCard]
        case "nearlydone":
            return sample + [debt(gymMembershipID, "Gym Membership", balance: 20, rate: 0, payment: 40, starting: 480, due: 5)]
        case "autoapply":
            var auto = debt(autoCardID, "Auto Card", balance: 1000, rate: 0, payment: 100, starting: 1000, due: 15)
            auto.autoApplyPayments = true
            let latest = DebtTracker.latestDueDate(onOrBefore: Date(), dueDay: 15) ?? Date()
            auto.lastAutoAppliedDate = Calendar.current.date(byAdding: .month, value: -3, to: latest)
            return [auto]
        default: return []
        }
    }

    /// The tracker for a UI-test launch, or nil for any other launch.
    static func makeTracker() -> DebtTracker? {
        guard isActive else { return nil }
        let fixture = fixtureName
        let encryption = EncryptionManager(keychain: UITestKeychain())
        let store = UITestKeyValueStore()
        // Seed the store exactly as a real save would: an encrypted debt list.
        // (Even `empty` is stored, so loading never falls through to the
        // legacy-migration reads.)
        if let data = try? encryption.encrypt(debts(for: fixture)) {
            store.set(data, forKey: "EmbrDebtsEncrypted")
        }
        if fixture == "extra" {
            store.set(250.0, forKey: "EmbrMonthlyExtraPayment")
            store.set(ExtraPaymentSchedule.monthly.rawValue, forKey: "EmbrExtraPaymentSchedule")
        }
        let suite = "com.blaineam.Embr.uitests"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return DebtTracker([], store: store, snapshotStore: nil, demoMode: false, encryption: encryption, defaults: defaults,
                           access: planName == "plus" ? .plus : .free)
    }
}

/// In-memory `KeyValueStoreProtocol` standing in for iCloud KVS.
final class UITestKeyValueStore: KeyValueStoreProtocol {
    private var values: [String: Any] = [:]

    @discardableResult
    func synchronize() -> Bool { true }

    func data(forKey key: String) -> Data? { values[key] as? Data }
    func set(_ data: Data?, forKey key: String) { values[key] = data }

    func double(forKey key: String) -> Double { values[key] as? Double ?? 0 }
    func set(_ value: Double, forKey key: String) { values[key] = value }

    func string(forKey key: String) -> String? { values[key] as? String }
    func set(_ aString: String?, forKey key: String) { values[key] = aString }

    func removeObject(forKey key: String) { values[key] = nil }
}

/// In-memory `KeychainStoring` standing in for the iCloud keychain, so the
/// encryption key a UI test mints never lands in (or reads from) the real one.
final class UITestKeychain: KeychainStoring {
    private var items: [String: Data] = [:]

    @discardableResult
    func setData(_ data: Data, forKey key: String) -> Bool {
        items[key] = data
        return true
    }

    func getData(forKey key: String) -> Data? { items[key] }

    @discardableResult
    func delete(forKey key: String) -> Bool {
        items[key] = nil
        return true
    }

    func exists(forKey key: String) -> Bool { items[key] != nil }
}
#endif
