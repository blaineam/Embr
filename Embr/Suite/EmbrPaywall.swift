//
//  EmbrPaywall.swift
//  Embr
//
//  Embr's side of the plans screen: its colors, words and artwork. The layout
//  is the Miller Suite's own (SuitePaywallView), so every app's plans screen
//  gets better together. Prices always come from the App Store.
//
//  The words here are for people paying off debt. They encourage; they never
//  frighten, hurry or shame.
//

import MillerSuite
import SwiftUI

enum EmbrPaywall {
    /// Night going to ember, the colors of Embr's cards and App Store art.
    /// On these grounds the text is 9:1 or better, the secondary text 6:1 and
    /// the dark label on the button 6:1.
    static let theme = SuiteTheme(
        background: ["#12060C", "#3A0D14"],
        surface: "#2A0D16",
        surfaceStroke: "#5C2230",
        accent: ["#FF4A3D", "#FF7A28"],
        textPrimary: "#FFF4F0",
        textSecondary: "#E0B4AC",
        onAccent: "#1F0508",
        cornerRadius: 20,
        surfaceStyle: .solid)

    static func headline(_ moment: PlusMoment) -> String {
        switch moment {
        case .browse: String(localized: "Every debt, all the way to zero")
        case .debtCount: String(localized: "Room for every debt")
        case .totalOwed: String(localized: "Wherever you're starting from")
        case .schedule: String(localized: "Balances that keep up by themselves")
        case .celebration: String(localized: "Celebrate every payoff")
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
            return String(localized: "Get Embr Plus, or have it included with Miller Suite or Ultimate.")
        }
    }

    @MainActor static func content(_ moment: PlusMoment, source: PlusSource?) -> SuitePaywallContent {
        let debts = SuitePaywallContent.Feature(
            title: String(localized: "Every debt in one plan"),
            detail: debtsDetail,
            symbol: "creditcard.fill",
            preview: AnyViewBox(PlusArt(.debts)))
        let schedule = SuitePaywallContent.Feature(
            title: String(localized: "Payments on schedule"),
            detail: String(localized: "When a due date passes, Embr adds the interest and takes that payment off the balance for you. It only keeps count and never touches your bank."),
            symbol: "calendar",
            preview: AnyViewBox(PlusArt(.schedule)))
        let celebration = SuitePaywallContent.Feature(
            title: String(localized: "A real payoff celebration"),
            detail: String(localized: "Bring a debt to zero and the whole screen lights up. You earned it."),
            symbol: "sparkles",
            preview: AnyViewBox(PlusArt(.celebration)))

        // What brought them here comes first.
        let features = switch moment {
        case .browse, .debtCount, .totalOwed: [debts, schedule, celebration]
        case .schedule: [schedule, debts, celebration]
        case .celebration: [celebration, debts, schedule]
        }
        return SuitePaywallContent(
            appName: "Embr",
            headline: headline(moment),
            covers: covers(moment, source: source),
            features: features,
            hero: AnyViewBox(PlusArt(.hero)),
            supportNote: String(localized: "Paid features are completely optional. This is one of more than 24 apps that one person makes as a hobby project, not as a full-time job. Your support funds new features and the fixes each new device and software update requires. If you find it useful, it is appreciated, and the app keeps working either way."),
            termsURL: EmbrPlus.termsURL,
            privacyURL: EmbrPlus.privacyURL)
    }

    private static var debtsDetail: String {
        if let limit = FreePlan.totalLimitText() {
            return String(localized: "Cards, loans, all of them, whatever they add up to. Free tracks two, up to \(limit).")
        }
        return String(localized: "Cards, loans, all of them, whatever they add up to. Free tracks two.")
    }
}

/// Embr's artwork: the cards from its icon, going up in sparks. The picture is
/// still; the sparks drift over it unless the person prefers less motion.
struct PlusArt: View {
    enum Scene: String { case hero = "PlusHero", debts = "PlusDebts", schedule = "PlusSchedule", celebration = "PlusCelebration" }

    private let scene: Scene
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ scene: Scene) { self.scene = scene }

    var body: some View {
        Color.clear
            .overlay { Image(scene.rawValue).resizable().scaledToFill() }
            .overlay { if !reduceMotion, !isStill { Sparks(count: scene == .hero ? 34 : 14) } }
            .clipped()
            .accessibilityHidden(true)
    }

    /// UI tests wait for the app to go idle, which moving sparks would prevent.
    private var isStill: Bool {
        #if DEBUG
        return TestingConfiguration.isUITesting
        #else
        return false
        #endif
    }
}

/// Small embers rising and fading. Drawn in one canvas, at a gentle rate.
private struct Sparks: View {
    let count: Int

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            Canvas { context, size in
                let now = timeline.date.timeIntervalSinceReferenceDate
                for index in 0..<count {
                    // Fixed per spark, so each keeps its own path without any stored state.
                    let seed = Double(index)
                    let lane = (seed * 0.618_034).truncatingRemainder(dividingBy: 1)
                    let speed = 0.05 + 0.06 * (seed * 0.367).truncatingRemainder(dividingBy: 1)
                    let life = (now * speed + lane * 7.3).truncatingRemainder(dividingBy: 1)
                    let sway = sin(now * 0.9 + seed * 1.7) * 10
                    let radius = 1.0 + 1.8 * (seed * 0.271).truncatingRemainder(dividingBy: 1)
                    let center = CGPoint(x: lane * size.width + sway, y: size.height * (1.02 - life * 1.04))
                    let glow = Path(ellipseIn: CGRect(x: center.x - radius * 2.4, y: center.y - radius * 2.4,
                                                      width: radius * 4.8, height: radius * 4.8))
                    let dot = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                    let fade = sin(life * .pi)
                    context.fill(glow, with: .color(Color(red: 1, green: 0.36, blue: 0.2).opacity(0.22 * fade)))
                    context.fill(dot, with: .color(Color(red: 1, green: 0.66, blue: 0.5).opacity(0.9 * fade)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// The plans, as a sheet. Closes itself once something opens Embr Plus.
struct EmbrPlansSheet: View {
    let moment: PlusMoment
    @ObservedObject var debtTracker: DebtTracker
    @State private var model: SuitePaywallModel
    private let source: PlusSource?
    @Environment(\.dismiss) private var dismiss

    init(moment: PlusMoment, debtTracker: DebtTracker) {
        self.moment = moment
        self.debtTracker = debtTracker
        source = SuiteStore.shared.source
        _model = State(initialValue: SuiteStore.shared.makePlans())
    }

    var body: some View {
        SuitePaywallView(model: model, content: EmbrPaywall.content(moment, source: source), theme: EmbrPaywall.theme)
            .task {
                let wasOpen = debtTracker.access == .plus
                model.onPurchased = {
                    await SuiteStore.shared.refresh()
                    if !wasOpen, debtTracker.access == .plus { dismiss() }
                }
            }
            .onChange(of: model.plans.count) {
                // If the App Store left the preselected plan out, pick one it did list.
                if model.selectedPlan == nil { model.selected = model.plans.last?.id }
            }
    }
}
