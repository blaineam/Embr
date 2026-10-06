//
//  AddPaymentView.swift
//  EmbrWatch
//
//  The one write action on the wrist: pick a debt, dial in an amount with the
//  Digital Crown, confirm. The payment flows through the same DebtTracker
//  pipeline as the phone app (encrypted iCloud KVS), so everything stays in
//  sync.
//

import SwiftUI

struct AddPaymentView: View {
    @StateObject var viewModel: WatchPaymentViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        switch viewModel.step {
        case .pickDebt:
            pickDebt
        case .enterAmount:
            enterAmount
        case .confirmed(let result):
            confirmation(result)
        case .failed(let message):
            failure(message)
        }
    }

    private var pickDebt: some View {
        List(viewModel.payableDebts) { debt in
            Button {
                viewModel.select(debt)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(debt.name)
                        .font(.caption)
                        .lineLimit(1)
                    Text(verbatim: debt.balance.embrCurrencyText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityIdentifier("watch.pick-\(debt.id.uuidString)")
        }
        .navigationTitle("Pick a Debt")
    }

    private var enterAmount: some View {
        VStack(spacing: 10) {
            Text(viewModel.selectedDebt?.name ?? "")
                .font(.caption)
                .lineLimit(1)
            Text(verbatim: viewModel.amount.embrCurrencyText)
                .font(.title2.bold())
                .foregroundStyle(.orange)
                .focusable(true)
                // Bounded by the debt's balance so the crown never turns past
                // what the clamp allows (it used to run to 100,000 and snap
                // back), and only a value that actually changed is assigned —
                // @Published re-renders on every assignment, equal or not.
                .digitalCrownRotation(
                    Binding(
                        get: { viewModel.amount },
                        set: { proposed in
                            let clamped = viewModel.clampAmount(proposed)
                            if clamped != viewModel.amount { viewModel.amount = clamped }
                        }
                    ),
                    from: viewModel.minimumAmount,
                    through: max(viewModel.minimumAmount + 1,
                                 min(viewModel.maximumAmount, viewModel.selectedDebt?.balance ?? viewModel.maximumAmount)),
                    by: 1.0,
                    sensitivity: .medium,
                    isContinuous: false,
                    isHapticFeedbackEnabled: true
                )
                .accessibilityIdentifier("payment-amount")
            HStack {
                Button("-10") { viewModel.amount = viewModel.clampAmount(viewModel.amount - 10) }
                    .accessibilityIdentifier("watch.amount.minus10")
                Button("+10") { viewModel.amount = viewModel.clampAmount(viewModel.amount + 10) }
                    .accessibilityIdentifier("watch.amount.plus10")
            }
            .font(.caption2)
            Button {
                viewModel.confirmPayment()
            } label: {
                Label("Log Payment", systemImage: "checkmark.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .disabled(viewModel.amount <= 0)
            .accessibilityIdentifier("watch.confirm")
        }
        // Clear the navigation bar: without this the debt name collides with
        // the "Amount" title (the VStack isn't a scroll view, so watchOS
        // doesn't inset it below the bar).
        .padding(.top, 14)
        .navigationTitle("Amount")
    }

    private func confirmation(_ result: PaymentResult) -> some View {
        VStack(spacing: 8) {
            Image(systemName: result.paidOff ? "party.popper.fill" : "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(.green)
            Text(result.paidOff ? "\(result.debtName) paid off!" : "Payment logged")
                .font(.headline)
                .accessibilityIdentifier("watch.result.title")
                .multilineTextAlignment(.center)
            Text("\(result.amountApplied.embrCurrencyText) → \(result.newBalance.embrCurrencyText) left")
                .font(.caption2)
                .accessibilityIdentifier("watch.result.detail")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Done") { dismiss() }
                .accessibilityIdentifier("watch.done")
        }
        .padding()
    }

    private func failure(_ message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
            Text(message)
                .font(.caption)
                .multilineTextAlignment(.center)
            Button("Try Again") { viewModel.reset() }
                .accessibilityIdentifier("watch.tryAgain")
        }
        .padding()
    }
}
