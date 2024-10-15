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
                Spacer()
                VStack {
                    Text("Total Monthly")
                    Text("\(debtTracker.calculateMonthlyPayments(true), specifier: currency + "%.2f")")
                }
                Spacer()
                VStack {
                    Text("Payoff Date")
                    Text(debtTracker.calculatePayOffDate(), format: .dateTime.month().year())
                }
            }
            if debtTracker.calculateAmountPaid() >= 0.0 {
                Divider()
                Text("\(debtTracker.calculateAmountPaid(), specifier: currency + "%.2f") Paid so far!")
                ProgressView(value: debtTracker.calculateAmountPaid(), total: debtTracker.calculateStartingBalance())
            }
        }
    }
}
