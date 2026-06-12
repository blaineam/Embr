//
//  PaymentAmountEntity.swift
//  Embr
//
//  App Intents entity for a payment amount. App Shortcut phrases can only
//  interpolate AppEnum/AppEntity parameters — never raw numbers — so this
//  wraps a Double in an entity:
//
//  - `suggestedEntities()` supplies the Siri speech vocabulary: common
//    denominations ($10…$1,000) plus every active debt's regular payment,
//    so "Log a fifty dollar payment in Embr" matches in one utterance.
//  - `EntityStringQuery` parses arbitrary typed/spoken values ("$62.50",
//    "1,000") so CUSTOM amounts resolve in Shortcuts and Siri follow-ups.
//

import AppIntents
import Foundation

struct PaymentAmountEntity: AppEntity {

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Payment Amount")
    static var defaultQuery = PaymentAmountQuery()

    let value: Double

    /// Canonical, locale-independent id ("50", "62.5") so identifiers
    /// round-trip exactly through the system store.
    var id: String {
        value == value.rounded() ? String(Int(value)) : String(value)
    }

    init(value: Double) {
        self.value = value
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(Self.displayText(for: value))")
    }

    // MARK: - Pure helpers (unit-tested)

    /// "$50" for whole amounts, "$62.50" when cents matter.
    static func displayText(for value: Double, locale: Locale = .current) -> String {
        let fractionDigits = value == value.rounded() ? 0 : 2
        return value.formatted(
            .currency(code: locale.currency?.identifier ?? "USD")
                .precision(.fractionLength(fractionDigits))
                .locale(locale)
        )
    }

    /// Parses a typed/spoken amount ("50", "$50", "1,000.25"). Returns nil
    /// for non-numeric, zero, or negative input.
    static func parse(_ string: String, locale: Locale = .current) -> Double? {
        guard !string.contains("-") else { return nil }
        var cleaned = string
        if let grouping = locale.groupingSeparator {
            cleaned = cleaned.replacingOccurrences(of: grouping, with: "")
        }
        if let decimal = locale.decimalSeparator, decimal != "." {
            cleaned = cleaned.replacingOccurrences(of: decimal, with: ".")
        }
        cleaned = cleaned.filter { "0123456789.".contains($0) }
        guard let value = Double(cleaned), value > 0, value.isFinite else { return nil }
        return value
    }

    /// Denominations Siri trains the \(\.$amount) phrase slot with.
    static let commonDenominations: [Double] = [10, 20, 25, 50, 75, 100, 150, 200, 250, 300, 500, 1000]

    /// Common denominations + the given regular payments, deduplicated and
    /// sorted. Non-positive payments are dropped.
    static func suggestedAmounts(including payments: [Double]) -> [Double] {
        let valid = payments.filter { $0 > 0 && $0.isFinite }
        return Set(commonDenominations + valid).sorted()
    }
}

struct PaymentAmountQuery: EntityQuery, EntityStringQuery {

    func entities(for identifiers: [String]) async throws -> [PaymentAmountEntity] {
        identifiers.compactMap { identifier in
            guard let value = Double(identifier), value > 0, value.isFinite else { return nil }
            return PaymentAmountEntity(value: value)
        }
    }

    /// Siri's phrase vocabulary: common denominations + each active debt's
    /// regular payment (the "default/minimum" the user actually says).
    func suggestedEntities() async throws -> [PaymentAmountEntity] {
        let payments = AppIntentsEnvironment.tracker().getDebts()
            .filter { $0.balance > 0.01 }
            .map(\.monthlyPayment)
        return PaymentAmountEntity.suggestedAmounts(including: payments)
            .map(PaymentAmountEntity.init)
    }

    /// Custom amounts: anything numeric the user types or says resolves.
    func entities(matching string: String) async throws -> [PaymentAmountEntity] {
        guard let value = PaymentAmountEntity.parse(string) else { return [] }
        return [PaymentAmountEntity(value: value)]
    }
}
