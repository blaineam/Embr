//
//  DebtDetailView.swift
//  Embr
//
//  Created by Blaine Miller on 9/28/24.
//


import SwiftUI

struct DebtDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @State var debt: Debt
    @StateObject var debtTracker: DebtTracker
    @State var focusedDebt: Debt?
    @State private var presentPayDebt = false
    @State private var debtPayment: Double = 0
    @State private var presentDeleteConfirmation = false
    let currency: String = Locale.current.currencySymbol ?? "$"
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
                Text("Debt Details")
                Spacer()
                Color.clear.frame(width: 30, height: 30)
            }.padding()
            ScrollView {
                let chartData = debtTracker.getDebtChartData(debt)
                ChartView(dataCollection: ChartData(chartData)).aspectRatio(contentMode: .fit).background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                    .listRowSeparator(.hidden)
                HStack {
                    VStack {
                        Text("Remaining Balance")
                        Text("\(debt.balance, specifier: currency + "%.2f")")
                    }
                    Spacer()
                    VStack {
                        Text("Monthly Payment")
                        Text("\(debtTracker.calculateNextPaymentAmount(debt) ?? debt.monthlyPayment, specifier: currency + "%.2f")")
                    }
                    Spacer()
                    VStack {
                        Text("Payoff Date")
                        Text(debtTracker.calculatePayOffDate(debt) ?? Date(), format: .dateTime.month().year())
                    }
                }.padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                DebtCardView(cardDebt: debt, debtTracker: debtTracker)
                HStack {
                    Button {
                        presentPayDebt = true
                    } label: {
                        HStack {
                            Image(systemName: "dollarsign.circle.fill")
                            Text("Update Balance")
                        }
                    }.frame(maxWidth: .infinity).padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                    Button {
                        focusedDebt = debtTracker.getDebt(debt.id)
                    } label: {
                        HStack {
                            Image(systemName: "pencil.circle.fill")
                            Text("Edit Debt")
                        }
                    }.frame(maxWidth: .infinity).padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                }
                Divider()
                Button {
                    presentDeleteConfirmation = true
                } label: {
                    HStack {
                        Image(systemName: "trash.circle.fill")
                        Text("Delete Debt")
                    }
                }.padding()
            }.padding()
        }.alert("Update Balance for \(debtTracker.getDebt(debt.id)?.name ?? debt.name)", isPresented: $presentPayDebt, actions: {
            TextField("New balance", value: $debtPayment, format: .number)
                .keyboardType(.decimalPad)
            
            Button("Save", action: {
                var workingDebt = debtTracker.getDebt(debt.id) ?? debt
                workingDebt.balance = min(workingDebt.startingBalance, max(0, debtPayment))
                debtTracker.save(workingDebt)
                debtPayment = 0
                
            })
            Button("Cancel", role: .cancel, action: {
                debtPayment = 0
                
            })
        }, message: {
            Text("Enter the updated balance for this debt.")
        }).alert("Delete Debt?", isPresented: $presentDeleteConfirmation, actions: {
            Button("Delete", action: {
                debtTracker.delete(debt)
                dismiss()
            })
            Button("Cancel", role: .cancel, action: {
                
            })
        }, message: {
            Text("Are you sure you want to delete \(debt.name)")
        })
        .sheet(
            item: $focusedDebt, content: { debt in
                
                MutatingDebtView(debt: debt, debtTracker: debtTracker)
                
            })
    }
}
