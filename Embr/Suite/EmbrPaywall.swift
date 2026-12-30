//
//  EmbrPaywall.swift
//  Embr
//
//  Embr's side of the plans screen: its colors and words; EmbrArt.swift has the
//  pictures. The layout is the Miller Suite's own (SuiteShowcaseView), so every
//  app's plans screen gets better together. Prices always come from the App Store.
//
//  The words here are for people paying off debt. They encourage; they never
//  frighten, hurry or shame.
//

import MillerSuite
import SwiftUI

enum EmbrPaywall {
    /// Embr's red to rose, on a warm white by day and near black by night.
    static let light = SuiteTheme(background: ["#FFFDFC", "#FFF7F5"], surface: "#FFF2F1", surfaceStroke: "#EBCFCB",
                                  accent: ["#D92B1C", "#D11337"], textPrimary: "#1A0A0C", textSecondary: "#6E5558",
                                  onAccent: "#FFFFFF", cornerRadius: 20, motion: motion, titleDesign: .standard)
    static let dark = SuiteTheme(background: ["#110507", "#1A070A"], surface: "#281010", surfaceStroke: "#4E2A2C",
                                 accent: ["#FF573D", "#F1273F"], textPrimary: "#FFFFFF", textSecondary: "#CDB6B6",
                                 onAccent: "#110507", cornerRadius: 20, motion: motion, titleDesign: .standard)
    static let style = SuiteShowcaseStyle(light: light, dark: dark)

    /// UI tests wait for the app to go idle, which moving art would prevent.
    private static var motion: SuiteTheme.Motion {
        #if DEBUG
        return TestingConfiguration.isUITesting ? .none : .full
        #else
        return .full
        #endif
    }

    static func headline(_ moment: PlusMoment) -> String {
        switch moment {
        case .browse: String(localized: "Every debt, all the way to zero")
        case .debtCount: String(localized: "Room for every debt")
        case .totalOwed: String(localized: "Wherever you're starting from")
        case .schedule: String(localized: "Payments that log themselves")
        case .celebration: String(localized: "A finish worth cheering")
        }
    }

    /// The line under the headline: what is true for this person right now.
    static func covers(_ moment: PlusMoment, source: PlusSource?) -> String {
        switch source {
        case .earlierBuyer:
            return String(localized: "You bought Embr early, so all of it is yours for good. These plans open the paid features in the other Miller Suite apps.")
        case .lifetime:
            return String(localized: "Embr Plus is yours for good. These plans open the paid features in the other Miller Suite apps.")
        case .subscription, .suite:
            return String(localized: "Your plan is active. Thank you.") + " "
                + String(localized: "A subscription you already have keeps renewing until you cancel it in your Apple Account settings.")
        case nil:
            break
        }
        switch moment {
        case .debtCount:
            return String(localized: "The free plan tracks two debts at a time. Yours stay right here, and paying one off makes room for the next. Embr Plus tracks them all.")
        case .totalOwed:
            if let limit = FreePlan.totalLimitText() {
                return String(localized: "The free plan covers debts that add up to less than \(limit). Everything you've entered stays. Embr Plus works with any total.")
            }
            return String(localized: "Everything you've entered stays. Embr Plus works with any total.")
        case .browse, .schedule, .celebration:
            return String(localized: "Track them all, let payments log themselves, and cheer every finish.")
        }
    }

    @MainActor static func content(_ moment: PlusMoment, source: PlusSource?, owned: Set<String>) -> SuiteShowcaseContent {
        typealias Card = SuiteShowcaseContent.Card
        func debts(_ height: CGFloat) -> Card {
            Card(title: String(localized: "All of them in one place"),
                 detail: String(localized: "As many debts as you have, whatever they add up to."),
                 artHeight: height, art: AnyViewBox(DebtsScene()))
        }
        func schedule(_ height: CGFloat) -> Card {
            Card(title: String(localized: "Payments that log themselves"),
                 detail: String(localized: "Set the day once. Embr keeps count, and never touches your bank."),
                 artHeight: height, art: AnyViewBox(ScheduleScene()))
        }
        func celebration(_ height: CGFloat) -> Card {
            Card(title: String(localized: "A finish worth cheering"),
                 detail: String(localized: "Confetti for every debt you close."),
                 artHeight: height, art: AnyViewBox(PayoffScene()))
        }
        // What brought them here comes first, and large.
        let sections: [SuiteShowcaseContent.Section] = switch moment {
        case .browse, .debtCount, .totalOwed: [.card(debts(290)), .pair(schedule(166), celebration(166))]
        case .schedule: [.card(schedule(270)), .card(debts(290)), .card(celebration(210))]
        case .celebration: [.card(celebration(230)), .card(debts(290)), .card(schedule(270))]
        }
        let yearlyIsTheirs = owned.contains(EmbrPlus.yearlyID)
        return SuiteShowcaseContent(
            appName: "Embr",
            headline: headline(moment),
            subheadline: covers(moment, source: source),
            hero: AnyViewBox(EmbrHero()),
            sections: sections,
            // Someone on the yearly plan has only the lifetime left to gain.
            featured: yearlyIsTheirs ? [EmbrPlus.lifetimeID] : EmbrPlus.subscriptionIDs + [EmbrPlus.lifetimeID],
            preselected: yearlyIsTheirs ? EmbrPlus.lifetimeID : EmbrPlus.yearlyID,
            bundlesTitle: String(localized: "Or unlock every app I make"),
            bundles: [
                .init(tier: .suite, title: "Miller Suite", detail: String(localized: "Embr and every utility."),
                      art: AnyViewBox(PaywallBundles.wall(.suite, own: SuiteMembership.bundleID, colors: [EmbrPalette.sky, .blue]))),
                .init(tier: .ultimate, title: "Ultimate", detail: String(localized: "Every app and every game."),
                      art: AnyViewBox(PaywallBundles.wall(.ultimate, own: SuiteMembership.bundleID, colors: [EmbrPalette.violet, EmbrPalette.pink]))),
            ],
            freeNote: freeLine,
            supportNote: String(localized: "Paid features are completely optional. This is one of more than 24 apps that one person makes as a hobby project, not as a full-time job. Your support funds new features and the fixes each new device and software update requires. If you find it useful, it is appreciated, and the app keeps working either way."),
            termsURL: EmbrPlus.termsURL,
            privacyURL: EmbrPlus.privacyURL)
    }

    /// What everyone gets, plan or not.
    static var freeLine: String {
        if let limit = FreePlan.totalLimitText() {
            return String(localized: "Free for everyone: two debts at a time, less than \(limit) in all.")
        }
        return String(localized: "Free for everyone: two debts at a time.")
    }
}

/// The plans, as a sheet. Closes itself once something opens Embr Plus.
struct EmbrPlansSheet: View {
    @ObservedObject private var debtTracker: DebtTracker
    @State private var model: SuitePaywallModel
    @State private var store: SuiteModelShowcaseStore
    private let content: SuiteShowcaseContent
    @Environment(\.dismiss) private var dismiss

    init(moment: PlusMoment, debtTracker: DebtTracker) {
        self.debtTracker = debtTracker
        let suite = SuiteStore.shared
        let model = suite.makePlans()
        _model = State(initialValue: model)
        _store = State(initialValue: SuiteModelShowcaseStore(model: model) { id, _ in
            EmbrPlus.has(id, source: SuiteStore.shared.source, owned: SuiteStore.shared.owned)
        })
        content = EmbrPaywall.content(moment, source: suite.source, owned: suite.owned)
    }

    var body: some View {
        // A purchase closes the screen; so does a restore that opens Embr Plus.
        SuiteShowcaseView(store: store, content: content, style: EmbrPaywall.style)
            .onAppear { model.onPurchased = { await SuiteStore.shared.refresh() } }
            .onChange(of: debtTracker.access) { if debtTracker.access == .plus { dismiss() } }
    }
}
