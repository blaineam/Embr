//
//  WatchPaymentViewModel.swift
//  Embr
//
//  View model backing the Apple Watch "Add Payment" flow. Lives in Shared so
//  the flow is unit-testable from the iOS test bundle with a mock store.
//

import Foundation

final class WatchPaymentViewModel: ObservableObject {

    enum Step: Equatable {
        case pickDebt
        case enterAmount
        case confirmed(PaymentResult)
        case failed(String)
    }

    @Published private(set) var step: Step = .pickDebt
    @Published var selectedDebtID: UUID?
    @Published var amount: Double = 25.0

    let minimumAmount: Double = 0.0
    let maximumAmount: Double = 100_000.0

    private let tracker: DebtTracker

    init(tracker: DebtTracker) {
        self.tracker = tracker
    }

    /// Debts that can still receive payments.
    var payableDebts: [Debt] {
        tracker.getDebts().filter { $0.balance > 0.01 }
    }

    var selectedDebt: Debt? {
        guard let id = selectedDebtID else { return nil }
        return tracker.getDebt(id)
    }

    func select(_ debt: Debt) {
        selectedDebtID = debt.id
        // Suggest the debt's effective monthly payment as a starting amount.
        let suggested = debt.monthlyPayment * debt.paymentSchedule.monthlyMultiplier
        amount = min(suggested > 0 ? suggested : 25.0, debt.balance)
        step = .enterAmount
    }

    /// Clamp crown/slider input into a sane range (and to the open balance).
    func clampAmount(_ proposed: Double) -> Double {
        var value = min(max(proposed, minimumAmount), maximumAmount)
        if let debt = selectedDebt {
            value = min(value, debt.balance)
        }
        return (value * 100).rounded() / 100
    }

    func confirmPayment() {
        guard let id = selectedDebtID else {
            step = .failed(PaymentError.debtNotFound.localizedDescription)
            return
        }
        do {
            let result = try PaymentLogic.applyPayment(of: clampAmount(amount), to: id, in: tracker)
            step = .confirmed(result)
        } catch {
            step = .failed(error.localizedDescription)
        }
    }

    func reset() {
        selectedDebtID = nil
        amount = 25.0
        step = .pickDebt
    }
}
