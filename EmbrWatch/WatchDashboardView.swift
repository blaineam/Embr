//
//  WatchDashboardView.swift
//  EmbrWatch
//
//  Payoff progress rings: total portfolio ring up top, then a ring per debt
//  (ordered like the phone app). One action: log a payment.
//

import SwiftUI

struct WatchDashboardView: View {
    @ObservedObject var debtTracker: DebtTracker

    private var currency: String { Locale.current.currencySymbol ?? "$" }

    private var totalProgress: Double {
        let starting = debtTracker.calculateStartingBalance()
        guard starting > 0 else { return 0 }
        return min(max(debtTracker.calculateAmountPaid() / starting, 0), 1)
    }

    private var activeDebts: [Debt] {
        debtTracker.getDebts().filter { $0.balance > 0.01 }
    }

    var body: some View {
        Group {
            if debtTracker.debts.isEmpty {
                // Scrollable like the list, so Log Payment can be pulled into view here too.
                ScrollView {
                    VStack(spacing: 8) {
                        Image(systemName: "flame")
                            .font(.title2)
                            .foregroundStyle(.orange)
                        Text("No debts yet")
                            .font(.headline)
                            .accessibilityIdentifier("watch.empty")
                        Text("Add debts in Embr on your iPhone. They'll sync here through iCloud.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                }
            } else {
                List {
                    Section {
                        TotalProgressRingView(
                            progress: totalProgress,
                            balance: debtTracker.calculateCurrentBalance(),
                            currency: currency
                        )
                        .accessibilityIdentifier("watch.totalRing")
                        .listRowBackground(Color.clear)
                    }

                    Section("Debts") {
                        ForEach(activeDebts) { debt in
                            DebtRingRowView(debt: debt, currency: currency)
                                .accessibilityIdentifier("watch-debt-row-\(debt.id.uuidString)")
                        }
                        if activeDebts.isEmpty {
                            Text("All paid off! 🎉")
                                .font(.headline)
                                .accessibilityIdentifier("watch.allPaidOff")
                        }
                    }
                }
            }
        }
        .navigationTitle("Embr")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                NavigationLink {
                    AddPaymentView(viewModel: WatchPaymentViewModel(tracker: debtTracker))
                } label: {
                    Label("Log Payment", systemImage: "dollarsign.circle.fill")
                }
                .disabled(activeDebts.isEmpty)
                .accessibilityIdentifier("watch.logPayment")
            }
        }
        .onAppear {
            // Refresh complications with whatever state we just loaded/synced.
            debtTracker.refreshWidgetSnapshot()
        }
    }
}

struct TotalProgressRingView: View {
    let progress: Double
    let balance: Double
    let currency: String

    var body: some View {
        HStack {
            Spacer()
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .stroke(Color.orange.opacity(0.25), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(Color.orange, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text(progress, format: .percent.precision(.fractionLength(0)))
                            .font(.title3.bold())
                        Text("paid")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            // Longer translations ("remboursé") must stay
                            // inside the ring's 64pt opening.
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: 58)
                    }
                }
                .frame(width: 84, height: 84)
                Text("\(balance.embrWholeCurrencyText) to go")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}

struct DebtRingRowView: View {
    let debt: Debt
    let currency: String

    private var progress: Double {
        guard debt.startingBalance > 0 else { return 0 }
        return min(max((debt.startingBalance - debt.balance) / debt.startingBalance, 0), 1)
    }

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(Color.orange.opacity(0.25), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.orange, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(debt.name)
                    .font(.caption)
                    .lineLimit(1)
                Text(verbatim: debt.balance.embrCurrencyText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
}
