//
//  EmbrWatchWidgets.swift
//  EmbrWatchWidgets
//
//  watchOS complications / Smart Stack widgets for Embr. Reads the
//  WidgetSnapshot the watch app writes into the shared App Group container.
//  Entries carry TimelineEntryRelevance so the Smart Stack surfaces the
//  payoff card near payment due dates.
//

import WidgetKit
import SwiftUI
import os

/// QA-observable provider log: `log stream --predicate 'subsystem == "com.blaineam.Embr.watch.widgets"'`
private let providerLog = Logger(subsystem: "com.blaineam.Embr.watch.widgets", category: "provider")

@main
struct EmbrWatchWidgetsBundle: WidgetBundle {
    var body: some Widget {
        WatchPayoffWidget()
    }
}

struct WatchSnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
    var relevance: TimelineEntryRelevance?

    static func placeholder(date: Date = Date()) -> WatchSnapshotEntry {
        WatchSnapshotEntry(
            date: date,
            snapshot: WidgetSnapshot(
                generatedAt: date,
                totalBalance: 5200,
                totalStartingBalance: 10_000,
                projectedPayoffDate: Calendar.current.date(byAdding: .month, value: 18, to: date),
                debts: [
                    DebtWidgetInfo(
                        id: UUID(),
                        name: "Credit Card",
                        balance: 1200,
                        startingBalance: 4000,
                        payoffDate: nil,
                        nextPaymentAmount: 150,
                        dueDay: 15
                    )
                ]
            ),
            relevance: nil
        )
    }
}

struct WatchSnapshotProvider: TimelineProvider {
    let store: () -> WidgetSnapshotStore

    init(store: @escaping () -> WidgetSnapshotStore = { .shared }) {
        self.store = store
    }

    func placeholder(in context: Context) -> WatchSnapshotEntry {
        .placeholder()
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchSnapshotEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder())
        } else {
            let entry = WidgetTimelineBuilder.entry(from: store().load(), at: Date())
            completion(WatchSnapshotEntry(date: entry.date, snapshot: entry.snapshot, relevance: entry.relevance))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchSnapshotEntry>) -> Void) {
        let snapshot = store().load()
        if let snapshot {
            providerLog.info("getTimeline: snapshot loaded — debts=\(snapshot.debts.count, privacy: .public) generatedAt=\(snapshot.generatedAt.description, privacy: .public)")
        } else {
            providerLog.error("getTimeline: NO snapshot in app group container — rendering empty state, will retry")
        }
        let timeline = WidgetTimelineBuilder.timeline(from: snapshot, at: Date())
        let entries = timeline.entries.map {
            WatchSnapshotEntry(date: $0.date, snapshot: $0.snapshot, relevance: $0.relevance)
        }
        completion(Timeline(entries: entries, policy: timeline.policy))
    }
}

struct WatchPayoffWidget: Widget {
    static let kind = "WatchPayoffWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: WatchSnapshotProvider()) { entry in
            WatchPayoffWidgetView(entry: entry)
                .containerBackground(for: .widget) { EmberGlowBackground() }
        }
        .configurationDisplayName("Payoff Progress")
        .description("Your debt payoff progress at a glance.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}

struct WatchPayoffWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WatchSnapshotEntry

    var body: some View {
        if let snapshot = entry.snapshot, WatchComplicationFormat.hasContent(snapshot) {
            content(snapshot)
        } else {
            empty
        }
    }

    /// Ember-tinted flame in full color, accent-group aware on tinted faces,
    /// plain template glyph in monochrome.
    private var flame: some View {
        Image(systemName: "flame.fill")
            .foregroundStyle(EmbrTheme.emberGradient)
            .widgetAccentable()
    }

    // MARK: Empty state — flame + "Embr", never a bare placeholder.

    @ViewBuilder
    private var empty: some View {
        switch family {
        case .accessoryInline:
            Text("\(Image(systemName: "flame.fill")) Embr")

        case .accessoryCorner:
            flame
                .font(.title2)
                .widgetLabel { Text("Embr") }

        case .accessoryRectangular:
            HStack(spacing: 6) {
                flame
                    .font(.title3)
                Text("Embr")
                    .font(.headline)
                    .fontDesign(.rounded)
            }

        default: // accessoryCircular
            flame
                .font(.title3)
        }
    }

    // MARK: Real data

    @ViewBuilder
    private func content(_ snapshot: WidgetSnapshot) -> some View {
        switch family {
        // Payoff ring with the days-until-due countdown curving along the
        // dial edge ("Due in 3 days"), falling back to "% paid".
        case .accessoryCorner:
            Gauge(value: snapshot.totalProgress) {
                EmptyView()
            } currentValueLabel: {
                flame
                    .font(.title3)
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(EmbrTheme.emberGaugeGradient)
            .widgetLabel {
                Text(WatchComplicationFormat.cornerLabel(for: snapshot, at: entry.date))
            }

        // "Next: $150 · Jun 15" — or "48% paid" when nothing is due.
        case .accessoryInline:
            Text("\(Image(systemName: "flame.fill")) \(WatchComplicationFormat.inlineText(for: snapshot, at: entry.date))")

        // Balance left + % paid header, mini progress bar, next payment line.
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    flame
                        .font(.caption)
                    Text("\(WatchComplicationFormat.balanceText(for: snapshot)) left")
                        .font(.headline)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(snapshot.totalProgress, format: .percent.precision(.fractionLength(0)))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Gauge(value: snapshot.totalProgress) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
                    .tint(EmbrTheme.emberGaugeGradient)
                if let payment = WatchComplicationFormat.nextPaymentText(for: snapshot, at: entry.date) {
                    Text("Next \(payment)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else if let payoff = snapshot.projectedPayoffDate {
                    Text("Free \(payoff, format: .dateTime.month(.abbreviated).year())")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text(WatchComplicationFormat.percentPaidText(for: snapshot))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .fontDesign(.rounded)

        // Payoff progress ring; tiny flame + "48%" stacked in the center.
        default: // accessoryCircular
            Gauge(value: snapshot.totalProgress) {
                Image(systemName: "flame.fill")
            } currentValueLabel: {
                VStack(spacing: -1) {
                    flame
                        .font(.system(size: 9))
                    Text(snapshot.totalProgress, format: .percent.precision(.fractionLength(0)))
                        .font(.system(.caption2, design: .rounded).weight(.semibold))
                        .minimumScaleFactor(0.7)
                }
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(EmbrTheme.emberGaugeGradient)
        }
    }
}

// MARK: - Previews

#Preview("Payoff rectangular", as: .accessoryRectangular) {
    WatchPayoffWidget()
} timeline: {
    WatchSnapshotEntry.placeholder()
}

#Preview("Payoff circular", as: .accessoryCircular) {
    WatchPayoffWidget()
} timeline: {
    WatchSnapshotEntry.placeholder()
}

#Preview("Payoff corner", as: .accessoryCorner) {
    WatchPayoffWidget()
} timeline: {
    WatchSnapshotEntry.placeholder()
}

#Preview("Payoff inline", as: .accessoryInline) {
    WatchPayoffWidget()
} timeline: {
    WatchSnapshotEntry.placeholder()
}

#Preview("Empty circular", as: .accessoryCircular) {
    WatchPayoffWidget()
} timeline: {
    WatchSnapshotEntry(date: Date(), snapshot: nil, relevance: nil)
}
