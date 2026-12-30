//
//  PlansOffer.swift
//  Embr
//
//  Offers Embr Plus on its own, once, after the first payment that brought a
//  balance down, and then rarely (SuiteOfferPolicy has the rules). Never after
//  a balance went up, never over a payoff, and never to someone who has Plus.
//

import MillerSuite
import SwiftUI

@MainActor
enum PlansOffer {
    static let center = makeCenter()

    private static func makeCenter() -> SuiteOfferCenter {
        let center = SuiteOfferCenter(
            policy: SuiteOfferPolicy(appID: SuiteMembership.bundleID, rules: .utility),
            productIDs: EmbrPlus.subscriptionIDs + [EmbrPlus.lifetimeID],
            // A payoff has the screen to itself.
            isBusy: { DebtTracker.shared.showCelebration || DebtTracker.shared.payoffNote != nil },
            ownership: {
                await SuiteStore.shared.refresh()
                // Embr hasn't had an answer yet: not knowing isn't a no.
                guard DebtTracker.shared.access != .unknown else { return .unknown }
                return await .check(alreadyPaid: DebtTracker.shared.access == .plus)
            })
        center.isEnabled = !AppScreenshotMode.isActive
        #if DEBUG
        if TestingConfiguration.isUITesting { center.isEnabled = false }
        #endif
        return center
    }

    /// A new balance was saved. Only a lower one is a payment.
    static func balanceSaved(from before: Double, to after: Double) {
        if after < before { center.finishedSomething() }
    }

    /// Back on the dashboard. Waits for the alert or sheet to be gone.
    static func backOnDashboard() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { center.calmMoment() }
    }
}
