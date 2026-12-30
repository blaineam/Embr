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
    @State private var askIncreaseReason = false
    @State private var plusMoment: PlusMoment?
    /// Save was pressed and is waiting for Embr Plus.
    @State private var savesOncePlus = false
    var body: some View {
        VStack {
            HStack {
                Button {
                    #if DEBUG
                    print("Close")
                    #endif
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill").imageScale(.large)
                        .foregroundStyle(.tint)
                }
                .accessibilityLabel("Close")
                .accessibilityIdentifier("xmark.circle.fill")
                Spacer()
                Text("Debt")
                    .accessibilityIdentifier("form.title")
                Spacer()
                Button {
                    #if DEBUG
                    print("Save")
                    #endif
                    // Ensure all fields have valid values before saving
                    if !currentBalance.isEmpty, let balance = Double(currentBalance) {
                        debt.balance = balance
                        // If balance is zero, automatically set monthly payment to zero
                        if balance == 0 {
                            debt.monthlyPayment = 0
                        }
                    }
                    if !startingBalance.isEmpty, let starting = Double(startingBalance) {
                        debt.startingBalance = starting
                    }
                    if !monthlyPayment.isEmpty, let payment = Double(monthlyPayment) {
                        // Only update monthly payment if balance is not zero
                        if debt.balance != 0 {
                            debt.monthlyPayment = payment
                        }
                    }
                    if !interestRate.isEmpty, let rate = Double(interestRate) {
                        debt.interestRate = rate
                    }
                    
                    if debtTracker.balanceIncreaseNeedsReason(for: debt.id, newBalance: debt.balance) {
                        askIncreaseReason = true
                        return
                    }
                    if let reason = debtTracker.freePlanReason(toBlock: debt) {
                        // The form keeps everything typed so far.
                        savesOncePlus = true
                        plusMoment = PlusMoment(reason)
                        return
                    }
                    debtTracker.save(debt)
                    dismiss()
                } label: {
                    Image(systemName: "checkmark.circle.fill").imageScale(
                        .large
                    )
                    .foregroundStyle(.tint)
                }
                .accessibilityLabel("Save")
                .accessibilityIdentifier("checkmark.circle.fill")
                .confirmationDialog("Why did the balance go up?", isPresented: $askIncreaseReason, titleVisibility: .visible) {
                    Button("I spent more on this account") {
                        debtTracker.saveBalanceIncrease(debt, isNewSpending: true)
                        dismiss()
                    }
                    Button("Correct the auto-applied payments") {
                        debtTracker.saveBalanceIncrease(debt, isNewSpending: false)
                        dismiss()
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("New spending keeps your total paid off. A correction takes back progress that was applied automatically.")
                }
            }.padding()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                        Section("Name:") {
                            TextField("Acme bank", text: $debt.name)
                                .accessibilityIdentifier("debt-name-field")
                                .onChange(of: debt.name) { _, newValue in
                                    if newValue.count > 100 {
                                        debt.name = String(newValue.prefix(100))
                                    }
                                }
                        }
                        Section("Current Balance:") {
                            HStack {
                                Text(currency)
                                TextField("0", text: $currentBalance)
                                    .keyboardType(.decimalPad)
                                    .accessibilityIdentifier("debt-current-balance-field")
                            }
                        }
                        Section("Starting Balance:") {
                            HStack {
                                Text(currency)
                                TextField("0", text: $startingBalance)
                                    .keyboardType(.decimalPad)
                                    .accessibilityIdentifier("debt-starting-balance-field")
                            }
                        }
                        Section(debt.paymentSchedule.paymentHeader) {
                            HStack {
                                Text(currency)
                                TextField("0", text: $monthlyPayment)
                                    .keyboardType(.decimalPad)
                                    .accessibilityIdentifier("debt-monthly-payment-field")
                            }
                        }
                    Section("Interest Rate:") {
                        HStack {
                            TextFieldDynamicWidth(title:"0", text: $interestRate).keyboardType(
                                .decimalPad)
                                .accessibilityIdentifier("debt-interest-rate-field")
                            Text("%")
                        }
                        }
                        Section("Due Date:") {
                            
                            Picker("\(debt.dueDate)", selection: $debt.dueDate) {
                                ForEach(1..<29) { day in
                                    Text(String(day)).tag(day)
                                }
                            }.pickerStyle(.automatic)
                            .accessibilityIdentifier("form.dueDate")
                        }
                        Section("Payment Schedule:") {
                            Picker("Payment Schedule", selection: $debt.paymentSchedule) {
                                ForEach(PaymentSchedule.allCases, id: \.self) { schedule in
                                    Text(schedule.localizedName).tag(schedule)
                                }
                            }
                            .pickerStyle(SegmentedPickerStyle())
                            .accessibilityIdentifier("form.schedule")
                        }
                        AutoApplySection(isOn: $debt.autoApplyPayments, access: debtTracker.access) {
                            plusMoment = .schedule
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
                // Only update debt.balance if we have a valid non-empty value
                if !workingValue.isEmpty, let parsedValue = Double(workingValue) {
                    self.debt.balance = parsedValue
                    
                    // If balance is zero, automatically set monthly payment to zero
                    if parsedValue == 0 {
                        self.debt.monthlyPayment = 0
                        self.monthlyPayment = "0"
                    }
                } else if workingValue.isEmpty {
                    // Allow empty string but don't change the balance until save
                    // self.debt.balance remains unchanged
                }
            }.onChange(of: self.startingBalance) { _, newValue in
                let workingValue = newValue.filter("0123456789.".contains)
                startingBalance = workingValue
                // Only update debt.startingBalance if we have a valid non-empty value
                if !workingValue.isEmpty, let parsedValue = Double(workingValue) {
                    self.debt.startingBalance = parsedValue
                } else if workingValue.isEmpty {
                    // Allow empty string but don't change the balance until save
                    // self.debt.startingBalance remains unchanged
                }
            }.onChange(of: self.monthlyPayment) { _, newValue in
                let workingValue = newValue.filter("0123456789.".contains)
                monthlyPayment = workingValue
                // Only update debt.monthlyPayment if we have a valid non-empty value
                if !workingValue.isEmpty, let parsedValue = Double(workingValue) {
                    self.debt.monthlyPayment = parsedValue
                } else if workingValue.isEmpty {
                    // Allow empty string but don't change the payment until save
                    // self.debt.monthlyPayment remains unchanged
                }
            }.onChange(of: self.interestRate) { _, newValue in
                let workingValue = newValue.filter("0123456789.".contains)
                interestRate = workingValue
                // Only update debt.interestRate if we have a valid non-empty value
                if !workingValue.isEmpty, let parsedValue = Double(workingValue) {
                    self.debt.interestRate = parsedValue
                } else if workingValue.isEmpty {
                    // Allow empty string but don't change the rate until save
                    // self.debt.interestRate remains unchanged
                }
            }
        }
        .sheet(item: $plusMoment, onDismiss: finishSaving) { moment in
            EmbrPlansSheet(moment: moment, debtTracker: debtTracker)
        }
    }

    /// Back from the plans: if Save was waiting and Plus is open now, save.
    private func finishSaving() {
        guard savesOncePlus else { return }
        savesOncePlus = false
        guard debtTracker.access.isOpen else { return }
        debtTracker.save(debt)
        dismiss()
    }
}
