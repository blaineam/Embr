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
        let timeline = WidgetTimelineBuilder.timeline(from: store().load(), at: Date())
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

    private var currency: String { Locale.current.currencySymbol ?? "$" }

    var body: some View {
        if let snapshot = entry.snapshot, !snapshot.debts.isEmpty {
            content(snapshot)
        } else {
            empty
        }
    }

    @ViewBuilder
    private var empty: some View {
        switch family {
        case .accessoryInline:
            Text("Embr")
        default:
            Image(systemName: "flame")
        }
    }

    @ViewBuilder
    private func content(_ snapshot: WidgetSnapshot) -> some View {
        switch family {
        case .accessoryCorner:
            Image(systemName: "flame.fill")
                .foregroundStyle(EmbrTheme.emberGradient)
                .widgetLabel {
                    ProgressView(value: snapshot.totalProgress)
                        .tint(EmbrTheme.ember)
                }

        case .accessoryInline:
            Text("\(Image(systemName: "flame.fill")) \(snapshot.totalProgress, format: .percent.precision(.fractionLength(0))) paid")

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Debt payoff")
                    .font(.headline)
                Gauge(value: snapshot.totalProgress) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
                    .tint(EmbrTheme.emberGaugeGradient)
                if let next = snapshot.nextPaymentDue(after: entry.date) {
                    Text("\(next.debt.name) due \(next.dueDate, format: .dateTime.month(.abbreviated).day())")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else if let payoff = snapshot.projectedPayoffDate {
                    Text("Free \(payoff, format: .dateTime.month(.abbreviated).year())")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

        default: // accessoryCircular
            Gauge(value: snapshot.totalProgress) {
                Image(systemName: "flame.fill")
            } currentValueLabel: {
                Text(snapshot.totalProgress, format: .percent.precision(.fractionLength(0)))
            }
            .gaugeStyle(.accessoryCircular)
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
