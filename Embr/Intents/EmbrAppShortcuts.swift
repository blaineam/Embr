//
//  EmbrAppShortcuts.swift
//  Embr
//
//  Zero-setup Siri / Shortcuts phrases.
//
//  Parameterized phrases (\(\.$amount), \(\.$debt)) let one utterance carry
//  the payment amount or target debt — "Log a fifty dollar payment in
//  Embr" (App Intents allows at most ONE parameter per phrase, so amount
//  and debt get separate variants). The amount vocabulary comes from
//  PaymentAmountQuery's suggestedEntities (common denominations + each
//  debt's regular payment); the deferred AppShortcutsRegistrar re-pushes
//  it via updateAppShortcutParameters(). The parameterless variants stay:
//  without an amount the intent logs the debt's regular payment.
//

import AppIntents

struct EmbrAppShortcuts: AppShortcutsProvider {

    static var shortcutTileColor: ShortcutTileColor = .orange

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddPaymentIntent(),
            phrases: [
                "Log a payment in \(.applicationName)",
                "Add a payment in \(.applicationName)",
                "Record a debt payment in \(.applicationName)",
                "Log a \(\.$amount) payment in \(.applicationName)",
                "Add a \(\.$amount) payment in \(.applicationName)",
                "Pay \(\.$amount) in \(.applicationName)",
                "Log a payment toward \(\.$debt) in \(.applicationName)",
                "Log a payment on \(\.$debt) in \(.applicationName)",
            ],
            shortTitle: "Log Payment",
            systemImageName: "dollarsign.circle.fill"
        )
        AppShortcut(
            intent: GetTotalDebtIntent(),
            phrases: [
                "What's my total debt in \(.applicationName)",
                "How much debt do I have in \(.applicationName)",
                "Get my \(.applicationName) balance",
            ],
            shortTitle: "Total Debt",
            systemImageName: "creditcard.fill"
        )
        AppShortcut(
            intent: ListDebtsIntent(),
            phrases: [
                "List my debts in \(.applicationName)",
                "Show my \(.applicationName) debts",
            ],
            shortTitle: "List Debts",
            systemImageName: "list.bullet.rectangle"
        )
        AppShortcut(
            intent: GetPayoffDateIntent(),
            phrases: [
                "When will I be debt free in \(.applicationName)",
                "Get a payoff date from \(.applicationName)",
                "When will \(\.$debt) be paid off in \(.applicationName)",
                "Get the payoff date for \(\.$debt) in \(.applicationName)",
            ],
            shortTitle: "Payoff Date",
            systemImageName: "calendar"
        )
    }
}
