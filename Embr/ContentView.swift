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
    
    
    @State private var presentExtraPayment = false
    @State private var presentPayDebt = false
    @State private var presentDeleteConfirmation = false
    
    @State private var debtPayment: Double = 0
    @State private var extraPayment: Double = NSUbiquitousKeyValueStore.default.double(forKey: "EmbrMonthlyExtraPayment")
    
    let currency: String = Locale.current.currencySymbol ?? "$"
    var body: some View {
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
                Spacer()
                Button {
                    focusedDebt = Debt()
                    print("Add Debt Pressed")
                } label: {
                    Image(systemName: "plus.rectangle.fill").imageScale(.large)
                        .foregroundStyle(.tint)
                }
            }.padding()
            if debtTracker.debts.isEmpty {
                Spacer()
                VStack {
                    Text("Currently you don't have any debts.")
                    Text("Add your first debt to get started.")
                }
                Spacer()
            } else {
                       
                        List {
                            Section.init {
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
                                    TextField("Amount", value: $extraPayment, format: .number)
                                        .keyboardType(.decimalPad)
                                    
                                    Button("Save", action: {
                                        debtTracker.updateExtraPayment(extraPayment)
                                        
                                    })
                                    Button("Cancel", role: .cancel, action: {
                                        extraPayment = debtTracker.getExtraPayment()
                                        
                                    })
                                }, message: {
                                    Text("Enter an amount you can make each month on top of your minimum payments.")
                                })
                                ChartView(dataCollection: ChartData(debtTracker.generateChartData().chartData)).aspectRatio(contentMode: .fit).background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                                    .listRowSeparator(.hidden)
                                HStack {
                                    VStack {
                                        Text("Total Balance")
                                        Text("\(debtTracker.debts.reduce(0) { $0 + $1.balance }, specifier: currency + "%.2f")")
                                    }
                                    Spacer()
                                    VStack {
                                        Text("Total Monthly")
                                        Text("\(debtTracker.debts.reduce(0) { $0 + $1.monthlyPayment } + debtTracker.getExtraPayment(), specifier: currency + "%.2f")")
                                    }
                                    Spacer()
                                    VStack {
                                        Text("Payoff Date")
                                        Text(debtTracker.calculatePayOffDate(), format: .dateTime.month().year())
                                    }
                                }.padding().background(Color(uiColor: .secondarySystemBackground)).cornerRadius(10)
                                    .listRowSeparator(.hidden)
                                
                                    }
                            ForEach(debtTracker.getDebts()) { debt in
                                DebtCardView(cardDebt: debt, debtTracker: debtTracker).onTapGesture {
                                    debtDetail = debt
                                }.contextMenu(menuItems: {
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
                                    
                                })
                                
                                .listRowSeparator(.hidden)
                            }
                            .onMove { indices, newOffset in
                                debtTracker.move(fromOffsets: indices, toOffset: newOffset)
                            }
                        }
                        .listStyle(.plain)
                    }
        }.alert("Update Balance for \(paymentDebt?.name ?? "Debt")", isPresented: $presentPayDebt, actions: {
            TextField("New balance", value: $debtPayment, format: .number)
                .keyboardType(.decimalPad)
            
            Button("Save", action: {
                guard var debt = paymentDebt else { return }
                debt.balance = min(debt.startingBalance, max(0, debtPayment))
                debtTracker.save(debt)
                debtPayment = 0
                
            })
            Button("Cancel", role: .cancel, action: {
                debtPayment = 0
                
            })
        }, message: {
            Text("Enter the updated balance for this debt.")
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
    }
}


#Preview {
    ContentView(debtTracker: DebtTracker([Debt(name: "Acme Bank", balance: 1234.56, interestRate: 14.97, monthlyPayment: 123.45, startingBalance: 5678.90, dueDate: 5 )]))
    //ContentView()
}
