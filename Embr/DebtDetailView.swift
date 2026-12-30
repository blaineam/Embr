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
    @ObservedObject var debtTracker: DebtTracker
    @State var focusedDebt: Debt?
    @State private var presentPayDebt = false
    @State private var debtPayment: String = ""
    @State private var presentDeleteConfirmation = false
    @State private var pendingIncrease: Debt?
    @State private var plusMoment: PlusMoment?
    let currency: String = Locale.current.currencySymbol ?? "$"

    /// The debt as the tracker has it now. `debt` is the snapshot the sheet
    /// was opened with; rendering it left the header (balance, payment,
    /// payoff date) and the delete prompt stale after an Update Balance or an
    /// Edit made from this sheet.
    private var current: Debt { debtTracker.getDebt(debt.id) ?? debt }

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
                .accessibilityIdentifier("detail.close")
                Spacer()
                Text("Debt Details")
                    .accessibilityIdentifier("detail.title")
                Spacer()
                Color.clear.frame(width: 30, height: 30)
            }.padding()
            ScrollView {
                let chartData = debtTracker.getDebtChartData(current)
                ChartView(dataCollection: ChartData(chartData)).aspectRatio(contentMode: .fit).background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                    .listRowSeparator(.hidden)
                HStack {
                    VStack {
                        Text("Remaining Balance")
                        Text("\(current.balance, specifier: currency + "%.2f")")
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("detail.remainingBalance")
                    Spacer()
                    VStack {
                        Text("Monthly Payment")
                        Text("\(debtTracker.calculateNextPaymentAmount(current) ?? current.monthlyPayment, specifier: currency + "%.2f")")
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("detail.monthlyPayment")
                    Spacer()
                    VStack {
                        Text("Payoff Date")
                        Text(debtTracker.calculatePayOffDate(current) ?? Date(), format: .dateTime.month().year())
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("detail.payoffDate")
                }.padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                DebtCardView(cardDebt: debt, debtTracker: debtTracker)
                if current.autoApplyPayments {
                    if debtTracker.access.isOpen {
                        Label("Payments apply automatically on the due date.", systemImage: "arrow.triangle.2.circlepath")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("detail.autoApplyNote")
                    } else {
                        AutoApplyPausedNote { plusMoment = .schedule }
                    }
                }
                HStack {
                    Button {
                        presentPayDebt = true
                    } label: {
                        HStack {
                            Image(systemName: "dollarsign.circle.fill")
                            Text("Update Balance")
                        }
                    }
                    .accessibilityIdentifier("detail.updateBalance").frame(maxWidth: .infinity).padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                    Button {
                        focusedDebt = debtTracker.getDebt(debt.id)
                    } label: {
                        HStack {
                            Image(systemName: "pencil.circle.fill")
                            Text("Edit Debt")
                        }
                    }
                    .accessibilityIdentifier("detail.edit").frame(maxWidth: .infinity).padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                }
                Divider()
                Button {
                    presentDeleteConfirmation = true
                } label: {
                    HStack {
                        Image(systemName: "trash.circle.fill")
                        Text("Delete Debt")
                    }
                }
                .accessibilityIdentifier("detail.delete")
                .padding()
            }.padding()
        }.alert("Update Balance for \(debtTracker.getDebt(debt.id)?.name ?? debt.name)", isPresented: $presentPayDebt, actions: {
            TextField("New balance", text: $debtPayment)
                .keyboardType(.decimalPad)
            
            Button("Save", action: {
                var workingDebt = debtTracker.getDebt(debt.id) ?? debt
                let entered = max(0, Double(debtPayment) ?? 0)
                if debtTracker.balanceIncreaseNeedsReason(for: workingDebt.id, newBalance: entered) {
                    workingDebt.balance = entered
                    // Present after the alert has finished dismissing; SwiftUI drops a
                    // dialog raised in the same pass.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { pendingIncrease = workingDebt }
                } else {
                    let before = workingDebt.balance
                    workingDebt.balance = min(workingDebt.startingBalance, entered)
                    if let reason = debtTracker.freePlanReason(toBlock: workingDebt) {
                        // After the alert is gone, as for the dialog above.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { plusMoment = PlusMoment(reason) }
                    } else {
                        debtTracker.save(workingDebt)
                        // The offer itself waits until this sheet is closed.
                        PlansOffer.balanceSaved(from: before, to: workingDebt.balance)
                    }
                }
                debtPayment = String(format: "%.2f", 0.0)
                
            })
            Button("Cancel", role: .cancel, action: {
                debtPayment = String(format: "%.2f", 0.0)
                
            })
        }, message: {
            Text("Enter the updated balance for this debt.")
        }).confirmationDialog("Why did the balance go up?", isPresented: Binding(get: { pendingIncrease != nil }, set: { if !$0 { pendingIncrease = nil } }), titleVisibility: .visible, actions: {
            Button("I spent more on this account") {
                if let debt = pendingIncrease { debtTracker.saveBalanceIncrease(debt, isNewSpending: true) }
                pendingIncrease = nil
            }
            Button("Correct the auto-applied payments") {
                if let debt = pendingIncrease { debtTracker.saveBalanceIncrease(debt, isNewSpending: false) }
                pendingIncrease = nil
            }
            Button("Cancel", role: .cancel) { pendingIncrease = nil }
        }, message: {
            Text("New spending keeps your total paid off. A correction takes back progress that was applied automatically.")
        }).onChange(of: debtPayment) { _, newValue in
            let workingValue = newValue.filter("0123456789.".contains)
            debtPayment = workingValue
            if Double(workingValue) == 0 {
                debtPayment = ""
            }
        }.alert("Delete Debt?", isPresented: $presentDeleteConfirmation, actions: {
            Button("Delete", action: {
                debtTracker.delete(debt)
                dismiss()
            })
            Button("Cancel", role: .cancel, action: {
                
            })
        }, message: {
            Text("Are you sure you want to delete \(current.name)")
        })
        .sheet(
            item: $focusedDebt, content: { debt in

                MutatingDebtView(debt: debt, debtTracker: debtTracker)

            })
        .modifier(PlusPresentations(moment: $plusMoment, debtTracker: debtTracker))
        .overlay(
            Group {
                if debtTracker.showCelebration, let message = debtTracker.celebrationMessage {
                    CelebrationView(message: message) {
                        debtTracker.showCelebration = false
                        debtTracker.celebrationMessage = nil
                    }
                }
            }
        )
    }
}
