//
//  EmbrWidgets.swift
//  EmbrWidgets
//
//  Home screen + lock screen widgets for Embr: payoff progress and the next
//  payment coming due. Data comes from the WidgetSnapshot the app writes to
//  the shared App Group container; tapping a widget deep links into the app.
//

import WidgetKit
import SwiftUI

@main
struct EmbrWidgetsBundle: WidgetBundle {
    var body: some Widget {
        PayoffProgressWidget()
        NextPaymentWidget()
    }
}

// MARK: - Timeline shared plumbing

extension SnapshotTimelineEntry {
    static func placeholder(date: Date = Date()) -> SnapshotTimelineEntry {
        SnapshotTimelineEntry(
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
                        payoffDate: Calendar.current.date(byAdding: .month, value: 9, to: date),
                        nextPaymentAmount: 150,
                        dueDay: 15
                    ),
                    DebtWidgetInfo(
                        id: UUID(),
                        name: "Car Loan",
                        balance: 4000,
                        startingBalance: 6000,
                        payoffDate: Calendar.current.date(byAdding: .month, value: 18, to: date),
                        nextPaymentAmount: 300,
                        dueDay: 1
                    ),
                ]
            ),
            relevance: nil
        )
    }
}

struct SnapshotProvider: TimelineProvider {
    let store: () -> WidgetSnapshotStore

    init(store: @escaping () -> WidgetSnapshotStore = { .shared }) {
        self.store = store
    }

    func placeholder(in context: Context) -> SnapshotTimelineEntry {
        .placeholder()
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotTimelineEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder())
        } else {
            completion(WidgetTimelineBuilder.entry(from: store().load(), at: Date()))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotTimelineEntry>) -> Void) {
        completion(WidgetTimelineBuilder.timeline(from: store().load(), at: Date()))
    }
}

// MARK: - Payoff progress widget

struct PayoffProgressWidget: Widget {
    static let kind = "PayoffProgressWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: SnapshotProvider()) { entry in
            PayoffProgressWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Payoff Progress")
        .description("Track how far you've burned down your debts and when you'll be debt free.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct PayoffProgressWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotTimelineEntry

    private var currency: String { Locale.current.currencySymbol ?? "$" }

    var body: some View {
        Group {
            if let snapshot = entry.snapshot, !snapshot.debts.isEmpty {
                content(snapshot)
            } else {
                emptyState
            }
        }
        .widgetURL(URL(string: "embr://summary"))
    }

    @ViewBuilder
    private var emptyState: some View {
        switch family {
        case .accessoryInline:
            Text("Embr: add a debt to begin")
        default:
            VStack(spacing: 4) {
                Image(systemName: "flame")
                Text("Add a debt in Embr to start your payoff plan.")
                    .font(.caption2)
                    .multilineTextAlignment(.center)
            }
        }
    }

    @ViewBuilder
    private func content(_ snapshot: WidgetSnapshot) -> some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: snapshot.totalProgress) {
                Image(systemName: "flame.fill")
            } currentValueLabel: {
                Text(snapshot.totalProgress, format: .percent.precision(.fractionLength(0)))
            }
            .gaugeStyle(.accessoryCircular)

        case .accessoryInline:
            Text("\(Image(systemName: "flame.fill")) \(snapshot.totalProgress, format: .percent.precision(.fractionLength(0))) debt free")

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Debt payoff")
                    .font(.headline)
                Gauge(value: snapshot.totalProgress) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
                if let payoff = snapshot.projectedPayoffDate {
                    Text("Free \(payoff, format: .dateTime.month(.abbreviated).year())")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

        case .systemMedium:
            HStack(spacing: 16) {
                totalGauge(snapshot)
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(snapshot.activeDebts.prefix(3)) { debt in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(debt.name)
                                    .font(.caption)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(currency)\(debt.balance, specifier: "%.0f")")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            ProgressView(value: debt.progress)
                                .tint(.orange)
                        }
                    }
                    if snapshot.activeDebts.isEmpty {
                        Text("You're debt free! 🎉")
                            .font(.headline)
                    }
                }
            }
            .padding(.vertical, 4)

        default: // systemSmall
            VStack(spacing: 6) {
                totalGauge(snapshot)
                if let payoff = snapshot.projectedPayoffDate {
                    Text("Debt free \(payoff, format: .dateTime.month(.abbreviated).year())")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private func totalGauge(_ snapshot: WidgetSnapshot) -> some View {
        Gauge(value: snapshot.totalProgress) {
            Text("Paid off")
        } currentValueLabel: {
            Text(snapshot.totalProgress, format: .percent.precision(.fractionLength(0)))
                .font(.title3)
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .tint(.orange)
    }
}

// MARK: - Next payment widget

struct NextPaymentWidget: Widget {
    static let kind = "NextPaymentWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: SnapshotProvider()) { entry in
            NextPaymentWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Next Payment Due")
        .description("See which payment is coming up next so you never miss one.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct NextPaymentWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotTimelineEntry

    private var currency: String { Locale.current.currencySymbol ?? "$" }

    private var next: (debt: DebtWidgetInfo, dueDate: Date)? {
        entry.snapshot?.nextPaymentDue(after: entry.date)
    }

    var body: some View {
        Group {
            if let next {
                content(next)
                    .widgetURL(URL(string: "embr://debt/\(next.debt.id.uuidString)"))
            } else {
                emptyState
                    .widgetURL(URL(string: "embr://summary"))
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        switch family {
        case .accessoryInline:
            Text("Embr: no payments due")
        default:
            VStack(spacing: 4) {
                Image(systemName: "checkmark.circle")
                Text("No payments due")
                    .font(.caption)
            }
        }
    }

    @ViewBuilder
    private func content(_ next: (debt: DebtWidgetInfo, dueDate: Date)) -> some View {
        switch family {
        case .accessoryCircular:
            VStack(spacing: 0) {
                Text(next.dueDate, format: .dateTime.day())
                    .font(.title3.bold())
                Text(next.dueDate, format: .dateTime.month(.abbreviated))
                    .font(.caption2)
            }

        case .accessoryInline:
            if let amount = next.debt.nextPaymentAmount {
                Text("\(next.debt.name): \(currency)\(amount, specifier: "%.0f") on \(next.dueDate, format: .dateTime.month(.abbreviated).day())")
            } else {
                Text("\(next.debt.name) due \(next.dueDate, format: .dateTime.month(.abbreviated).day())")
            }

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Next payment")
                    .font(.headline)
                Text(next.debt.name)
                    .font(.caption)
                    .lineLimit(1)
                HStack {
                    if let amount = next.debt.nextPaymentAmount {
                        Text("\(currency)\(amount, specifier: "%.2f")")
                    }
                    Text(next.dueDate, format: .dateTime.month(.abbreviated).day())
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

        default: // systemSmall
            VStack(alignment: .leading, spacing: 6) {
                Label("Next payment", systemImage: "calendar.badge.clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(next.debt.name)
                    .font(.headline)
                    .lineLimit(2)
                if let amount = next.debt.nextPaymentAmount {
                    Text("\(currency)\(amount, specifier: "%.2f")")
                        .font(.title3.bold())
                        .foregroundStyle(.orange)
                }
                Text(next.dueDate, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
