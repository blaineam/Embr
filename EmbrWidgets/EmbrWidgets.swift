//
//  EmbrWidgets.swift
//  EmbrWidgets
//
//  Home screen + lock screen widgets for Embr: payoff progress and the next
//  payment coming due. Data comes from the WidgetSnapshot the app writes to
//  the shared App Group container. Every debt listed in the medium/large
//  families is its own Link (embr://debt/<uuid>); single-tap families use
//  widgetURL with the most relevant target. Styling is the Ember Glow brand
//  theme (EmbrTheme / EmberGlowBackground in Shared).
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
                .containerBackground(for: .widget) { EmberGlowBackground() }
        }
        .configurationDisplayName("Payoff Progress")
        .description("Track how far you've burned down your debts and when you'll be debt free.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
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
        .widgetURL(DeepLink.summary.url)
    }

    @ViewBuilder
    private var emptyState: some View {
        switch family {
        case .accessoryInline:
            Text("Embr: add a debt to begin")
        default:
            VStack(spacing: 4) {
                flameAccent
                Text("Add a debt in Embr to start your payoff plan.")
                    .font(.caption2)
                    .multilineTextAlignment(.center)
            }
            .fontDesign(.rounded)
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
            .tint(EmbrTheme.emberGaugeGradient)

        case .accessoryInline:
            Text("\(Image(systemName: "flame.fill")) \(snapshot.totalProgress, format: .percent.precision(.fractionLength(0))) debt free")

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Debt payoff")
                    .font(.headline)
                Gauge(value: snapshot.totalProgress) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
                    .tint(EmbrTheme.emberGaugeGradient)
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
                        Link(destination: DeepLink.debt(debt.id).url) {
                            debtRow(debt)
                        }
                    }
                    if snapshot.activeDebts.isEmpty {
                        debtFreeBanner
                    }
                }
            }
            .fontDesign(.rounded)
            .padding(.vertical, 4)

        case .systemLarge:
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    flameAccent
                    Text("Payoff Progress")
                        .font(.headline.weight(.semibold))
                    Spacer()
                    if let payoff = snapshot.projectedPayoffDate {
                        Text("Free \(payoff, format: .dateTime.month(.abbreviated).year())")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack {
                    Spacer()
                    totalGauge(snapshot)
                    Spacer()
                }
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(snapshot.activeDebts.prefix(4)) { debt in
                        Link(destination: DeepLink.debt(debt.id).url) {
                            debtRow(debt)
                        }
                    }
                    if snapshot.activeDebts.isEmpty {
                        debtFreeBanner
                    }
                }
                Spacer(minLength: 0)
            }
            .fontDesign(.rounded)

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
            .fontDesign(.rounded)
        }
    }

    /// One tappable debt line: name + balance over an ember progress bar.
    private func debtRow(_ debt: DebtWidgetInfo) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(debt.name)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Spacer()
                Text("\(currency)\(debt.balance, specifier: "%.0f")")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: debt.progress)
                .tint(EmbrTheme.emberGradient)
        }
    }

    private var debtFreeBanner: some View {
        Text("You're debt free! 🎉")
            .font(.headline)
            .foregroundStyle(EmbrTheme.emberGradient)
    }

    private var flameAccent: some View {
        Image(systemName: "flame.fill")
            .foregroundStyle(EmbrTheme.emberGradient)
            .shadow(color: EmbrTheme.ember.opacity(0.6), radius: 4)
    }

    private func totalGauge(_ snapshot: WidgetSnapshot) -> some View {
        Gauge(value: snapshot.totalProgress) {
            Text("Paid off")
        } currentValueLabel: {
            Text(snapshot.totalProgress, format: .percent.precision(.fractionLength(0)))
                .font(.title3.weight(.bold))
                .foregroundStyle(EmbrTheme.emberGradient)
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .tint(EmbrTheme.emberGaugeGradient)
        .shadow(color: EmbrTheme.ember.opacity(0.45), radius: 5)
    }
}

// MARK: - Next payment widget

struct NextPaymentWidget: Widget {
    static let kind = "NextPaymentWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: SnapshotProvider()) { entry in
            NextPaymentWidgetView(entry: entry)
                .containerBackground(for: .widget) { EmberGlowBackground() }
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
                    .widgetURL(DeepLink.debt(next.debt.id).url)
            } else {
                emptyState
                    .widgetURL(DeepLink.summary.url)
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
                    .foregroundStyle(EmbrTheme.emberGradient)
                Text("No payments due")
                    .font(.caption)
            }
            .fontDesign(.rounded)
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
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(next.debt.name)
                    .font(.headline)
                    .lineLimit(2)
                if let amount = next.debt.nextPaymentAmount {
                    Text("\(currency)\(amount, specifier: "%.2f")")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(EmbrTheme.emberGradient)
                        .shadow(color: EmbrTheme.ember.opacity(0.4), radius: 3)
                }
                Text(next.dueDate, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .fontDesign(.rounded)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Previews

#Preview("Payoff small", as: .systemSmall) {
    PayoffProgressWidget()
} timeline: {
    SnapshotTimelineEntry.placeholder()
}

#Preview("Payoff medium", as: .systemMedium) {
    PayoffProgressWidget()
} timeline: {
    SnapshotTimelineEntry.placeholder()
}

#Preview("Payoff large", as: .systemLarge) {
    PayoffProgressWidget()
} timeline: {
    SnapshotTimelineEntry.placeholder()
}

#Preview("Payoff rectangular", as: .accessoryRectangular) {
    PayoffProgressWidget()
} timeline: {
    SnapshotTimelineEntry.placeholder()
}

#Preview("Next payment small", as: .systemSmall) {
    NextPaymentWidget()
} timeline: {
    SnapshotTimelineEntry.placeholder()
}
