//
//  FreePlan.swift
//  Embr
//
//  What Embr gives away, and the rules around it. No StoreKit and no UI, so
//  all of it is unit tested and shared with the watch.
//
//  Free: two debts at a time, while what's owed on them stays under the limit
//  ($30,000, or a round amount near it in the device's currency).
//  Embr Plus: any number of debts, any total, scheduled payments and the
//  payoff celebration.
//
//  The rule above the rules: a plan only ever decides about ADDING. A debt
//  that is in Embr stays visible, editable and payable for good, whatever
//  happens to a plan, to interest or to the total.
//

import Foundation

/// Whether the paid features are open on this device.
enum PlusAccess: String, Equatable {
    /// The App Store hasn't given an answer yet, or can't. Nothing is limited:
    /// only a clear no ever sets a limit, so nobody who paid is held up.
    case unknown
    case free
    case plus

    var isOpen: Bool { self != .free }
}

enum FreePlan {

    /// Debts with something left to pay. Paid-off debts don't count, so paying
    /// one off makes room for the next.
    static let debtLimit = 2

    /// Why a debt needs Embr Plus.
    enum Reason: String, Equatable, Identifiable {
        case debtCount, totalOwed
        var id: String { rawValue }
    }

    /// How long a new debt is still "being added". Raising its balance past
    /// the limit in this time counts as adding it at that balance.
    static let settlingTime: TimeInterval = 24 * 60 * 60

    // MARK: Rules

    /// What stands in the way of saving `debt` on the free plan, or nil.
    /// - Parameters:
    ///   - debts: the debts as they are now, before the save.
    ///   - limit: the most that may be owed in all; nil means no such limit.
    static func reason(toBlock debt: Debt, among debts: [Debt], access: PlusAccess,
                       limit: Double? = totalLimit(), now: Date = Date()) -> Reason? {
        guard !access.isOpen, isOwed(debt) else { return nil }

        let existing = debts.first { $0.id == debt.id }
        if let existing {
            // Already in Embr: the person records what is true, and that always saves.
            guard isSettling(existing, now: now), debt.balance > existing.balance else { return nil }
        }

        let others = debts.filter { $0.id != debt.id && isOwed($0) }
        if existing.map(isOwed) != true, others.count >= debtLimit { return .debtCount }
        if let limit, total(others) + debt.balance >= limit { return .totalOwed }
        return nil
    }

    /// What stands in the way of adding any debt at all. Asked before the
    /// form opens, so nobody fills it in for nothing.
    static func reasonToBlockAdding(to debts: [Debt], access: PlusAccess, limit: Double? = totalLimit()) -> Reason? {
        guard !access.isOpen else { return nil }
        let owed = debts.filter(isOwed)
        if owed.count >= debtLimit { return .debtCount }
        if let limit, total(owed) >= limit { return .totalOwed }
        return nil
    }

    /// Free debts still to add.
    static func debtsLeft(_ debts: [Debt]) -> Int {
        max(0, debtLimit - debts.filter(isOwed).count)
    }

    static func isOwed(_ debt: Debt) -> Bool { debt.balance > 0.01 }

    private static func total(_ debts: [Debt]) -> Double { debts.reduce(0) { $0 + $1.balance } }

    private static func isSettling(_ debt: Debt, now: Date) -> Bool {
        guard let added = debt.addedAt else { return false }
        // A clock set back reads as "just added", never as long ago.
        return now.timeIntervalSince(added) < settlingTime
    }

    // MARK: The total, in the device's currency

    /// About $30,000 in each currency, rounded up to a figure that reads well.
    /// Embr shows amounts in the device's currency without converting them, so
    /// a bare 30,000 would be about $200 in Japan. A currency that isn't
    /// listed gets no limit on the total, only the one on the count.
    private static let totals: [String: Double] = [
        "USD": 30_000, "EUR": 30_000, "GBP": 25_000, "CHF": 30_000, "CAD": 45_000, "AUD": 50_000,
        "NZD": 55_000, "SGD": 40_000, "HKD": 250_000, "TWD": 1_000_000, "CNY": 220_000, "JPY": 4_800_000,
        "KRW": 45_000_000, "INR": 2_800_000, "IDR": 520_000_000, "VND": 800_000_000, "THB": 1_050_000,
        "MYR": 130_000, "PHP": 1_800_000, "PKR": 8_500_000, "BRL": 170_000, "MXN": 600_000,
        "CLP": 30_000_000, "COP": 125_000_000, "PEN": 115_000, "ZAR": 550_000, "NGN": 48_000_000,
        "KES": 4_000_000, "EGP": 1_500_000, "SEK": 300_000, "NOK": 320_000, "DKK": 210_000,
        "ISK": 4_000_000, "PLN": 120_000, "CZK": 680_000, "HUF": 11_000_000, "RON": 140_000,
        "TRY": 1_400_000, "UAH": 1_300_000, "ILS": 110_000, "AED": 115_000, "SAR": 115_000, "QAR": 110_000,
    ]

    static func totalLimit(currencyCode: String? = Locale.current.currency?.identifier) -> Double? {
        currencyCode.flatMap { totals[$0.uppercased()] }
    }

    /// "$30,000", in the reader's own format. nil when there is no limit on the total.
    static func totalLimitText(locale: Locale = .current) -> String? {
        guard let code = locale.currency?.identifier, let limit = totalLimit(currencyCode: code) else { return nil }
        return limit.formatted(.currency(code: code).precision(.fractionLength(0)).locale(locale))
    }
}

/// The last clear answer, kept so that launching offline (or before the App
/// Store replies) starts from what was true last time.
///
/// Each iPhone and iPad keeps its own, in its own defaults. The watch has no
/// purchases of its own to read, so the iPhone leaves the answer in the same
/// iCloud store the debts sync through.
enum PlusRecord {
    static let key = "EmbrPlan"

    static func last(in defaults: UserDefaults = .standard) -> PlusAccess {
        defaults.string(forKey: key).flatMap(PlusAccess.init) ?? .unknown
    }

    static func last(in cloud: KeyValueStoreProtocol) -> PlusAccess {
        cloud.string(forKey: key).flatMap(PlusAccess.init) ?? .unknown
    }

    /// What a new tracker starts from.
    static func atLaunch(cloud: KeyValueStoreProtocol, defaults: UserDefaults) -> PlusAccess {
        #if os(watchOS)
        return last(in: cloud)
        #else
        return last(in: defaults)
        #endif
    }

    /// Keep an answer. "Not yet known" is never kept. In iCloud a yes always
    /// counts; a no only fills an empty place or takes back this device's own
    /// yes, so an iPad on another App Store account can't lock the watch.
    static func keep(_ access: PlusAccess, defaults: UserDefaults, cloud: KeyValueStoreProtocol) {
        guard access != .unknown else { return }
        let before = last(in: defaults)
        if before != access { defaults.set(access.rawValue, forKey: key) }

        let shared = last(in: cloud)
        guard shared != access else { return }
        if access == .plus || shared == .unknown || before == .plus {
            cloud.set(access.rawValue, forKey: key)
            cloud.synchronize()
        }
    }
}
