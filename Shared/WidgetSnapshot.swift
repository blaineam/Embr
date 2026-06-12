//
//  WidgetSnapshot.swift
//  Embr
//
//  A lightweight, Codable snapshot of the debt portfolio that the main app
//  (iOS) and the watch app write into the shared App Group container so the
//  WidgetKit extensions (home screen, lock screen, Smart Stack) can render
//  without needing iCloud KVS or Keychain access of their own.
//

import Foundation

/// Per-debt information needed by widgets and complications.
public struct DebtWidgetInfo: Codable, Identifiable, Equatable {
    public let id: UUID
    public let name: String
    public let balance: Double
    public let startingBalance: Double
    public let payoffDate: Date?
    public let nextPaymentAmount: Double?
    public let dueDay: Int

    public init(
        id: UUID,
        name: String,
        balance: Double,
        startingBalance: Double,
        payoffDate: Date?,
        nextPaymentAmount: Double?,
        dueDay: Int
    ) {
        self.id = id
        self.name = name
        self.balance = balance
        self.startingBalance = startingBalance
        self.payoffDate = payoffDate
        self.nextPaymentAmount = nextPaymentAmount
        self.dueDay = dueDay
    }

    /// Tolerant decode: a snapshot written by an older (or newer) app build
    /// must never strict-fail the whole complication into a dead state.
    /// Every missing field falls back to a harmless default; unknown extra
    /// fields are ignored by JSONDecoder already. Encoding stays synthesized.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? container.decodeIfPresent(UUID.self, forKey: .id)) ?? UUID()
        name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? ""
        balance = (try? container.decodeIfPresent(Double.self, forKey: .balance)) ?? 0
        startingBalance = (try? container.decodeIfPresent(Double.self, forKey: .startingBalance)) ?? 0
        payoffDate = try? container.decodeIfPresent(Date.self, forKey: .payoffDate)
        nextPaymentAmount = try? container.decodeIfPresent(Double.self, forKey: .nextPaymentAmount)
        dueDay = (try? container.decodeIfPresent(Int.self, forKey: .dueDay)) ?? 0
    }

    /// 0...1 payoff progress for this debt.
    public var progress: Double {
        guard startingBalance > 0 else { return balance <= 0 ? 1 : 0 }
        return min(max((startingBalance - balance) / startingBalance, 0), 1)
    }

    public var isPaidOff: Bool { balance <= 0.01 }

    /// The next calendar date this debt's payment is due, relative to `now`.
    /// `dueDay` is a day-of-month (1...28).
    public func nextDueDate(after now: Date = Date(), calendar: Calendar = .current) -> Date? {
        guard !isPaidOff, (1...31).contains(dueDay) else { return nil }
        var components = calendar.dateComponents([.year, .month], from: now)
        components.day = dueDay
        guard let thisMonth = calendar.date(from: components) else { return nil }
        if thisMonth >= calendar.startOfDay(for: now) {
            return thisMonth
        }
        return calendar.date(byAdding: .month, value: 1, to: thisMonth)
    }
}

/// Snapshot of the whole portfolio.
public struct WidgetSnapshot: Codable, Equatable {
    public let generatedAt: Date
    public let totalBalance: Double
    public let totalStartingBalance: Double
    public let projectedPayoffDate: Date?
    public let debts: [DebtWidgetInfo]

    public init(
        generatedAt: Date,
        totalBalance: Double,
        totalStartingBalance: Double,
        projectedPayoffDate: Date?,
        debts: [DebtWidgetInfo]
    ) {
        self.generatedAt = generatedAt
        self.totalBalance = totalBalance
        self.totalStartingBalance = totalStartingBalance
        self.projectedPayoffDate = projectedPayoffDate
        self.debts = debts
    }

    /// Tolerant decode (see `DebtWidgetInfo.init(from:)`): schema drift
    /// between the writer (app) and reader (widget extension) degrades to
    /// defaults — worst case the complication shows the empty state for one
    /// refresh cycle instead of strict-decode-failing forever. A debt entry
    /// that cannot be decoded at all is dropped rather than sinking the list.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        generatedAt = (try? container.decodeIfPresent(Date.self, forKey: .generatedAt)) ?? .distantPast
        totalBalance = (try? container.decodeIfPresent(Double.self, forKey: .totalBalance)) ?? 0
        totalStartingBalance = (try? container.decodeIfPresent(Double.self, forKey: .totalStartingBalance)) ?? 0
        projectedPayoffDate = try? container.decodeIfPresent(Date.self, forKey: .projectedPayoffDate)
        if var list = try? container.nestedUnkeyedContainer(forKey: .debts) {
            var decoded: [DebtWidgetInfo] = []
            while !list.isAtEnd {
                if let debt = try? list.decode(DebtWidgetInfo.self) {
                    decoded.append(debt)
                } else {
                    // Consume (and skip) the malformed element so the
                    // container keeps advancing instead of looping forever.
                    _ = try? list.decode(DecodableBlackhole.self)
                }
            }
            debts = decoded
        } else {
            debts = []
        }
    }

    /// 0...1 overall payoff progress.
    public var totalProgress: Double {
        guard totalStartingBalance > 0 else { return totalBalance <= 0 ? 1 : 0 }
        return min(max((totalStartingBalance - totalBalance) / totalStartingBalance, 0), 1)
    }

    public var totalPaid: Double { max(totalStartingBalance - totalBalance, 0) }

    public var activeDebts: [DebtWidgetInfo] { debts.filter { !$0.isPaidOff } }

    /// The debt whose payment comes due soonest, with its due date.
    public func nextPaymentDue(after now: Date = Date(), calendar: Calendar = .current) -> (debt: DebtWidgetInfo, dueDate: Date)? {
        let candidates: [(DebtWidgetInfo, Date)] = activeDebts.compactMap { debt in
            guard let due = debt.nextDueDate(after: now, calendar: calendar) else { return nil }
            return (debt, due)
        }
        guard let soonest = candidates.min(by: { $0.1 < $1.1 }) else { return nil }
        return (debt: soonest.0, dueDate: soonest.1)
    }
}

/// Decodes from ANY single JSON value without throwing — used to skip a
/// malformed array element while still advancing the unkeyed container.
private struct DecodableBlackhole: Decodable {
    init(from decoder: Decoder) throws {}
}

/// Reads/writes the snapshot in the shared App Group container.
/// Inject a different `UserDefaults` (e.g. an ephemeral suite) in tests.
public struct WidgetSnapshotStore {

    public static let appGroupIdentifier = "group.com.blaineam.Embr"
    public static let snapshotKey = "EmbrWidgetSnapshot"

    private let defaults: UserDefaults

    /// The store backed by the shared App Group container. `nil` defaults
    /// (e.g. missing entitlement) fall back to standard defaults so the app
    /// never traps; widgets simply see no data in that case.
    public static var shared: WidgetSnapshotStore {
        WidgetSnapshotStore(defaults: UserDefaults(suiteName: appGroupIdentifier) ?? .standard)
    }

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: Self.snapshotKey)
    }

    public func load() -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: Self.snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    public func clear() {
        defaults.removeObject(forKey: Self.snapshotKey)
    }
}
