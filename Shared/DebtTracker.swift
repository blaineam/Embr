//
//  DebtTracker.swift
//  Embr
//
//  Created by Blaine Miller on 9/27/24.
//

import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

enum CelebrationType {
    case singleDebt
    case allDebts
}

/// The quiet line a paid-off debt gets without Embr Plus.
struct PayoffNote: Equatable, Identifiable {
    let id = UUID()
    let debtName: String
    /// Nothing is owed any more.
    let isDebtFree: Bool
}

// Legacy enum kept for backward compatibility with existing extra payment settings
enum ExtraPaymentSchedule: String, CaseIterable, Codable {
    case monthly = "Monthly"
    case biweekly = "Bi-weekly"
    case quarterly = "Quarterly"
    case annually = "Annually"
    
    var monthlyMultiplier: Double {
        switch self {
        case .monthly: return 1.0
        case .biweekly: return 26.0 / 12.0 // 26 bi-weekly periods per year / 12 months
        case .quarterly: return 1.0 / 3.0 // 4 quarters per year / 12 months
        case .annually: return 1.0 / 12.0 // 1 payment per year / 12 months
        }
    }
}

struct PredictionDataPoints {
    var chartData: [ChartPoint] = []
    var minimumDebts: [Debt] = []
    var extraDebts: [Debt] = []
}

class DebtTracker: ObservableObject {

    /// The single tracker the app processes (iOS app, App Intents, watch app)
    /// share. Wired to the real iCloud KVS and the App Group widget snapshot.
    static let shared = DebtTracker(snapshotStore: .shared)

    /// Called when a debt gets paid off ("significant action"). The iOS app
    /// hooks App Store rating prompts in here; other platforms (watchOS,
    /// extensions) leave it nil. Kept as a hook so this file has no UIKit /
    /// StoreKit dependency and stays compilable on every platform.
    static var significantActionHandler: (() -> Void)?

    /// Called whenever the debt list changes, with the new list. The iOS app
    /// uses this to (re)donate debts to Spotlight via CoreSpotlight.
    static var dataDidChangeHandler: (([Debt]) -> Void)?

    /// Seam for the WidgetKit reload that follows every snapshot write.
    /// Production keeps the default (reload all timelines); tests swap in a
    /// spy so the write→reload contract is provable without WidgetKit.
    static var widgetReloadHandler: () -> Void = {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    @Published  var debts: [Debt]
    @Published  var extraPayment: Double = 0.0
    @Published  var extraPaymentSchedule: ExtraPaymentSchedule = .monthly
    @Published var celebrationMessage: String? = nil
    @Published var showCelebration: Bool = false
    /// Set instead of the celebration when Embr Plus isn't active.
    @Published var payoffNote: PayoffNote? = nil

    /// Whether the paid features are open: scheduled payments, the
    /// celebration, and more debts than the free plan adds (FreePlan.swift).
    /// The iOS app sets it from the App Store, the watch from iCloud.
    @Published private(set) var access: PlusAccess

    /// The key-value store used for persistence (iCloud or mock for testing)
    private let store: KeyValueStoreProtocol

    /// Where widget/complication snapshots get written (nil in unit tests
    /// that don't exercise widgets, so tests stay hermetic).
    /// (Internal, not private, so tests can guard the build-7 regression:
    /// the watch app's tracker must have one.)
    let snapshotStore: WidgetSnapshotStore?

    /// Encrypts/decrypts the persisted debt list. Always `.shared` in
    /// production; tests inject one backed by an in-memory keychain.
    private let encryption: EncryptionManager

    /// Where pre-iCloud builds kept the plaintext debt list (migration only).
    private let defaults: UserDefaults

    /// True when the store holds an encrypted payload this device could not
    /// read (key not synced yet, locked keychain, newer schema). While set,
    /// nothing is written to the store: persisting the in-memory list would
    /// replace the user's real data with a partial one.
    private var unreadablePayload = false

    /// Whether a save would actually reach the store right now.
    var canPersist: Bool {
        checkStoredPayload()
        return !unreadablePayload && encryption.canEncrypt
    }

    /// Before anything is saved: make sure the stored payload has been read.
    private func checkStoredPayload() {
        if !unreadablePayload, encryption.hasNoKeyYet, let data = store.data(forKey: debtsKey), encryption.isEncrypted(data) {
            unreadablePayload = true
        }
        if unreadablePayload { recoverUnreadablePayload() }
    }

    /// Storage key for encrypted debt data
    private let debtsKey = "EmbrDebtsEncrypted"

    /// Legacy storage key for unencrypted debt data (for migration)
    private let legacyDebtsKey = "EmbrDebts"

    /// - Parameter access: a fixed starting answer for tests; nil starts from
    ///   the last one kept.
    /// - Parameter demoMode: `true` only for the screenshot/demo rigs. In demo
    ///   mode `sampleDebts` ARE the data: nothing is loaded from the store and
    ///   no iCloud KVS notification is observed. Callers that inject a test
    ///   double must leave this `false` so the normal persistence path runs.
    init(_ sampleDebts: [Debt] = [], store: KeyValueStoreProtocol = NSUbiquitousKeyValueStore.default, snapshotStore: WidgetSnapshotStore? = nil, demoMode: Bool = false, encryption: EncryptionManager = .shared, defaults: UserDefaults = .standard, access: PlusAccess? = nil) {
        // Only the real store has a kept answer; test doubles start open.
        self.access = access ?? (store is NSUbiquitousKeyValueStore ? PlusRecord.atLaunch(cloud: store, defaults: defaults) : .unknown)
        self.store = store
        self.snapshotStore = snapshotStore
        self.encryption = encryption
        self.defaults = defaults

        // Initialize extraPayment and extraPaymentSchedule from store
        self.extraPayment = store.double(forKey: "EmbrMonthlyExtraPayment")
        let scheduleString = store.string(forKey: "EmbrExtraPaymentSchedule") ?? ""
        self.extraPaymentSchedule = ExtraPaymentSchedule(rawValue: scheduleString) ?? .monthly

        // In screenshot/demo mode, skip all persistent-storage loading —
        // sampleDebts ARE the data.
        if demoMode {
            debts = sampleDebts
        } else {
            store.synchronize()
            defaults.synchronize()

            // Try to load encrypted data first
            if let encryptedData = store.data(forKey: debtsKey) {
                do {
                    debts = try encryption.decrypt(encryptedData, as: [Debt].self)
                } catch {
                    #if DEBUG
                    print("[DebtTracker] Failed to decrypt data: \(error)")
                    #endif
                    unreadablePayload = encryption.isEncrypted(encryptedData)
                    debts = sampleDebts
                }
            }
            // Migration: Check for unencrypted data in iCloud
            else if let legacyData = store.data(forKey: legacyDebtsKey) {
                do {
                    debts = try PropertyListDecoder().decode([Debt].self, from: legacyData)
                    // Migrate to encrypted storage
                    migrateToEncrypted()
                    #if DEBUG
                    print("[DebtTracker] Migrated iCloud data to encrypted storage")
                    #endif
                } catch {
                    #if DEBUG
                    print("[DebtTracker] Failed to decode legacy iCloud data: \(error)")
                    #endif
                    debts = sampleDebts
                }
            }
            // Migration: Check for unencrypted data in UserDefaults
            else if let legacyData = defaults.data(forKey: legacyDebtsKey) {
                do {
                    debts = try PropertyListDecoder().decode([Debt].self, from: legacyData)
                    // Migrate to encrypted storage
                    migrateToEncrypted()
                    #if DEBUG
                    print("[DebtTracker] Migrated UserDefaults data to encrypted storage")
                    #endif
                } catch {
                    #if DEBUG
                    print("[DebtTracker] Failed to decode legacy UserDefaults data: \(error)")
                    #endif
                    debts = sampleDebts
                }
            } else {
                debts = sampleDebts
            }
        }

        // Only subscribe to iCloud KVS notifications in normal (non-demo) mode.
        // In demo mode the store is in-memory; subscribing with object:nil
        // would still fire on NSUbiquitousKeyValueStore.default changes and
        // overwrite the demo debts with the user's real debt names.
        guard !demoMode else { return }

        // Catch up any due dates that lapsed while the app wasn't running.
        processAutoPayments()

        // The remaining wiring only makes sense against the real iCloud-backed
        // store: the notification is posted by NSUbiquitousKeyValueStore, and
        // automatic key rotation re-encrypts genuinely persisted data. Injected
        // test doubles get the full load/save path above but stay hermetic —
        // no NotificationCenter registration, no keychain key rotation.
        guard store is NSUbiquitousKeyValueStore else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(notificationFromCloud(notification:)), name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil)

        // Check for automatic key rotation after loading data
        performKeyRotationIfNeeded()
    }

    // MARK: - Embr Plus

    /// A new answer from the App Store (iOS). An unknown answer changes nothing.
    public func apply(access answer: PlusAccess) {
        guard answer != .unknown else { return }
        PlusRecord.keep(answer, defaults: defaults, cloud: store)
        adopt(access: answer)
    }

    private func adopt(access answer: PlusAccess) {
        guard answer != access else { return }
        access = answer
        // Scheduled payments pick up where they stopped, due date by due date.
        guard answer == .plus else { return }
        processAutoPayments()
        // Someone who chose Plus to celebrate a payoff gets that celebration.
        if let note = payoffNote {
            payoffNote = nil
            celebrate(debtFree: note.isDebtFree)
        }
    }

    /// What stands in the way of saving `debt` without Embr Plus, or nil.
    func freePlanReason(toBlock debt: Debt) -> FreePlan.Reason? {
        FreePlan.reason(toBlock: debt, among: debts, access: access)
    }

    /// What stands in the way of adding another debt without Embr Plus, or nil.
    var freePlanReasonToBlockAdding: FreePlan.Reason? {
        FreePlan.reasonToBlockAdding(to: debts, access: access)
    }

    /// Migrate current debts to encrypted storage and clear legacy unencrypted data
    private func migrateToEncrypted() {
        // Save encrypted. The plaintext copy is the only copy until this
        // succeeds, so it must survive a failed save (key unavailable).
        guard saveDebtsEncrypted() else { return }

        // Clear legacy unencrypted data
        store.removeObject(forKey: legacyDebtsKey)
        store.synchronize()
        defaults.removeObject(forKey: legacyDebtsKey)
    }

    /// Re-encrypt all data (called during key rotation)
    public func reEncryptAllData() throws {
        // Simply re-save - this will encrypt with the current (new) key. A
        // silent failure here would let the old key be discarded while the
        // payload is still under it, so surface it and let rotation roll back.
        guard saveDebtsEncrypted() else { throw EncryptionError.encryptionFailed }
    }

    /// Check and perform key rotation if needed
    public func performKeyRotationIfNeeded() {
        // Never re-encrypt a partial in-memory list over a payload we could not read.
        guard !unreadablePayload else { return }
        encryption.rotateKeyIfNeeded { [weak self] in
            try self?.reEncryptAllData()
        }
    }

    /// Save debts with encryption
    @discardableResult
    private func saveDebtsEncrypted() -> Bool {
        checkStoredPayload()
        // Still unreadable: leave the store (and widgets) exactly as they are.
        guard !unreadablePayload else { return false }

        var persisted = false
        do {
            let encryptedData = try encryption.encrypt(debts)
            store.set(encryptedData, forKey: debtsKey)
            store.synchronize()
            persisted = true
        } catch {
            #if DEBUG
            print("[DebtTracker] Failed to encrypt and save debts: \(error)")
            #endif
        }
        refreshWidgetSnapshot()
        Self.dataDidChangeHandler?(debts)
        return persisted
    }

    /// Retry reading a payload that was unreadable (the key may have synced
    /// since). On success the stored debts are adopted, keeping any debts
    /// added locally in the meantime.
    private func recoverUnreadablePayload() {
        guard let data = store.data(forKey: debtsKey) else {
            unreadablePayload = false
            return
        }
        guard let stored = try? encryption.decrypt(data, as: [Debt].self) else { return }
        adoptStored(stored)
    }

    /// Called on foreground: if an earlier load failed (locked keychain, key
    /// not synced yet) try again so the user's debts appear without a relaunch.
    public func retryUnreadablePayload() {
        guard unreadablePayload else { return }
        recoverUnreadablePayload()
        if !unreadablePayload {
            refreshWidgetSnapshot()
            objectWillChange.send()
        }
    }

    /// Replace the in-memory list with the stored one; if we were holding
    /// local-only debts from an unreadable period, keep them.
    private func adoptStored(_ stored: [Debt]) {
        if unreadablePayload {
            let ids = Set(stored.map(\.id))
            debts = stored + debts.filter { !ids.contains($0.id) }
        } else {
            debts = stored
        }
        unreadablePayload = false
    }

    /// Rebuild the widget/complication snapshot in the shared App Group
    /// container and ask WidgetKit to reload. No-op when no snapshot store
    /// was injected (unit tests).
    public func refreshWidgetSnapshot() {
        guard let snapshotStore else { return }

        let dataset = generateChartData()
        let infos = debts.map { debt -> DebtWidgetInfo in
            let projected = dataset.extraDebts.first(where: { $0.id == debt.id })
            return DebtWidgetInfo(
                id: debt.id,
                name: debt.name,
                balance: debt.balance,
                startingBalance: debt.startingBalance,
                payoffDate: projected?.payoffDate,
                nextPaymentAmount: projected?.nextMonthlyPayment ?? debt.monthlyPayment * debt.paymentSchedule.monthlyMultiplier,
                dueDay: debt.dueDate
            )
        }
        let snapshot = WidgetSnapshot(
            generatedAt: Date(),
            totalBalance: calculateCurrentBalance(),
            totalStartingBalance: calculateStartingBalance(),
            projectedPayoffDate: debts.isEmpty ? nil : calculatePayOffDate(),
            debts: infos
        )
        snapshotStore.save(snapshot)
        Self.widgetReloadHandler()
    }
    
    @objc internal func notificationFromCloud(notification: NSNotification) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            // Try encrypted data first
            if let encryptedData = self.store.data(forKey: self.debtsKey) {
                do {
                    self.adoptStored(try self.encryption.decrypt(encryptedData, as: [Debt].self))
                } catch {
                    #if DEBUG
                    print("[DebtTracker] Failed to decrypt cloud data: \(error)")
                    #endif
                    // Keep showing what we have, but never overwrite ciphertext we cannot read.
                    if self.encryption.isEncrypted(encryptedData) { self.unreadablePayload = true }
                }
            }
            // Fallback to legacy unencrypted data (and migrate)
            else if let legacyData = self.store.data(forKey: self.legacyDebtsKey) {
                do {
                    self.debts = try PropertyListDecoder().decode([Debt].self, from: legacyData)
                    self.migrateToEncrypted()
                } catch {
                    #if DEBUG
                    print("[DebtTracker] Failed to decode legacy cloud data: \(error)")
                    #endif
                }
            }
            self.extraPayment = self.store.double(forKey: "EmbrMonthlyExtraPayment")
            let scheduleString = self.store.string(forKey: "EmbrExtraPaymentSchedule") ?? ""
            self.extraPaymentSchedule = ExtraPaymentSchedule(rawValue: scheduleString) ?? .monthly
            #if os(watchOS)
            self.adopt(access: PlusRecord.last(in: self.store))
            #endif
            self.refreshWidgetSnapshot()
            Self.dataDidChangeHandler?(self.debts)
            self.objectWillChange.send()
        }
    }
    
    @discardableResult
    public func save(_ debt: Debt) -> Bool {

        var validatedDebt = debt
        if debt.name.isEmpty {
            validatedDebt.name = String(localized: "Unnamed Debt")
        }

        if debt.startingBalance < debt.balance {
            validatedDebt.startingBalance = debt.balance
        }

        // Auto-apply bookkeeping. Whatever balance the user hands us is
        // taken as current as of the latest lapsed due date, so a manual
        // correction (or turning the feature on, or moving the due day)
        // never gets the already-passed due dates replayed on top of it.
        if validatedDebt.autoApplyPayments {
            let previous = debts.first(where: { $0.id == debt.id })
            let needsAnchor = previous == nil
                || previous?.autoApplyPayments != true
                || previous?.balance != validatedDebt.balance
                || previous?.dueDate != validatedDebt.dueDate
                || validatedDebt.lastAutoAppliedDate == nil
            if needsAnchor {
                validatedDebt.lastAutoAppliedDate = Self.latestDueDate(onOrBefore: Date(), dueDay: validatedDebt.dueDate)
            }
        } else {
            validatedDebt.lastAutoAppliedDate = nil
        }

        commit(validatedDebt)
        let persisted = saveDebtsEncrypted()
        self.objectWillChange.send()
        return persisted
    }

    /// Whether raising `debt`'s balance to `newBalance` needs the user to say
    /// why: with auto-apply on, a higher balance is either new spending or a
    /// correction of the auto-applied payments, and the two move the total
    /// paid off differently.
    public func balanceIncreaseNeedsReason(for debtID: UUID, newBalance: Double) -> Bool {
        guard let existing = getDebt(debtID), existing.autoApplyPayments else { return false }
        return newBalance > existing.balance + 0.005
    }

    /// Save a balance increase on an auto-apply debt.
    /// - Parameter isNewSpending: `true` grows the starting balance by the
    ///   increase (total paid off is unchanged); `false` treats it as undoing
    ///   auto-applied progress (starting balance stays, paid off shrinks, and
    ///   the balance can't exceed the starting balance).
    public func saveBalanceIncrease(_ debt: Debt, isNewSpending: Bool) {
        var updated = debt
        if let existing = getDebt(debt.id) {
            if isNewSpending {
                updated.startingBalance = existing.startingBalance + max(debt.balance - existing.balance, 0)
            } else {
                updated.startingBalance = max(existing.startingBalance, debt.startingBalance)
                updated.balance = min(debt.balance, updated.startingBalance)
            }
        }
        save(updated)
    }

    /// Insert/replace a debt in memory and fire the paid-off celebration.
    /// Does not persist.
    private func commit(_ validatedDebt: Debt) {
        if let index = debts.firstIndex(where: { $0.id == validatedDebt.id }) {
            let previousBalance = debts[index].balance
            debts[index] = validatedDebt

            // Track when a debt is paid off for app store rating and show celebration
            if previousBalance > 0 && validatedDebt.balance <= 0.01 {
                Self.significantActionHandler?()

                // Check if all debts are now paid off
                let allDebtsPayedOff = debts.allSatisfy { $0.balance <= 0.01 }

                guard access.isOpen else {
                    payoffNote = PayoffNote(debtName: validatedDebt.name, isDebtFree: allDebtsPayedOff)
                    return
                }

                celebrate(debtFree: allDebtsPayedOff)
            }
        } else {
            var added = validatedDebt
            if added.addedAt == nil { added.addedAt = Date() }
            debts.append(added)
        }
    }

    private func celebrate(debtFree: Bool) {
        celebrationMessage = debtFree
            ? String(localized: "You Did It!!! You're Debt Free!!!!")
            : String(localized: "Congratulations on your progress towards debt freedom, keep up the great work!")
        showCelebration = true
    }

    // MARK: - Auto-apply payments

    /// The latest due date at or before `now` (start of day on `dueDay`,
    /// this month or last). Matches `shouldDebtPaymentOccurThisMonth`: on the
    /// due day itself the payment counts as lapsed.
    static func latestDueDate(onOrBefore now: Date, dueDay: Int, calendar: Calendar = .current) -> Date? {
        var comps = calendar.dateComponents([.year, .month], from: now)
        comps.day = dueDay
        guard let thisMonth = calendar.date(from: comps) else { return nil }
        if thisMonth <= now { return thisMonth }
        return calendar.date(byAdding: .month, value: -1, to: thisMonth)
    }

    /// Apply every lapsed due date (several months if the app wasn't opened)
    /// to each debt that opted in. Idempotent: the anchor moves forward, so
    /// calling it again applies nothing new. Returns how many payments ran.
    /// Part of Embr Plus: without it the schedule waits. Each debt keeps its
    /// setting and its anchor, so nothing is lost if Plus comes back.
    @discardableResult
    public func processAutoPayments(now: Date = Date(), calendar: Calendar = .current) -> Int {
        retryUnreadablePayload()
        guard access.isOpen else { return 0 }
        var applied = 0
        var anchoredAny = false
        for original in debts where original.autoApplyPayments {
            guard original.balance > 0.01 else { continue }
            guard let anchor = original.lastAutoAppliedDate else {
                // Opted in without an anchor (e.g. synced in): start from now.
                var anchored = original
                anchored.lastAutoAppliedDate = Self.latestDueDate(onOrBefore: now, dueDay: original.dueDate, calendar: calendar)
                commit(anchored)
                anchoredAny = true
                continue
            }
            var debt = original
            var cursor = anchor
            var steps = 0
            while steps < 600, debt.balance > 0.01 {
                guard let next = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
                var comps = calendar.dateComponents([.year, .month], from: next)
                comps.day = debt.dueDate
                guard let due = calendar.date(from: comps), due <= now else { break }
                let interest = (debt.interestRate / 100 / 12) * debt.balance
                let payment = debt.monthlyPayment * debt.paymentSchedule.monthlyMultiplier
                let updated = max(debt.balance + interest - payment, 0)
                debt.balance = (min(updated, debt.balance) * 100).rounded() / 100
                cursor = due
                steps += 1
            }
            guard steps > 0 else { continue }
            if debt.balance <= 0.01 { debt.balance = 0 }
            debt.lastAutoAppliedDate = cursor
            commit(debt)
            applied += steps
        }
        if applied > 0 || anchoredAny {
            saveDebtsEncrypted()
            objectWillChange.send()
        }
        return applied
    }

    public func delete(_ debt: Debt) {
        let existing = debts.firstIndex(where: { $0.id == debt.id })
        if let index = existing {
            self.debts.remove(at: index)
        }
        saveDebtsEncrypted()
        self.objectWillChange.send()
    }

    public func move(fromOffsets: IndexSet, toOffset: Int) {
        debts.move(fromOffsets: fromOffsets, toOffset: toOffset)
        saveDebtsEncrypted()
        self.objectWillChange.send()
    }

    public func updateExtraPayment(_ extraPayment: Double) {
        store.set(extraPayment, forKey: "EmbrMonthlyExtraPayment")
        store.synchronize()
        self.extraPayment = extraPayment
        refreshWidgetSnapshot()
        self.objectWillChange.send()
    }

    public func updateExtraPaymentSchedule(_ schedule: ExtraPaymentSchedule) {
        store.set(schedule.rawValue, forKey: "EmbrExtraPaymentSchedule")
        store.synchronize()
        self.extraPaymentSchedule = schedule
        refreshWidgetSnapshot()
        self.objectWillChange.send()
    }

    public func getExtraPayment() -> Double {
        return store.double(forKey: "EmbrMonthlyExtraPayment")
    }
    
    public func getDebts() -> [Debt] {
        return debts
    }
    
    public func getDebt(_ id: UUID) -> Debt? {
        return debts.first(where: {$0.id == id})
    }
    
    public func calculateCurrentBalance() -> Double {
        return debts.reduce(0) { $0 + $1.balance }
    }
    
    public func calculateStartingBalance() -> Double {
        return debts.reduce(0) { $0 + $1.startingBalance }
    }
    
    
    public func calculateMonthlyPayments(_ includeExtraPayment: Bool = false) -> Double {
        let basePayments = debts.reduce(0) { $0 + $1.monthlyPayment }
        if includeExtraPayment {
            let extraPayment = getExtraPayment() * extraPaymentSchedule.monthlyMultiplier
            return basePayments + extraPayment
        }
        return basePayments
    }
    
    public func calculateAmountPaid() -> Double {
        return calculateStartingBalance() - calculateCurrentBalance()
    }
    
    public func calculatePayOffDate(_ debt: Debt, _ useMinimums: Bool = false) -> Date? {
        return calculatePayOffDateWithDataset(useMinimums ? (generateChartData().minimumDebts.first(where: {$0.id == debt.id}) ?? debt) : (generateChartData().extraDebts.first(where: {$0.id == debt.id}) ?? debt))
    }
    
    private func calculatePayOffDateWithDataset(_ dataset: Debt) -> Date? {
        let chartdata = dataset.isolatedChartData
        if chartdata.count >= 2 && chartdata.last?.amount == chartdata[chartdata.index(before: (chartdata.count) - 1)].amount {
            // Compute in TimeInterval (Double) — the Int expression overflows on arm64_32 (watchOS).
            return Date(timeIntervalSinceNow: TimeInterval(60*60*24*365) * 100)
        }
        return dataset.payoffDate
    }
    
    public func calculateNextPaymentAmount(_ debt: Debt) -> Double? {
        return generateChartData().extraDebts.first(where: {$0.id == debt.id})?.nextMonthlyPayment
    }
    
    public func calculatePayOffImprovement() -> String {
        let dataset = generateChartData()
        let extraDebts = dataset.extraDebts.map({
            var updatedDebt = $0
            updatedDebt.payoffDate = calculatePayOffDate($0)
            return updatedDebt
        })
        let minimumDebts = dataset.minimumDebts.map({
            var updatedDebt = $0
            updatedDebt.payoffDate = calculatePayOffDate($0, true)
            return updatedDebt
        })
        let earliestDate = max(extraDebts.max(by: {($0.payoffDate ?? Date()) < ($1.payoffDate ?? Date())})?.payoffDate ?? Date(), dataset.chartData.last(where: {$0.category == .payingExtra && $0.amount <= 0})?.month ?? Date())
        let latestDate = max(minimumDebts.max(by: {($0.payoffDate ?? Date()) < ($1.payoffDate ?? Date())})?.payoffDate ?? Date(), dataset.chartData.last(where: {$0.category == .payingMinimums && $0.amount <= 0})?.month ?? Date())
        #if DEBUG
        print([earliestDate, latestDate])
        #endif
        // A plain localized duration ("2 years", "2 Jahre"). This used to strip
        // " ago"/"in " off a RelativeDateTimeFormatter phrase, which only works
        // in English; every other language kept its "vor"/"dans"/"後".
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.allowedUnits = [.year, .month, .day]
        formatter.maximumUnitCount = 1
        return formatter.string(from: min(earliestDate, latestDate), to: max(earliestDate, latestDate)) ?? ""
    }
    public func calculatePayOffDate() -> Date {
        let extraDebts = generateChartData().extraDebts.map({
            var updatedDebt = $0
            updatedDebt.payoffDate = calculatePayOffDate($0)
            return updatedDebt
        })
        
        return extraDebts.max(by: {($0.payoffDate ?? Date()) < ($1.payoffDate ?? Date())})?.payoffDate ?? Date()
    }
    
    public func getDebtChartData(_ debt: Debt) -> [ChartPoint] {
        let datasets = generateChartData()
        return (datasets.extraDebts.first(where: {$0.id == debt.id})?.isolatedChartData ?? []) + (datasets.minimumDebts.first(where: {$0.id == debt.id})?.isolatedChartData ?? [])
    }
    
    public func shouldDebtPaymentOccurThisMonth(_ debt: Debt) -> Bool {
        let currentDate = Date()
        let calendar = Calendar.current
        let day = calendar.component(.day, from: currentDate)
        return debt.dueDate > day
    }
    
    public func generateChartData() -> PredictionDataPoints {
        store.synchronize()
        let baseExtraPayment: Double = store.double(forKey: "EmbrMonthlyExtraPayment")
        let scheduleString = store.string(forKey: "EmbrExtraPaymentSchedule") ?? ""
        let schedule = ExtraPaymentSchedule(rawValue: scheduleString) ?? .monthly
        let monthlyExtraPayment: Double = baseExtraPayment * schedule.monthlyMultiplier
        var results: PredictionDataPoints = PredictionDataPoints()
        
        // Initialize debt arrays and adjust current month balance based on payment due date
        results.minimumDebts = debts.map({ debt in
            var cleaned = debt
            cleaned.payoffDate = nil
            cleaned.nextMonthlyPayment = nil
            
            // If payment should occur this month (due date hasn't passed), apply the payment now
            if shouldDebtPaymentOccurThisMonth(debt) {
                let monthlyInterest = ((debt.interestRate / 100) / 12) * debt.balance
                let effectiveMonthlyPayment = debt.monthlyPayment * debt.paymentSchedule.monthlyMultiplier
                cleaned.balance = max((debt.balance + monthlyInterest) - effectiveMonthlyPayment, 0)
            }
            
            cleaned.isolatedChartData = [ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(0), amount: cleaned.balance)]
            return cleaned
        })
        
        // Apply extra payments to current month if payment should occur
        var currentMonthExtraPayment = monthlyExtraPayment
        results.extraDebts = debts.map({ debt in
            var cleaned = debt
            cleaned.payoffDate = nil
            cleaned.nextMonthlyPayment = nil
            
            // If payment should occur this month (due date hasn't passed), apply the payment now
            if shouldDebtPaymentOccurThisMonth(debt) {
                let monthlyInterest = ((debt.interestRate / 100) / 12) * debt.balance
                let effectiveMonthlyPayment = debt.monthlyPayment * debt.paymentSchedule.monthlyMultiplier
                cleaned.balance = max((debt.balance + monthlyInterest) - effectiveMonthlyPayment, 0)
                
                // Apply extra payment to this debt if balance remains
                if cleaned.balance > 0 && currentMonthExtraPayment > 0 {
                    let extraApplied = min(cleaned.balance, currentMonthExtraPayment)
                    cleaned.balance -= extraApplied
                    currentMonthExtraPayment -= extraApplied
                }
            }
            
            cleaned.isolatedChartData = [ChartPoint(category: .payingExtra, month: Date().getStartofMonthWithOffset(0), amount: cleaned.balance)]
            return cleaned
        })
        
        let startingBalanceMinimum: Double = results.minimumDebts.reduce(0) { $0 + $1.balance }
        let startingBalanceExtra: Double = results.extraDebts.reduce(0) { $0 + $1.balance }
        results.chartData = [ChartPoint(category: .payingExtra, month: Date().getStartofMonthWithOffset(0), amount: startingBalanceExtra), ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(0), amount: startingBalanceMinimum)]
        var currentMonthOffset: Int = 1
        var previousMinimumPaymentBalance: Double = 0
        while true {
            let currentMonth: Date = Date().getStartofMonthWithOffset(currentMonthOffset)
            var monthlyMinimums: Double = 0
            var updatedMinimumBalances: Double = 0
            for idx in results.minimumDebts.indices {
                let addChartPoint: Bool = results.minimumDebts[idx].balance > 0
                if !addChartPoint {
                   continue
                }
                let effectiveMonthlyPayment = results.minimumDebts[idx].monthlyPayment * results.minimumDebts[idx].paymentSchedule.monthlyMultiplier
                monthlyMinimums += effectiveMonthlyPayment
                let monthlyInterest = ((results.minimumDebts[idx].interestRate / 100) / 12) * results.minimumDebts[idx].balance
                results.minimumDebts[idx].balance = min(max((results.minimumDebts[idx].balance + monthlyInterest) - effectiveMonthlyPayment, 0), results.minimumDebts[idx].balance)
                if results.minimumDebts[idx].balance <= 0 {
                    results.minimumDebts[idx].payoffDate = currentMonth
                } else {
                    updatedMinimumBalances += results.minimumDebts[idx].balance
                }
                
                
                if results.minimumDebts[idx].balance <= 0 && results.minimumDebts[idx].payoffDate == nil {
                    results.minimumDebts[idx].payoffDate = currentMonth
                }
                
                if currentMonthOffset == 1 && results.minimumDebts[idx].nextMonthlyPayment == nil {
                    // If the original debt's payment should occur this month, next payment is normal monthly payment
                    // Otherwise, use the current debt's monthly payment with schedule multiplier
                    let originalDebt = debts.first { $0.id == results.minimumDebts[idx].id }
                    if let original = originalDebt, shouldDebtPaymentOccurThisMonth(original) {
                        results.minimumDebts[idx].nextMonthlyPayment = original.monthlyPayment * original.paymentSchedule.monthlyMultiplier
                    } else {
                        results.minimumDebts[idx].nextMonthlyPayment = results.minimumDebts[idx].monthlyPayment * results.minimumDebts[idx].paymentSchedule.monthlyMultiplier
                    }
                }
                
                if addChartPoint {
                    results.minimumDebts[idx].isolatedChartData.append(ChartPoint(category: .payingMinimums, month: currentMonth, amount: results.minimumDebts[idx].balance))
                }
            }
            var currentMonthExtraPayment: Double = monthlyExtraPayment
            var updatedExtraBalances: Double = 0
            var monthlyExtras: Double = 0
            for idx in results.extraDebts.indices {
                let addChartPoint: Bool = results.extraDebts[idx].balance > 0
                let effectiveMonthlyPayment = results.extraDebts[idx].monthlyPayment * results.extraDebts[idx].paymentSchedule.monthlyMultiplier
                if !addChartPoint {
                    currentMonthExtraPayment += effectiveMonthlyPayment
                   continue
                }
                monthlyExtras += effectiveMonthlyPayment
                var thisMonthsExtra = effectiveMonthlyPayment
                let monthlyInterest = ((results.extraDebts[idx].interestRate / 100) / 12) * results.extraDebts[idx].balance
                results.extraDebts[idx].balance = min(max((results.extraDebts[idx].balance + monthlyInterest) - effectiveMonthlyPayment, 0), results.extraDebts[idx].balance)
                
                
                if results.extraDebts[idx].balance <= currentMonthExtraPayment {
                    currentMonthExtraPayment -= results.extraDebts[idx].balance
                    monthlyExtras += results.extraDebts[idx].balance
                    thisMonthsExtra += results.extraDebts[idx].balance
                    results.extraDebts[idx].balance  = 0
                } else {
                    monthlyExtras += currentMonthExtraPayment
                    thisMonthsExtra += currentMonthExtraPayment
                    results.extraDebts[idx].balance -= currentMonthExtraPayment
                    currentMonthExtraPayment = 0
                }
                
                if results.extraDebts[idx].balance == 0 && results.extraDebts[idx].payoffDate == nil {
                    results.extraDebts[idx].payoffDate = currentMonth
                }
                
                if currentMonthOffset == 1 && results.extraDebts[idx].nextMonthlyPayment == nil {
                    // If the original debt's payment should occur this month, next payment is monthly payment with schedule
                    // Otherwise, this month's calculated extra amount is the next payment
                    let originalDebt = debts.first { $0.id == results.extraDebts[idx].id }
                    if let original = originalDebt, shouldDebtPaymentOccurThisMonth(original) {
                        results.extraDebts[idx].nextMonthlyPayment = original.monthlyPayment * original.paymentSchedule.monthlyMultiplier
                    } else {
                        results.extraDebts[idx].nextMonthlyPayment = thisMonthsExtra
                    }
                }
                
                
                if addChartPoint {
                    results.extraDebts[idx].isolatedChartData.append(ChartPoint(category: .payingExtra, month: currentMonth, amount: results.extraDebts[idx].balance))
                }
                
                updatedExtraBalances += results.extraDebts[idx].balance
            }
            
            if updatedExtraBalances > 0 {
                let extraPaymentBalance = max(updatedExtraBalances - monthlyExtras, 0)
                results.chartData.append(ChartPoint(category: .payingExtra, month: currentMonth, amount: extraPaymentBalance))
            }
            let minimumPaymentBalance = max(updatedMinimumBalances - monthlyMinimums, 0)
            results.chartData.append(ChartPoint(category: .payingMinimums, month: currentMonth, amount: minimumPaymentBalance))
            currentMonthOffset += 1
            if currentMonthOffset > 45 * 12 || minimumPaymentBalance == 0  || previousMinimumPaymentBalance == minimumPaymentBalance {
                break;
            }
            previousMinimumPaymentBalance = minimumPaymentBalance
        }
        return results
    }
}
