//
//  WatchComplicationFormat.swift
//  Embr
//
//  Pure string/number mapping for the watch accessory complications
//  (EmbrWatchWidgets). Every label the complication families render comes
//  from here, so the days-until-due math and the exact glanceable strings
//  ("Next: $150 · Jun 15", "Due in 3 days", "48% paid") are unit-testable
//  from the main test bundle. No UI, Foundation only — lives in Shared and
//  is covered by the app-logic coverage gate.
//

import Foundation

public enum WatchComplicationFormat {

    // MARK: - Empty state

    /// Whether the complication has real portfolio data to show. False shows
    /// the dignified flame + "Embr" empty state.
    public static func hasContent(_ snapshot: WidgetSnapshot?) -> Bool {
        guard let snapshot else { return false }
        return !snapshot.debts.isEmpty
    }

    // MARK: - Days-until-due math

    /// Whole calendar days from `now` to `dueDate` (0 = due today,
    /// 1 = due tomorrow), ignoring time-of-day on both ends.
    public static func daysUntilDue(from now: Date, to dueDate: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: dueDate)
        ).day ?? 0
    }

    // MARK: - Shared fragments

    /// "48% paid" — overall payoff progress.
    public static func percentPaidText(for snapshot: WidgetSnapshot, locale: Locale = .current) -> String {
        let percent = snapshot.totalProgress
            .formatted(.percent.precision(.fractionLength(0)).locale(locale))
        return String(localized: "\(percent) paid")
    }

    /// "$5,200" — remaining total balance, whole units, grouped.
    public static func balanceText(for snapshot: WidgetSnapshot, locale: Locale = .current) -> String {
        currencyText(snapshot.totalBalance, locale: locale)
    }

    /// "$150" — whole-unit currency in the user's locale.
    static func currencyText(_ amount: Double, locale: Locale = .current) -> String {
        amount.formatted(
            .currency(code: locale.currency?.identifier ?? "USD")
                .precision(.fractionLength(0))
                .locale(locale)
        )
    }

    /// "Jun 15" — abbreviated month + day.
    static func shortDateText(_ date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar)
                .month(.abbreviated)
                .day()
        )
    }

    // MARK: - Per-family labels

    /// Corner gauge label: countdown to the next payment — "Due today",
    /// "Due tomorrow", "Due in N days" — or "48% paid" when nothing is
    /// coming due.
    public static func cornerLabel(
        for snapshot: WidgetSnapshot,
        at now: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        guard let next = snapshot.nextPaymentDue(after: now, calendar: calendar) else {
            return percentPaidText(for: snapshot, locale: locale)
        }
        switch daysUntilDue(from: now, to: next.dueDate, calendar: calendar) {
        case 0: return String(localized: "Due today")
        case 1: return String(localized: "Due tomorrow")
        case let days: return String(localized: "Due in \(days) days")
        }
    }

    /// "$150 · Jun 15" (amount omitted when unknown → "Jun 15"), or nil when
    /// no payment is coming due. The rectangular family prefixes "Next".
    public static func nextPaymentText(
        for snapshot: WidgetSnapshot,
        at now: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String? {
        guard let next = snapshot.nextPaymentDue(after: now, calendar: calendar) else { return nil }
        var parts: [String] = []
        if let amount = next.debt.nextPaymentAmount {
            parts.append(currencyText(amount, locale: locale))
        }
        parts.append(shortDateText(next.dueDate, calendar: calendar, locale: locale))
        return parts.joined(separator: " · ")
    }

    /// Inline family: "Next: $150 · Jun 15", falling back to "48% paid"
    /// when no payment is upcoming.
    public static func inlineText(
        for snapshot: WidgetSnapshot,
        at now: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        if let payment = nextPaymentText(for: snapshot, at: now, calendar: calendar, locale: locale) {
            return String(localized: "Next: \(payment)")
        }
        return percentPaidText(for: snapshot, locale: locale)
    }
}
