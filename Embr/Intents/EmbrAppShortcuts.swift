//
//  EmbrAppShortcuts.swift
//  Embr
//
//  Zero-setup Siri / Shortcuts phrases.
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
            ],
            shortTitle: "Payoff Date",
            systemImageName: "calendar"
        )
    }
}
