//
//  WidgetTimelineBuilder.swift
//  Embr
//
//  Deterministic timeline construction for the iOS and watchOS widget
//  extensions. Kept in Shared (and free of any UI) so the timeline behavior
//  is unit-testable from the main test bundle.
//

import Foundation
import WidgetKit

/// The single entry type used by every Embr widget on every platform.
public struct SnapshotTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot?
    public var relevance: TimelineEntryRelevance?

    public init(date: Date, snapshot: WidgetSnapshot?, relevance: TimelineEntryRelevance? = nil) {
        self.date = date
        self.snapshot = snapshot
        self.relevance = relevance
    }
}

public enum WidgetTimelineBuilder {

    /// Smart Stack / widget relevance score for a snapshot at a moment in
    /// time. Higher near payment due dates so the system surfaces the widget
    /// when it matters. Returns nil when nothing is due soon.
    public static func relevanceScore(for snapshot: WidgetSnapshot?, at date: Date, calendar: Calendar = .current) -> Float? {
        guard let snapshot, let next = snapshot.nextPaymentDue(after: date, calendar: calendar) else {
            return nil
        }
        let daysUntilDue = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: date),
            to: calendar.startOfDay(for: next.dueDate)
        ).day ?? Int.max

        switch daysUntilDue {
        case ..<0: return nil
        case 0: return 100 // due today
        case 1: return 75 // due tomorrow
        case 2...3: return 40
        default: return nil
        }
    }

    /// Build a single entry for the given moment.
    public static func entry(from snapshot: WidgetSnapshot?, at date: Date, calendar: Calendar = .current) -> SnapshotTimelineEntry {
        let relevance = relevanceScore(for: snapshot, at: date, calendar: calendar).map {
            TimelineEntryRelevance(score: $0, duration: 24 * 60 * 60)
        }
        return SnapshotTimelineEntry(date: date, snapshot: snapshot, relevance: relevance)
    }

    /// How soon to retry when no snapshot could be loaded at all — the app
    /// may simply not have written one yet (fresh install, iCloud data still
    /// syncing). 15 minutes keeps the complication self-healing instead of
    /// camping on the empty state until the next midnight rebuild.
    public static let missingSnapshotRetryInterval: TimeInterval = 15 * 60

    /// When the system should rebuild the timeline: soon (~15 min) when there
    /// is no snapshot to render yet, at the next payment due date if that
    /// comes first, otherwise at the next midnight (so countdown text and
    /// relevance stay fresh day to day).
    public static func nextRefreshDate(for snapshot: WidgetSnapshot?, after date: Date, calendar: Calendar = .current) -> Date {
        guard let snapshot else {
            // No data in the App Group container: retry shortly, never lock
            // the empty state in until tomorrow.
            return date.addingTimeInterval(missingSnapshotRetryInterval)
        }
        let startOfTomorrow = calendar.startOfDay(for: date).addingTimeInterval(24 * 60 * 60)
        guard let next = snapshot.nextPaymentDue(after: date, calendar: calendar) else {
            return startOfTomorrow
        }
        let candidate = min(next.dueDate, startOfTomorrow)
        // Never schedule a refresh in the past.
        return candidate > date ? candidate : startOfTomorrow
    }

    /// Build a complete timeline for the given snapshot.
    public static func timeline(from snapshot: WidgetSnapshot?, at date: Date, calendar: Calendar = .current) -> Timeline<SnapshotTimelineEntry> {
        Timeline(
            entries: [entry(from: snapshot, at: date, calendar: calendar)],
            policy: .after(nextRefreshDate(for: snapshot, after: date, calendar: calendar))
        )
    }
}
