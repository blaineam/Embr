//
//  ScreenshotSupport.swift
//  Embr
//
//  App Store screenshot automation, gated entirely behind a launch argument so
//  it is inert in normal/shipped use. When `-EmbrScreenshotMode` is passed, the
//  app runs on an in-memory key-value store seeded with realistic but entirely
//  fake demo debts — so NO real financial data, iCloud, or persisted state is
//  ever read or written for a screenshot run.
//

import Foundation

/// In-memory `KeyValueStoreProtocol` for screenshot mode — never touches iCloud
/// or UserDefaults, so nothing persists and no real data is read.
final class InMemoryKeyValueStore: KeyValueStoreProtocol {
    private var values: [String: Any] = [:]

    @discardableResult func synchronize() -> Bool { true }
    func data(forKey key: String) -> Data? { values[key] as? Data }
    func set(_ data: Data?, forKey key: String) { values[key] = data }
    func double(forKey key: String) -> Double { values[key] as? Double ?? 0 }
    func set(_ value: Double, forKey key: String) { values[key] = value }
    func string(forKey key: String) -> String? { values[key] as? String }
    func set(_ aString: String?, forKey key: String) { values[key] = aString }
    func removeObject(forKey key: String) { values.removeValue(forKey: key) }
}

enum ScreenshotMode {
    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains("-EmbrScreenshotMode")
    }

    static var scene: String {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-EmbrScreenshotScene"), i + 1 < args.count { return args[i + 1] }
        return "plan"
    }

    /// A `DebtTracker` for the current launch: real iCloud-backed normally, or an
    /// in-memory demo tracker (fake debts + an extra payment) in screenshot mode.
    static func makeDebtTracker() -> DebtTracker {
        guard isActive else { return DebtTracker() }
        let store = InMemoryKeyValueStore()
        // A tasteful extra payment so the payoff chart shows the "paying extra" win.
        store.set(350.0, forKey: "EmbrMonthlyExtraPayment")
        store.set("Monthly", forKey: "EmbrExtraPaymentSchedule")
        return DebtTracker(demoDebts(), store: store)
    }

    /// Realistic but fully fictional debts — no real balances, institutions, or PII.
    static func demoDebts() -> [Debt] {
        [
            Debt(name: "Rewards Visa", balance: 3250, interestRate: 18.5,
                 monthlyPayment: 175, startingBalance: 8500, dueDate: 15),
            Debt(name: "Auto Loan", balance: 12400, interestRate: 4.99,
                 monthlyPayment: 425, startingBalance: 22000, dueDate: 5),
            Debt(name: "Student Loan", balance: 18750, interestRate: 6.54,
                 monthlyPayment: 310, startingBalance: 30000, dueDate: 20)
        ]
    }
}
