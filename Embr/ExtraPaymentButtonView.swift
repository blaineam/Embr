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
    // Filled from the tracker each time the sheet opens. (These used to be
    // read straight from NSUbiquitousKeyValueStore.default, which bypassed
    // the tracker's store: the screenshot demo and UI-test trackers showed
    // the device's real iCloud values here.)
    @State private var extraPayment: String = ""
    @State private var selectedSchedule: ExtraPaymentSchedule = .monthly
    let currency: String = Locale.current.currencySymbol ?? "$"
    var body: some View {
        Button {
            #if DEBUG
            print("Configure Extra Payments Pressed")
            #endif
            extraPayment = String(format: "%.2f", debtTracker.getExtraPayment())
            selectedSchedule = debtTracker.extraPaymentSchedule
            presentExtraPayment = true
        } label: {
            if debtTracker.getExtraPayment().isZero {
                Text("With extra payments, you can pay off your debts faster.")
            } else {
                Text(debtTracker.extraPaymentSchedule.improvementSentence(
                    amount: debtTracker.getExtraPayment().embrCurrencyText,
                    improvement: debtTracker.calculatePayOffImprovement()
                ))
            }
        }
        .accessibilityIdentifier("dashboard.extraPayment")
        .frame(maxWidth: .infinity).padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
        .listRowSeparator(.hidden)
        .sheet(isPresented: $presentExtraPayment) {
            NavigationView {
                VStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Payment Amount")
                            .font(.headline)
                        TextField("Amount", text: $extraPayment)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .accessibilityIdentifier("extra.amount")
                        Text("Enter an amount you can make on top of your minimum payments.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Payment Schedule")
                            .font(.headline)
                        Picker("Schedule", selection: $selectedSchedule) {
                            ForEach(ExtraPaymentSchedule.allCases, id: \.self) { schedule in
                                Text(schedule.localizedName).tag(schedule)
                            }
                        }
                        .pickerStyle(SegmentedPickerStyle())
                        .accessibilityIdentifier("extra.schedule")
                    }
                    
                    Spacer()
                }
                .padding()
                .navigationTitle("Extra Payments")
                .navigationBarTitleDisplayMode(.inline)
                .navigationBarItems(
                    leading: Button("Cancel") {
                        extraPayment = String(format: "%.2f", debtTracker.getExtraPayment())
                        selectedSchedule = debtTracker.extraPaymentSchedule
                        presentExtraPayment = false
                    }
                    .accessibilityIdentifier("extra.cancel"),
                    trailing: Button("Save") {
                        debtTracker.updateExtraPayment(Double(extraPayment) ?? 0)
                        debtTracker.updateExtraPaymentSchedule(selectedSchedule)
                        presentExtraPayment = false
                    }
                    .accessibilityIdentifier("extra.save")
                )
            }
        }
        .onChange(of: extraPayment) { _, newValue in
            let workingValue = newValue.filter("0123456789.".contains)
            extraPayment = workingValue
            if Double(workingValue) == 0 {
                extraPayment = ""
            }
        }
    }
}
