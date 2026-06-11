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
                Spacer()
                VStack {
                    Text("Total Monthly")
                    Text("\(debtTracker.calculateMonthlyPayments(true), specifier: currency + "%.2f")")
                }
                .accessibilityElement(children: .combine)
                Spacer()
                VStack {
                    Text("Payoff Date")
                    Text(debtTracker.calculatePayOffDate(), format: .dateTime.month().year())
                }
                .accessibilityElement(children: .combine)
            }
            if debtTracker.calculateAmountPaid() >= 0.0 {
                Divider()
                Text("\(debtTracker.calculateAmountPaid(), specifier: currency + "%.2f") Paid so far!")
                ProgressView(value: debtTracker.calculateAmountPaid(), total: debtTracker.calculateStartingBalance())
                    .accessibilityRespondsToUserInteraction(false)
            }
        }
    }
}
