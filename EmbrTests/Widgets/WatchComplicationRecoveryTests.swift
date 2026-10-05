//
//  WatchComplicationRecoveryTests.swift
//  EmbrTests
//
//  Regression suite for the build-7 watch-complication failure ("complication
//  repeatedly fails to load the data the watch app shows"). Three contracts:
//
//  1. Decode tolerance — a snapshot written by an older/newer build (missing
//     fields, extra fields, malformed debt entries) must decode to something
//     renderable, never strict-fail the provider into a dead state.
//  2. Provider entry mapping — absent/partial/current snapshots all map to a
//     timeline entry; only a truly absent snapshot renders the empty state,
//     and that timeline retries soon (~15 min) instead of camping overnight.
//  3. Write→reload seam — every snapshot write a tracker performs must be
//     followed by exactly one WidgetKit reload request (the seam the watch
//     app was missing in build 7: its tracker had no snapshot store at all,
//     so neither the write nor the reload ever happened).
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class WatchComplicationRecoveryTests: XCTestCase {

    private let suiteName = "WatchComplicationRecoveryTests"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private var store: WidgetSnapshotStore { WidgetSnapshotStore(defaults: defaults) }

    /// Stores raw JSON under the snapshot key, exactly as a foreign writer would.
    private func seed(_ json: String) {
        defaults.set(Data(json.utf8), forKey: WidgetSnapshotStore.snapshotKey)
    }

    private func currentSnapshot(debts: Int = 1) -> WidgetSnapshot {
        WidgetSnapshot(
            generatedAt: Date(),
            totalBalance: 500,
            totalStartingBalance: 1000,
            projectedPayoffDate: nil,
            debts: (0..<debts).map { i in
                DebtWidgetInfo(
                    id: UUID(),
                    name: "Debt \(i)",
                    balance: 500,
                    startingBalance: 1000,
                    payoffDate: nil,
                    nextPaymentAmount: 100,
                    dueDay: 15
                )
            }
        )
    }

    // MARK: - 1. Decode tolerance matrix

    func testDecode_CurrentSchema_RoundTrips() {
        let snap = currentSnapshot()
        store.save(snap)
        XCTAssertEqual(store.load(), snap)
    }

    func testDecode_MissingOptionalFields_UsesDefaults() {
        // An older writer that never knew about payoffDate/nextPaymentAmount/
        // projectedPayoffDate. JSONEncoder dates are seconds-since-2001.
        seed("""
        {"generatedAt": 0, "totalBalance": 500, "totalStartingBalance": 1000,
         "debts": [{"id": "00000000-0000-0000-0000-000000000001",
                    "name": "Card", "balance": 500, "startingBalance": 1000,
                    "dueDay": 15}]}
        """)
        let snap = store.load()
        XCTAssertNotNil(snap)
        XCTAssertEqual(snap?.debts.count, 1)
        XCTAssertEqual(snap?.debts.first?.name, "Card")
        XCTAssertNil(snap?.debts.first?.payoffDate)
        XCTAssertNil(snap?.debts.first?.nextPaymentAmount)
        XCTAssertNil(snap?.projectedPayoffDate)
        XCTAssertTrue(WatchComplicationFormat.hasContent(snap))
    }

    func testDecode_UnknownExtraFields_AreIgnored() {
        // A NEWER writer added fields this build doesn't know about.
        seed("""
        {"generatedAt": 0, "totalBalance": 500, "totalStartingBalance": 1000,
         "schemaVersion": 9, "themeAccent": "ember",
         "debts": [{"id": "00000000-0000-0000-0000-000000000001",
                    "name": "Card", "balance": 500, "startingBalance": 1000,
                    "dueDay": 15, "apr": 22.9, "emoji": "🔥"}]}
        """)
        let snap = store.load()
        XCTAssertEqual(snap?.debts.first?.name, "Card")
        XCTAssertTrue(WatchComplicationFormat.hasContent(snap))
    }

    func testDecode_MissingTotalsAndTimestamp_StillDecodes() {
        seed("""
        {"debts": [{"id": "00000000-0000-0000-0000-000000000001",
                    "name": "Card", "balance": 500, "startingBalance": 1000,
                    "dueDay": 15}]}
        """)
        let snap = store.load()
        XCTAssertNotNil(snap)
        XCTAssertEqual(snap?.generatedAt, .distantPast)
        XCTAssertEqual(snap?.totalBalance, 0)
        XCTAssertTrue(WatchComplicationFormat.hasContent(snap))
    }

    func testDecode_EmptyObject_DecodesToEmptyRecoverableSnapshot() {
        seed("{}")
        let snap = store.load()
        XCTAssertNotNil(snap, "an empty object is recoverable, not a fail state")
        XCTAssertEqual(snap?.debts, [])
        XCTAssertFalse(WatchComplicationFormat.hasContent(snap))
    }

    func testDecode_MalformedDebtEntries_AreDroppedNotFatal() {
        // One good debt sandwiched between garbage entries.
        seed("""
        {"generatedAt": 0, "totalBalance": 500, "totalStartingBalance": 1000,
         "debts": ["garbage",
                   {"id": "00000000-0000-0000-0000-000000000001",
                    "name": "Card", "balance": 500, "startingBalance": 1000,
                    "dueDay": 15},
                   42]}
        """)
        let snap = store.load()
        XCTAssertEqual(snap?.debts.map(\.name), ["Card"])
        XCTAssertTrue(WatchComplicationFormat.hasContent(snap))
    }

    func testDecode_DebtMissingID_GetsGeneratedID() {
        seed("""
        {"debts": [{"name": "Card", "balance": 500, "startingBalance": 1000, "dueDay": 15}]}
        """)
        XCTAssertEqual(store.load()?.debts.count, 1)
    }

    func testDecode_NonJSONGarbage_LoadsAsNilWithoutCrashing() {
        defaults.set(Data([0xDE, 0xAD, 0xBE, 0xEF]), forKey: WidgetSnapshotStore.snapshotKey)
        XCTAssertNil(store.load())
    }

    func testDecode_TopLevelNonObject_LoadsAsNilWithoutCrashing() {
        seed("[1, 2, 3]")
        XCTAssertNil(store.load())
    }

    // MARK: - 2. Provider entry mapping (absent / partial / current)

    func testTimeline_AbsentSnapshot_EmptyEntryButRetriesSoon() {
        let now = Date()
        let timeline = WidgetTimelineBuilder.timeline(from: store.load(), at: now)
        XCTAssertEqual(timeline.entries.count, 1)
        XCTAssertNil(timeline.entries.first?.snapshot)
        // Policy seam: the refresh date must be the short retry, not midnight.
        XCTAssertEqual(
            WidgetTimelineBuilder.nextRefreshDate(for: nil, after: now),
            now.addingTimeInterval(WidgetTimelineBuilder.missingSnapshotRetryInterval)
        )
    }

    func testNextRefreshDate_MissingSnapshotRetry_IsAboutFifteenMinutes() {
        XCTAssertEqual(WidgetTimelineBuilder.missingSnapshotRetryInterval, 15 * 60)
    }

    func testTimeline_PartialOldFormatSnapshot_MapsToRenderableEntry() {
        seed("""
        {"debts": [{"id": "00000000-0000-0000-0000-000000000001",
                    "name": "Card", "balance": 500, "startingBalance": 1000,
                    "dueDay": 15}]}
        """)
        let now = Date()
        let timeline = WidgetTimelineBuilder.timeline(from: store.load(), at: now)
        let entry = timeline.entries.first
        XCTAssertNotNil(entry?.snapshot, "partial snapshot must render, not fail")
        XCTAssertTrue(WatchComplicationFormat.hasContent(entry?.snapshot))
        // Renderable data refreshes on the normal cadence (≤ next midnight),
        // not the aggressive empty-state retry.
        let refresh = WidgetTimelineBuilder.nextRefreshDate(for: entry?.snapshot, after: now)
        XCTAssertLessThanOrEqual(refresh, Calendar.current.startOfDay(for: now).addingTimeInterval(86_400))
        XCTAssertGreaterThan(refresh, now)
    }

    func testTimeline_CurrentSnapshot_MapsAllFieldsThrough() {
        let snap = currentSnapshot()
        store.save(snap)
        let timeline = WidgetTimelineBuilder.timeline(from: store.load(), at: Date())
        XCTAssertEqual(timeline.entries.first?.snapshot, snap)
    }

    func testEntry_EmptyDebtsSnapshot_IsEmptyStateNotFailState() {
        // The "no debts yet" snapshot renders the dignified empty state —
        // it must still produce a valid entry (recoverable, not an error).
        store.save(currentSnapshot(debts: 0))
        let entry = WidgetTimelineBuilder.entry(from: store.load(), at: Date())
        XCTAssertNotNil(entry.snapshot)
        XCTAssertFalse(WatchComplicationFormat.hasContent(entry.snapshot))
    }

    // MARK: - 3. Write→reload seam (the build-7 watch regression)

    func testTrackerWithSnapshotStore_WritesAndRequestsReload() {
        let original = DebtTracker.widgetReloadHandler
        defer { DebtTracker.widgetReloadHandler = original }
        var reloads = 0
        DebtTracker.widgetReloadHandler = { reloads += 1 }

        let tracker = DebtTracker([], store: MockKeyValueStore(), snapshotStore: store, encryption: makeIsolatedEncryption().0)
        tracker.save(DebtFixtures.simpleDebt(name: "Card", balance: 400.0, monthlyPayment: 100.0, startingBalance: 1000.0))

        XCTAssertNotNil(store.load(), "snapshot must land in the app group store")
        XCTAssertEqual(reloads, 1, "every snapshot write must request a WidgetKit reload")
    }

    func testRefreshWidgetSnapshot_IsWriteThenReload_EvenWithNoDebts() {
        // The watch app calls this on launch/foreground/cloud-sync; with zero
        // debts it must still write the empty snapshot (so the complication
        // can distinguish "no debts" from "no data") and request a reload.
        let original = DebtTracker.widgetReloadHandler
        defer { DebtTracker.widgetReloadHandler = original }
        var reloads = 0
        DebtTracker.widgetReloadHandler = { reloads += 1 }

        let tracker = DebtTracker([], store: MockKeyValueStore(), snapshotStore: store, encryption: makeIsolatedEncryption().0)
        tracker.refreshWidgetSnapshot()

        XCTAssertNotNil(store.load())
        XCTAssertEqual(store.load()?.debts, [])
        XCTAssertEqual(reloads, 1)
    }

    func testTrackerWithoutSnapshotStore_NeverRequestsReload() {
        // The build-7 watch app shape: snapshotStore nil → no write, no
        // reload. Pinned so the no-op path stays an explicit choice for
        // hermetic unit tests, never an accident in app code.
        let original = DebtTracker.widgetReloadHandler
        defer { DebtTracker.widgetReloadHandler = original }
        var reloads = 0
        DebtTracker.widgetReloadHandler = { reloads += 1 }

        let tracker = DebtTracker([], store: MockKeyValueStore(), encryption: makeIsolatedEncryption().0)
        tracker.refreshWidgetSnapshot()

        XCTAssertEqual(reloads, 0)
        XCTAssertNil(store.load())
    }
}
