//
//  PaymentLogic.swift
//  Embr
//
//  Shared "log a payment" behavior used by the AddPayment App Intent (iOS)
//  and the Apple Watch payment flow. A payment reduces the debt's balance
//  (never below zero) and persists through the same DebtTracker pipeline the
//  app uses, so celebrations, encryption, iCloud sync, and widget snapshots
//  all behave identically no matter where the payment came from.
//

import Foundation

enum PaymentError: LocalizedError, Equatable {
    case invalidAmount
    case debtNotFound
    case alreadyPaidOff
    case storageUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidAmount: return String(localized: "The payment amount must be greater than zero.")
        case .debtNotFound: return String(localized: "That debt could not be found.")
        case .alreadyPaidOff: return String(localized: "That debt is already paid off.")
        case .storageUnavailable: return String(localized: "Your debts can't be saved securely right now. Unlock your device and try again.")
        }
    }
}

struct PaymentResult: Equatable {
    let debtName: String
    let amountApplied: Double
    let newBalance: Double
    let paidOff: Bool
}

enum PaymentLogic {

    /// Apply a payment to a debt and persist it via the tracker.
    /// - Returns: the applied result (amount is clamped to the open balance).
    @discardableResult
    static func applyPayment(
        of amount: Double,
        to debtID: UUID,
        in tracker: DebtTracker
    ) throws -> PaymentResult {
        guard amount > 0, amount.isFinite else { throw PaymentError.invalidAmount }
        guard var debt = tracker.getDebt(debtID) else { throw PaymentError.debtNotFound }
        guard debt.balance > 0.01 else { throw PaymentError.alreadyPaidOff }
        // Never report a payment as logged when it cannot be persisted (key
        // unavailable, or an unreadable cloud payload we must not overwrite).
        guard tracker.canPersist else { throw PaymentError.storageUnavailable }

        let applied = min(amount, debt.balance)
        debt.balance = max(debt.balance - applied, 0)
        tracker.save(debt)

        return PaymentResult(
            debtName: debt.name,
            amountApplied: applied,
            newBalance: debt.balance,
            paidOff: debt.balance <= 0.01
        )
    }
}
