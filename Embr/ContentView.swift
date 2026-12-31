//
//  ContentView.swift
//  Embr
//
//  Created by Blaine Miller on 9/27/24.
//

import SwiftUI
import MillerSuite
import MillerKit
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
    @State private var showAbout = false
    @State private var plusMoment: PlusMoment?

    /// Widget deep links that arrived before their debt was loaded (cold
    /// launch from a widget tap can beat the iCloud KVS sync). Drained from
    /// onReceive(debtTracker.$debts) once the debt shows up.
    @State private var pendingDeepLink = PendingDeepLinkQueue()

    @State private var debtPayment: String = ""
    @State private var pendingIncrease: Debt?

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
                // The logo is centred on its own, so the buttons beside it never
                // push it off centre.
                ZStack {
                    Image("logo")
                        .resizable()
                        .renderingMode(.template)
                        .foregroundStyle(.tint)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 100, height: 30)
                        .accessibilityHidden(true)
                    HStack(alignment: .center) {
                        // Was a 30×30 clear spacer, there only to keep the logo
                        // centered. It's now the way into About & Support: the
                        // header is the one piece of chrome on screen in every
                        // state (empty, portrait, landscape), so support and the
                        // rating ask stop depending on having debts and scrolling
                        // past all of them.
                        Button {
                            showAbout = true
                        } label: {
                            Image(systemName: "info.circle")
                                .imageScale(.large)
                                .foregroundStyle(.tint)
                        }
                        .frame(width: 30, height: 30)
                        .accessibilityLabel("About & Support")
                        .accessibilityIdentifier("info.circle")
                        Spacer()
                        // Quiet once Embr Plus is theirs, and until the App Store has answered.
                        SuitePlansButton(owned: debtTracker.access != .free,
                                         colors: [EmbrPalette.buttonStart, EmbrPalette.buttonEnd], compact: true) {
                            plusMoment = .browse
                        }
                        .accessibilityIdentifier("dashboard.plans")
                        Button(action: addDebt) {
                            Image(systemName: "plus.rectangle.fill").imageScale(.large)
                                .foregroundStyle(.tint)
                        }
                        .accessibilityLabel("Add Debt")
                        .accessibilityIdentifier("plus.rectangle.fill")
                    }
                }.padding()
                if debtTracker.debts.isEmpty {
                    Spacer()
                    VStack {
                        Text("Currently you don't have any debts.")
                            .accessibilityIdentifier("dashboard.emptyState")
                        Text("Add your first debt to get started.")
                    }
                    Spacer()
                } else {
                    if proxy.size.width > proxy.size.height {
                        HStack {
                            VStack {
                                ChartView(dataCollection: ChartData(debtTracker.generateChartData().chartData)).background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                                    .accessibilityElement(children: .contain)
                                    .accessibilityIdentifier("dashboard.chart")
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
                                addMoreCard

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
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("dashboard.paidOffHeader")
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
                                    .accessibilityElement(children: .contain)
                                    .accessibilityIdentifier("dashboard.chart")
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
                            addMoreCard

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
                                        // The whole header row toggles, not
                                        // just the text and chevron: a plain
                                        // button's Spacer is not hit-testable.
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("dashboard.paidOffHeader")
                                }
                            }

                            // Support and the rating ask used to live here, at
                            // the tail of the portrait list — below every debt
                            // card, absent in landscape, absent on an empty
                            // install. They're in AboutView now, one tap from
                            // the header in every state.
                        }
                        .listStyle(.plain)
                    }
                    
                }
            }.alert("Update Balance for \(paymentDebt?.name ?? "Debt")", isPresented: $presentPayDebt, actions: {
                TextField("New balance", text: $debtPayment)
                    .keyboardType(.decimalPad)
                
                Button("Save", action: {
                    guard var debt = paymentDebt else { return }
                    let entered = max(0, Double(debtPayment) ?? 0)
                    if debtTracker.balanceIncreaseNeedsReason(for: debt.id, newBalance: entered) {
                        debt.balance = entered
                        // Present after the alert has finished dismissing; SwiftUI drops a
                        // dialog raised in the same pass.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { pendingIncrease = debt }
                        debtPayment = String(format: "%.2f", 0.0)
                        return
                    }
                    let newBalance = min(debt.startingBalance, max(0, Double(debtPayment) ?? 0))
                    if newBalance > debt.balance {
                        debt.startingBalance = (newBalance - debt.balance) + debt.startingBalance
                    }
                    debt.balance = newBalance
                    debtPayment = String(format: "%.2f", 0.0)
                    if let reason = debtTracker.freePlanReason(toBlock: debt) {
                        // After the alert is gone, as for the dialog above.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { plusMoment = PlusMoment(reason) }
                        return
                    }
                    debtTracker.save(debt)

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
            }.confirmationDialog("Why did the balance go up?", isPresented: Binding(get: { pendingIncrease != nil }, set: { if !$0 { pendingIncrease = nil } }), titleVisibility: .visible, actions: {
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
            }).alert("Delete Debt?", isPresented: $presentDeleteConfirmation, actions: {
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
            .sheet(isPresented: $showAbout) {
                AboutView(debtTracker: debtTracker)
            }
            .modifier(PlusPresentations(moment: $plusMoment, debtTracker: debtTracker, showsNote: debtDetail == nil))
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
            .onReceive(debtTracker.$debts) { debts in
                // Drain a queued widget route once its debt finishes loading.
                if let id = pendingDeepLink.debtsDidChange(isLoaded: { pending in
                    debts.contains { $0.id == pending }
                }), let debt = debts.first(where: { $0.id == id }) {
                    presentDebtDetail(debt)
                }
            }
        }
    }

    /// Open the form for a new debt, or the plans when the free plan is full.
    private func addDebt() {
        if let reason = debtTracker.freePlanReasonToBlockAdding {
            plusMoment = PlusMoment(reason)
        } else {
            focusedDebt = Debt()
        }
    }

    /// Handle widget deep links: embr://debt/<uuid> opens that debt's
    /// details, embr://summary brings up the dashboard. A debt link whose
    /// debt hasn't loaded yet (cold launch racing the iCloud KVS sync) is
    /// queued and presented from onReceive when the debt list updates.
    private func handleDeepLink(_ url: URL) {
        guard let link = DeepLink(url: url) else { return }
        switch link {
        case .summary:
            // Dashboard is the root view: dismiss anything covering it.
            _ = pendingDeepLink.handle(link, isLoaded: { _ in true })
            focusedDebt = nil
            debtDetail = nil
        case .debt:
            if let id = pendingDeepLink.handle(link, isLoaded: { debtTracker.getDebt($0) != nil }),
               let debt = debtTracker.getDebt(id) {
                presentDebtDetail(debt)
            }
        }
    }

    /// Present the detail sheet for a debt, dismissing the add/edit sheet
    /// first so the presentation can't be swallowed by an existing sheet.
    private func presentDebtDetail(_ debt: Debt) {
        focusedDebt = nil
        debtDetail = debt
    }

    // MARK: - Helper Views

    /// Only on a full free plan: where the next debt would go.
    @ViewBuilder
    private var addMoreCard: some View {
        if let reason = debtTracker.freePlanReasonToBlockAdding {
            AddMoreDebtsCard(reason: reason, action: addDebt)
                .listRowSeparator(.hidden)
        }
    }

    @ViewBuilder
    private func debtCardView(for debt: Debt) -> some View {
        DebtCardView(cardDebt: debt, debtTracker: debtTracker)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("debt-card-\(debt.id.uuidString)")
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
