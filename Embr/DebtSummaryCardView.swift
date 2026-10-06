//
//  DebtSummaryCardView.swift
//  Embr
//
//  Created by Blaine Miller on 9/29/24.
//

import SwiftUI

struct DebtSummaryCardView: View {
    @ObservedObject var debtTracker: DebtTracker
    let currency: String = Locale.current.currencySymbol ?? "$"
    var body: some View {
        VStack {
            HStack {
                VStack {
                    Text("Total Balance")
                    Text("\(debtTracker.calculateCurrentBalance(), specifier: currency + "%.2f")")
                }
                // Combine the caption with the formatted amount so VoiceOver
                // reads "Total Balance, $X" (a bare "$X" label fails the
                // human-readable accessibility audit).
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("summary.totalBalance")
                Spacer()
                VStack {
                    Text("Total Monthly")
                    Text("\(debtTracker.calculateMonthlyPayments(true), specifier: currency + "%.2f")")
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("summary.totalMonthly")
                Spacer()
                VStack {
                    Text("Payoff Date")
                    Text(debtTracker.calculatePayOffDate(), format: .dateTime.month().year())
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("summary.payoffDate")
            }
            if debtTracker.calculateAmountPaid() >= 0.0 {
                Divider()
                Text("\(debtTracker.calculateAmountPaid().embrCurrencyText) Paid so far!")
                    .accessibilityIdentifier("summary.amountPaid")
                ProgressView(value: debtTracker.calculateAmountPaid(), total: debtTracker.calculateStartingBalance())
                    .accessibilityRespondsToUserInteraction(false)
            }
        }
    }
}
