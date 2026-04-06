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
    @State private var selectedSchedule: ExtraPaymentSchedule = {
        let scheduleString = NSUbiquitousKeyValueStore.default.string(forKey: "EmbrExtraPaymentSchedule") ?? ""
        return ExtraPaymentSchedule(rawValue: scheduleString) ?? .monthly
    }()
    let currency: String = Locale.current.currencySymbol ?? "$"
    var body: some View {
        Button {
            #if DEBUG
            print("Configure Extra Payments Pressed")
            #endif
            presentExtraPayment = true
        } label: {
            if debtTracker.getExtraPayment().isZero {
                Text("With extra payments, you can pay off your debts faster.")
            } else {
                Text("Your extra \(debtTracker.extraPaymentSchedule.rawValue.lowercased()) payment of \(debtTracker.getExtraPayment(), specifier: currency + "%.2f") will allow you to pay off your debts at least \(debtTracker.calculatePayOffImprovement()) early.")
            }
        }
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
                        Text("Enter an amount you can make on top of your minimum payments.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Payment Schedule")
                            .font(.headline)
                        Picker("Schedule", selection: $selectedSchedule) {
                            ForEach(ExtraPaymentSchedule.allCases, id: \.self) { schedule in
                                Text(schedule.rawValue).tag(schedule)
                            }
                        }
                        .pickerStyle(SegmentedPickerStyle())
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
                    },
                    trailing: Button("Save") {
                        debtTracker.updateExtraPayment(Double(extraPayment) ?? 0)
                        debtTracker.updateExtraPaymentSchedule(selectedSchedule)
                        presentExtraPayment = false
                    }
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
