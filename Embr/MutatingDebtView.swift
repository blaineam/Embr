//
//  MutatingDebtView.swift
//  Embr
//
//  Created by Blaine Miller on 9/27/24.
//

import SwiftUI

struct MutatingDebtView: View {
    @Environment(\.dismiss) private var dismiss
    let currency: String = Locale.current.currencySymbol ?? "$"

    @State var debt: Debt
    @StateObject var debtTracker: DebtTracker
    var body: some View {
        VStack {
            HStack {
                Button {
                    print("Close")
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill").imageScale(.large)
                        .foregroundStyle(.tint)
                }
                Spacer()
                Text("Debt")
                Spacer()
                Button {
                    print("Save")
                    debtTracker.save(debt)
                    dismiss()
                } label: {
                    Image(systemName: "checkmark.circle.fill").imageScale(
                        .large
                    )
                    .foregroundStyle(.tint)
                }
            }.padding()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                        Section("Name:") {
                            TextField("Acme bank", text: $debt.name)
                        }
                        Section("Current Balance:") {
                            HStack {
                                Text(currency)
                                TextField("0", value: $debt.balance, format: .number)
                                    .keyboardType(.decimalPad)
                            }
                        }
                        Section("Starting Balance:") {
                            HStack {
                                Text(currency)
                                TextField("0", value: $debt.startingBalance, format: .number)
                                    .keyboardType(.decimalPad)
                            }
                        }
                        Section("Monthly Payment:") {
                            HStack {
                                Text(currency)
                                TextField("0", value: $debt.monthlyPayment, format: .number)
                                    .keyboardType(.decimalPad)
                            }
                        }
                    Section("Interest Rate:") {
                        HStack {
                            TextFieldDynamicWidth(title:"0", value: $debt.interestRate).keyboardType(
                                .decimalPad)
                            Text("%")
                        }
                        }
                        Section("Due Date:") {
                            
                            Picker("\(debt.dueDate)", selection: $debt.dueDate) {
                                ForEach(1..<29) { day in
                                    Text(String(day)).tag(day)
                                }
                            }.pickerStyle(.automatic)
                        }
//                        Section {
//                            Toggle(isOn: $debt.reminder) {
//                                Text("Reminder")
//                            }
//                        }
                }.padding()
            }
        }
    }
}
