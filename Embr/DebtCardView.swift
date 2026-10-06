//
//  DebtCardView.swift
//  Embr
//
//  Created by Blaine Miller on 9/28/24.
//

import SwiftUI

struct DebtCardView: View {
    @State var cardDebt: Debt
    @ObservedObject var debtTracker: DebtTracker
    let currency: String = Locale.current.currencySymbol ?? "$"
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(debtTracker.getDebt(cardDebt.id)?.name ?? cardDebt.name)
                    .accessibilityIdentifier("debt-card-name")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Text("\((debtTracker.getDebt(cardDebt.id)?.balance ?? cardDebt.balance), specifier: currency + "%.2f")")
                    .font(.title3)
                    .foregroundStyle(.accent)
                    // Read as "<name>, balance $X" instead of a bare amount.
                    .accessibilityLabel(Text("Balance \((debtTracker.getDebt(cardDebt.id)?.balance ?? cardDebt.balance).embrCurrencyText)"))
                    .accessibilityIdentifier("debt-card-balance")
            }
            HStack {
                Text("Next Payment: \((debtTracker.calculateNextPaymentAmount(cardDebt) ?? cardDebt.monthlyPayment).embrCurrencyText)")
                    .accessibilityIdentifier("debt-card-nextPayment")
                    .font(.caption)
                Spacer()
                Text("Interest Rate: \(debtTracker.getDebt(cardDebt.id)?.interestRate ?? cardDebt.interestRate, specifier: "%.2f")%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text("Due Day: \(debtTracker.getDebt(cardDebt.id)?.dueDate ?? cardDebt.dueDate)")
                    .accessibilityIdentifier("debt-card-dueDay")
                    .font(.caption)
                Spacer()
                HStack {
                    Text("Payoff Date:")
                    Text(debtTracker.calculatePayOffDate(cardDebt) ?? Date(), format: .dateTime.month().year())
                }
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: (debtTracker.getDebt(cardDebt.id)?.startingBalance ?? cardDebt.startingBalance) - (debtTracker.getDebt(cardDebt.id)?.balance ?? cardDebt.balance), total: (debtTracker.getDebt(cardDebt.id)?.startingBalance ?? cardDebt.startingBalance))
                // The bar is informational; without this the accessibility
                // audit flags the thin progress track as a too-small hit area
                // because the whole card is tappable.
                .accessibilityRespondsToUserInteraction(false)
        }.padding()
            .background(Color(uiColor: .secondarySystemBackground))
            .cornerRadius(   10)
    }
}
#Preview {
    DebtCardView(cardDebt: Debt(name: "Acme Bank", balance: 1234.56, interestRate: 14.98, monthlyPayment: 12.34, startingBalance: 5678.90, dueDate: 5), debtTracker: DebtTracker([Debt(name: "Acme Bank", balance: 1234.56, interestRate: 14.98, monthlyPayment: 12.34, startingBalance: 5678.90, dueDate: 5)]))
}
