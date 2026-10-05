//
//  LocalizedDisplay.swift
//  Embr
//
//  Display text for values whose raw form is an English identifier.
//
//  The enums below keep English raw values because they are persisted (iCloud
//  KVS, Codable debts) and used as Swift Charts series keys, so the raw value
//  can never change. Showing that raw value in the UI printed English in every
//  language. Views show `localizedName` instead.
//
//  `embrCurrencyText` exists for a similar reason: `Text("…\(x, specifier:
//  currency + "%.2f")")` builds its catalog key at runtime ("Next Payment: €%.2f"),
//  which never matches an entry, so every sentence around an amount stayed
//  English. Formatting the amount first gives the sentence a stable "%@" key.
//

import Foundation

extension Double {
    /// The amount with the locale's currency symbol and two decimals, grouped
    /// the way the locale groups numbers ("$1,840.00", "€1.840,00").
    var embrCurrencyText: String { embrCurrencyText(in: .current) }

    /// Same, rounded to whole units ("$21,090") for tight spaces like the watch.
    var embrWholeCurrencyText: String { embrWholeCurrencyText(in: .current) }

    func embrCurrencyText(in locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        let number = formatter.string(from: NSNumber(value: self)) ?? String(format: "%.2f", self)
        return (locale.currencySymbol ?? "$") + number
    }

    func embrWholeCurrencyText(in locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        let number = formatter.string(from: NSNumber(value: self.rounded())) ?? String(format: "%.0f", self)
        return (locale.currencySymbol ?? "$") + number
    }
}

extension ChartCategory {
    var localizedName: String {
        switch self {
        case .payingExtra: return String(localized: "Paying Extra")
        case .payingMinimums: return String(localized: "Paying Minimums")
        }
    }
}

extension PaymentSchedule {
    var localizedName: String {
        switch self {
        case .monthly: return String(localized: "Monthly")
        case .biweekly: return String(localized: "Bi-weekly")
        case .quarterly: return String(localized: "Quarterly")
        case .annually: return String(localized: "Annually")
        }
    }

    /// Section header in the debt editor ("Monthly Payment:").
    var paymentHeader: String {
        switch self {
        case .monthly: return String(localized: "Monthly Payment:")
        case .biweekly: return String(localized: "Bi-weekly Payment:")
        case .quarterly: return String(localized: "Quarterly Payment:")
        case .annually: return String(localized: "Annual Payment:")
        }
    }
}

extension ExtraPaymentSchedule {
    var localizedName: String {
        switch self {
        case .monthly: return String(localized: "Monthly")
        case .biweekly: return String(localized: "Bi-weekly")
        case .quarterly: return String(localized: "Quarterly")
        case .annually: return String(localized: "Annually")
        }
    }

    /// The whole sentence per schedule: the schedule word sits mid-sentence
    /// and inflects differently in most languages, so it can't be spliced in.
    func improvementSentence(amount: String, improvement: String) -> String {
        switch self {
        case .monthly:
            return String(localized: "Your extra monthly payment of \(amount) will allow you to pay off your debts at least \(improvement) early.")
        case .biweekly:
            return String(localized: "Your extra bi-weekly payment of \(amount) will allow you to pay off your debts at least \(improvement) early.")
        case .quarterly:
            return String(localized: "Your extra quarterly payment of \(amount) will allow you to pay off your debts at least \(improvement) early.")
        case .annually:
            return String(localized: "Your extra annual payment of \(amount) will allow you to pay off your debts at least \(improvement) early.")
        }
    }
}
