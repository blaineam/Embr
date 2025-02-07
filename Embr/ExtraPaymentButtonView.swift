//
//  ExtraPaymentButtonView.swift
//  Embr
//
//  Created by Blaine Miller on 9/29/24.
//

import SwiftUI

struct ExtraPaymentButtonView: View {
    @ObservedObject var debtTracker: DebtTracker
    @State private var presentExtraPayment = false
    @State private var extraPayment: String = String(format: "%.2f", NSUbiquitousKeyValueStore.default.double(forKey: "EmbrMonthlyExtraPayment"))
    let currency: String = Locale.current.currencySymbol ?? "$"
    var body: some View {
        Button {
            print("Configure Extra Payments Pressed")
            presentExtraPayment = true
        } label: {
            if debtTracker.getExtraPayment().isZero {
                Text("With an extra monthly payment, you can pay off your debts faster.")
            } else {
                Text("Your extra monthly payment of \(debtTracker.getExtraPayment(), specifier: currency + "%.2f") will allow you to pay off your debts at least \(debtTracker.calculatePayOffImprovement()) early.")
            }
        }
        .frame(maxWidth: .infinity).padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
        .listRowSeparator(.hidden).alert("Update Extra Payment", isPresented: $presentExtraPayment, actions: {
            TextField("Amount", text: $extraPayment)
                .keyboardType(.decimalPad)
            
            Button("Save", action: {
                debtTracker.updateExtraPayment(Double(extraPayment) ?? 0)
                
            })
            Button("Cancel", role: .cancel, action: {
                extraPayment = String(format: "%.2f", debtTracker.getExtraPayment())
                
            })
        }, message: {
            Text("Enter an amount you can make each month on top of your minimum payments.")
        }).onChange(of: extraPayment) { _, newValue in
            let workingValue = newValue.filter("0123456789.".contains)
            extraPayment = workingValue
            if Double(workingValue) == 0 {
                extraPayment = ""
            }
        }
    }
}
