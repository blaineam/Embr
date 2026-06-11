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

    private var currency: String { Locale.current.currencySymbol ?? "$" }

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
                    Text("\(currency)\(debt.balance, specifier: "%.2f")")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Pick a Debt")
    }

    private var enterAmount: some View {
        VStack(spacing: 10) {
            Text(viewModel.selectedDebt?.name ?? "")
                .font(.caption)
                .lineLimit(1)
            Text("\(currency)\(viewModel.amount, specifier: "%.2f")")
                .font(.title2.bold())
                .foregroundStyle(.orange)
                .focusable(true)
                .digitalCrownRotation(
                    Binding(
                        get: { viewModel.amount },
                        set: { viewModel.amount = viewModel.clampAmount($0) }
                    ),
                    from: viewModel.minimumAmount,
                    through: viewModel.maximumAmount,
                    by: 1.0,
                    sensitivity: .medium,
                    isContinuous: false,
                    isHapticFeedbackEnabled: true
                )
                .accessibilityIdentifier("payment-amount")
            HStack {
                Button("-10") { viewModel.amount = viewModel.clampAmount(viewModel.amount - 10) }
                Button("+10") { viewModel.amount = viewModel.clampAmount(viewModel.amount + 10) }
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
                .multilineTextAlignment(.center)
            Text("\(currency)\(result.amountApplied, specifier: "%.2f") → \(currency)\(result.newBalance, specifier: "%.2f") left")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Done") { dismiss() }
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
        }
        .padding()
    }
}
