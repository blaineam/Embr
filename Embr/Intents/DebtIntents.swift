//
//  DebtIntents.swift
//  Embr
//
//  Deep App Intents over the real dataset: log a payment, read balances and
//  payoff dates, total debt, and list debts. All values are returned so they
//  can be chained in Shortcuts.
//
//  Siri can run an intent from a locked device, so every one of them asks
//  for the device to be unlocked first (authenticationPolicy).
//

import AppIntents
import Foundation

// MARK: - Log a payment

struct AddPaymentIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static var title: LocalizedStringResource = "Log a Payment"
    static var description = IntentDescription(
        "Logs a payment toward one of your debts and updates its balance.",
        categoryName: "Payments"
    )

    @Parameter(title: "Debt")
    var debt: DebtEntity

    /// Entity-typed (not a raw Double) so App Shortcut phrases can carry the
    /// amount — "Log a fifty dollar payment in Embr" — and optional so the
    /// parameterless phrases fall back to the debt's regular payment.
    @Parameter(title: "Amount", description: "How much you paid. Leave empty to log the debt's regular payment.")
    var amount: PaymentAmountEntity?

    @Parameter(title: "Date", description: "When you made the payment. Defaults to now.")
    var date: Date?

    static var parameterSummary: some ParameterSummary {
        Summary("Log a \(\.$amount) payment toward \(\.$debt)") {
            \.$date
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let tracker = AppIntentsEnvironment.tracker()

        if let date, date > Date() {
            throw AddPaymentError.futureDate
        }

        let amountValue: Double
        if let amount {
            amountValue = amount.value
        } else {
            // No spoken/typed amount: default to the debt's regular payment,
            // asking only when one isn't configured.
            guard let current = tracker.getDebt(debt.id) else {
                throw PaymentError.debtNotFound
            }
            if current.monthlyPayment > 0 {
                amountValue = current.monthlyPayment
            } else {
                throw $amount.needsValueError("How much did you pay?")
            }
        }

        let result = try await MainActor.run {
            try PaymentLogic.applyPayment(of: amountValue, to: debt.id, in: tracker)
        }

        let currency = Locale.current.currencySymbol ?? "$"
        let dialog: IntentDialog
        if result.paidOff {
            dialog = "🎉 \(result.debtName) is paid off! Congratulations!"
        } else {
            dialog = "Logged \(currency)\(String(format: "%.2f", result.amountApplied)) toward \(result.debtName). \(currency)\(String(format: "%.2f", result.newBalance)) to go."
        }
        return .result(value: result.newBalance, dialog: dialog)
    }
}

enum AddPaymentError: Error, CustomLocalizedStringResourceConvertible {
    case futureDate

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .futureDate:
            return "The payment date can't be in the future."
        }
    }
}

// MARK: - Read balance

struct GetBalanceIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static var title: LocalizedStringResource = "Get Debt Balance"
    static var description = IntentDescription(
        "Returns the current balance of a debt.",
        categoryName: "Lookups"
    )

    @Parameter(title: "Debt")
    var debt: DebtEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Get the balance of \(\.$debt)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let tracker = AppIntentsEnvironment.tracker()
        guard let current = tracker.getDebt(debt.id) else {
            throw PaymentError.debtNotFound
        }
        let currency = Locale.current.currencySymbol ?? "$"
        return .result(
            value: current.balance,
            dialog: "\(current.name) has \(currency)\(String(format: "%.2f", current.balance)) remaining."
        )
    }
}

// MARK: - Payoff date

struct GetPayoffDateIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static var title: LocalizedStringResource = "Get Payoff Date"
    static var description = IntentDescription(
        "Returns the projected payoff date for a debt based on your current payment plan.",
        categoryName: "Lookups"
    )

    @Parameter(title: "Debt")
    var debt: DebtEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Get the payoff date for \(\.$debt)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Date> & ProvidesDialog {
        let tracker = AppIntentsEnvironment.tracker()
        guard let current = tracker.getDebt(debt.id) else {
            throw PaymentError.debtNotFound
        }
        if current.balance <= 0.01 {
            return .result(value: Date(), dialog: "\(current.name) is already paid off!")
        }
        let projection: Date? = await MainActor.run {
            if let date = tracker.calculatePayOffDate(current) {
                return date
            }
            // The projection loop stops once the remaining balance is smaller
            // than the next month's payments, which can end the simulation
            // one month before the payoff date is stamped. In that case the
            // debt clears the month after the last projected data point.
            let dataset = tracker.generateChartData()
            guard let projected = dataset.extraDebts.first(where: { $0.id == current.id }),
                  let lastPoint = projected.isolatedChartData.last,
                  lastPoint.amount > 0,
                  lastPoint.amount <= current.monthlyPayment * current.paymentSchedule.monthlyMultiplier else {
                return nil
            }
            return Calendar.current.date(byAdding: .month, value: 1, to: lastPoint.month)
        }
        guard let payoff = projection else {
            throw GetPayoffDateError.noProjection
        }
        let formatted = payoff.formatted(.dateTime.month(.wide).year())
        return .result(value: payoff, dialog: "\(current.name) is on track to be paid off in \(formatted).")
    }
}

enum GetPayoffDateError: Error, CustomLocalizedStringResourceConvertible {
    case noProjection

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noProjection:
            return "A payoff date couldn't be projected — check the debt's payment amount."
        }
    }
}

// MARK: - Total debt

struct GetTotalDebtIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static var title: LocalizedStringResource = "Get Total Debt"
    static var description = IntentDescription(
        "Returns the combined balance across all of your debts.",
        categoryName: "Lookups"
    )

    static var parameterSummary: some ParameterSummary {
        Summary("Get my total debt")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let tracker = AppIntentsEnvironment.tracker()
        let total = tracker.calculateCurrentBalance()
        let currency = Locale.current.currencySymbol ?? "$"
        let dialog: IntentDialog
        if total <= 0.01 {
            dialog = "You're debt free! 🎉"
        } else {
            dialog = "Your total debt is \(currency)\(String(format: "%.2f", total))."
        }
        return .result(value: total, dialog: dialog)
    }
}

// MARK: - List debts

struct ListDebtsIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static var title: LocalizedStringResource = "List Debts"
    static var description = IntentDescription(
        "Returns all of your debts so they can be used in other Shortcuts actions.",
        categoryName: "Lookups"
    )

    @Parameter(title: "Include Paid Off", default: false)
    var includePaidOff: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("List my debts") {
            \.$includePaidOff
        }
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[DebtEntity]> & ProvidesDialog {
        let tracker = AppIntentsEnvironment.tracker()
        let debts = tracker.getDebts()
            .filter { includePaidOff || $0.balance > 0.01 }
            .map(DebtEntity.init)
        return .result(
            value: debts,
            dialog: debts.isEmpty ? "You don't have any debts in Embr." : "You have \(debts.count) debt\(debts.count == 1 ? "" : "s")."
        )
    }
}
