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
        HStack {
            VStack {
                Text("Total Balance")
                Text("\(debtTracker.debts.reduce(0) { $0 + $1.balance }, specifier: currency + "%.2f")")
            }
            Spacer()
            VStack {
                Text("Total Monthly")
                Text("\(debtTracker.debts.reduce(0) { $0 + $1.monthlyPayment } + debtTracker.getExtraPayment(), specifier: currency + "%.2f")")
            }
            Spacer()
            VStack {
                Text("Payoff Date")
                Text(debtTracker.calculatePayOffDate(), format: .dateTime.month().year())
            }
        }
    }
}
