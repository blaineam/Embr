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
    @State var currentBalance: String = ""
    @State var startingBalance: String = ""
    @State var monthlyPayment: String = ""
    @State var interestRate: String = ""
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
                                TextField("0", text: $currentBalance)
                                    .keyboardType(.decimalPad)
                            }
                        }
                        Section("Starting Balance:") {
                            HStack {
                                Text(currency)
                                TextField("0", text: $startingBalance)
                                    .keyboardType(.decimalPad)
                            }
                        }
                        Section("Monthly Payment:") {
                            HStack {
                                Text(currency)
                                TextField("0", text: $monthlyPayment)
                                    .keyboardType(.decimalPad)
                            }
                        }
                    Section("Interest Rate:") {
                        HStack {
                            TextFieldDynamicWidth(title:"0", text: $interestRate).keyboardType(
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
            }.onAppear() {
                self.currentBalance = String(format: "%.2f", self.debt.balance)
                self.startingBalance = String(format: "%.2f", self.debt.startingBalance)
                self.monthlyPayment = String(format: "%.2f", self.debt.monthlyPayment)
                self.interestRate = String(format: "%.2f", self.debt.interestRate)
            }.onChange(of: self.currentBalance) { _, newValue in
                let workingValue = newValue.filter("0123456789.".contains)
                currentBalance = workingValue
                if Double(workingValue) == 0 {
                    currentBalance = ""
                }
                self.debt.balance = Double(workingValue) ?? 0
            }.onChange(of: self.startingBalance) { _, newValue in
                let workingValue = newValue.filter("0123456789.".contains)
                startingBalance = workingValue
                if Double(workingValue) == 0 {
                    startingBalance = ""
                }
                self.debt.startingBalance = Double(workingValue) ?? 0
            }.onChange(of: self.monthlyPayment) { _, newValue in
                let workingValue = newValue.filter("0123456789.".contains)
                monthlyPayment = workingValue
                if Double(workingValue) == 0 {
                    monthlyPayment = ""
                }
                self.debt.monthlyPayment = Double(workingValue) ?? 0
            }.onChange(of: self.interestRate) { _, newValue in
                let workingValue = newValue.filter("0123456789.".contains)
                interestRate = workingValue
                if Double(workingValue) == 0 {
                    interestRate = ""
                }
                self.debt.interestRate = Double(workingValue) ?? 0
            }
        }
    }
}
