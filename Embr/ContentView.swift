//
//  ContentView.swift
//  Embr
//
//  Created by Blaine Miller on 9/27/24.
//

import SwiftUI
import Charts

struct ContentView: View {
    @State var focusedDebt: Debt?
    @State var debtDetail: Debt?
    @State var paymentDebt: Debt?
    @State var deleteDebt: Debt?
    
    @ObservedObject var debtTracker: DebtTracker = DebtTracker()
    
    
    @State private var presentPayDebt = false
    @State private var presentDeleteConfirmation = false
    @State private var showPaidOffDebts = false

    @State private var debtPayment: String = ""

    /// Active debts (balance > 0)
    private var activeDebts: [Debt] {
        debtTracker.getDebts().filter { $0.balance > 0.01 }
    }

    /// Paid off debts (balance <= 0)
    private var paidOffDebts: [Debt] {
        debtTracker.getDebts().filter { $0.balance <= 0.01 }
    }
    @Environment(\.horizontalSizeClass) private var sizeClass
    let currency: String = Locale.current.currencySymbol ?? "$"
    var body: some View {
        
        GeometryReader { proxy in
            VStack {
                HStack(alignment: .center) {
                    Color.clear.frame(width: 30, height: 30)
                    Spacer()
                    Image("logo")
                        .resizable()
                        .renderingMode(.template)
                        .foregroundStyle(.tint)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 100, height: 30)
                        .accessibilityHidden(true)
                    Spacer()
                    Button {
                        focusedDebt = Debt()
                        #if DEBUG
                        print("Add Debt Pressed")
                        #endif
                    } label: {
                        Image(systemName: "plus.rectangle.fill").imageScale(.large)
                            .foregroundStyle(.tint)
                    }
                    .accessibilityLabel("Add Debt")
                    .accessibilityIdentifier("plus.rectangle.fill")
                }.padding()
                if debtTracker.debts.isEmpty {
                    Spacer()
                    VStack {
                        Text("Currently you don't have any debts.")
                        Text("Add your first debt to get started.")
                    }
                    Spacer()
                } else {
                    if proxy.size.width > proxy.size.height {
                        HStack {
                            VStack {
                                ChartView(dataCollection: ChartData(debtTracker.generateChartData().chartData)).background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                                    .padding()
                            }
                            List {
                                Section.init {
                                    ExtraPaymentButtonView(debtTracker: debtTracker)
                                    DebtSummaryCardView(debtTracker: debtTracker).padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                                        .listRowSeparator(.hidden)

                                }
                                ForEach(activeDebts) { debt in
                                    debtCardView(for: debt)
                                }
                                .onMove { indices, newOffset in
                                    debtTracker.move(fromOffsets: indices, toOffset: newOffset)
                                }

                                // Paid off debts section (collapsible)
                                if !paidOffDebts.isEmpty {
                                    Section {
                                        if showPaidOffDebts {
                                            ForEach(paidOffDebts) { debt in
                                                debtCardView(for: debt)
                                            }
                                        }
                                    } header: {
                                        Button {
                                            withAnimation {
                                                showPaidOffDebts.toggle()
                                            }
                                        } label: {
                                            HStack {
                                                Text("Paid Off (\(paidOffDebts.count))")
                                                    .font(.headline)
                                                    .foregroundStyle(.secondary)
                                                Spacer()
                                                Image(systemName: showPaidOffDebts ? "chevron.up" : "chevron.down")
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .listStyle(.plain)
                        }
                    } else {
                        List {
                            Section.init {
                                ExtraPaymentButtonView(debtTracker: debtTracker)
                                ChartView(dataCollection: ChartData(debtTracker.generateChartData().chartData)).aspectRatio(contentMode: .fit).background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                                    .listRowSeparator(.hidden)
                                DebtSummaryCardView(debtTracker: debtTracker).padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                                        .listRowSeparator(.hidden)
                            }
                            ForEach(activeDebts) { debt in
                                debtCardView(for: debt)
                            }
                            .onMove { indices, newOffset in
                                debtTracker.move(fromOffsets: indices, toOffset: newOffset)
                            }

                            // Paid off debts section (collapsible)
                            if !paidOffDebts.isEmpty {
                                Section {
                                    if showPaidOffDebts {
                                        ForEach(paidOffDebts) { debt in
                                            debtCardView(for: debt)
                                        }
                                    }
                                } header: {
                                    Button {
                                        withAnimation {
                                            showPaidOffDebts.toggle()
                                        }
                                    } label: {
                                        HStack {
                                            Text("Paid Off (\(paidOffDebts.count))")
                                                .font(.headline)
                                                .foregroundStyle(.secondary)
                                            Spacer()
                                            Image(systemName: showPaidOffDebts ? "chevron.up" : "chevron.down")
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .listStyle(.plain)
                    }
                    
                }
            }.alert("Update Balance for \(paymentDebt?.name ?? "Debt")", isPresented: $presentPayDebt, actions: {
                TextField("New balance", text: $debtPayment)
                    .keyboardType(.decimalPad)
                
                Button("Save", action: {
                    guard var debt = paymentDebt else { return }
                    let newBalance = min(debt.startingBalance, max(0, Double(debtPayment) ?? 0))
                    if newBalance > debt.balance {
                        debt.startingBalance = (newBalance - debt.balance) + debt.startingBalance
                    }
                    debt.balance = newBalance
                    debtTracker.save(debt)
                    debtPayment = String(format: "%.2f", 0.0)
                    
                })
                Button("Cancel", role: .cancel, action: {
                    debtPayment = String(format: "%.2f", 0.0)
                    
                })
            }, message: {
                Text("Enter the updated balance for this debt.")
            }).onChange(of: debtPayment) { _, newValue in
                let workingValue = newValue.filter("0123456789.".contains)
                debtPayment = workingValue
                if Double(workingValue) == 0 {
                    debtPayment = ""
                }
            }.alert("Delete Debt?", isPresented: $presentDeleteConfirmation, actions: {
                Button("Delete", action: {
                    guard let debt = deleteDebt else { return }
                    debtTracker.delete(debt)
                })
                Button("Cancel", role: .cancel, action: {
                    
                })
            }, message: {
                Text("Are you sure you want to delete \(deleteDebt?.name ?? "Debt")")
            })
            .sheet(
                item: $focusedDebt, content: { debt in
                    
                    MutatingDebtView(debt: debt, debtTracker: debtTracker)
                    
                })
            .sheet(
                item: $debtDetail, content: { debt in

                    DebtDetailView(debt: debt, debtTracker: debtTracker)

                })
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
            .onOpenURL { url in
                handleDeepLink(url)
            }
        }
    }

    /// Handle widget deep links: embr://debt/<uuid> opens that debt's
    /// details, embr://summary just brings up the dashboard.
    private func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "embr" else { return }
        if url.host?.lowercased() == "debt",
           let idString = url.pathComponents.dropFirst().first,
           let id = UUID(uuidString: idString),
           let debt = debtTracker.getDebt(id) {
            debtDetail = debt
        }
    }

    // MARK: - Helper Views

    @ViewBuilder
    private func debtCardView(for debt: Debt) -> some View {
        DebtCardView(cardDebt: debt, debtTracker: debtTracker)
            .onTapGesture {
                debtDetail = debt
            }
            .contextMenu {
                Button {
                    debtDetail = debtTracker.getDebt(debt.id) ?? debt
                } label: {
                    HStack {
                        Image(systemName: "list.bullet.circle.fill")
                        Text("Details")
                    }
                }

                Button {
                    focusedDebt = debtTracker.getDebt(debt.id) ?? debt
                } label: {
                    HStack {
                        Image(systemName: "pencil.circle.fill")
                        Text("Edit")
                    }
                }

                Button {
                    paymentDebt = debtTracker.getDebt(debt.id) ?? debt
                    presentPayDebt = true
                } label: {
                    HStack {
                        Image(systemName: "dollarsign.circle.fill")
                        Text("Update Balance")
                    }
                }

                Divider()

                Button {
                    deleteDebt = debt
                    presentDeleteConfirmation = true
                } label: {
                    HStack {
                        Image(systemName: "trash.circle.fill")
                        Text("Delete Debt")
                    }
                }
            }
            .listRowSeparator(.hidden)
    }
}

#Preview {
    ContentView(debtTracker: DebtTracker([Debt(name: "Acme Bank", balance: 1234.56, interestRate: 14.97, monthlyPayment: 123.45, startingBalance: 5678.90, dueDate: 5 )]))
    //ContentView()
}
