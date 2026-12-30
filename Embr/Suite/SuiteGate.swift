//
//  SuiteGate.swift
//  Embr
//
//  The rules for the Miller Suite screen, kept pure so they are unit tested.
//  Embr locks nothing, so a membership never changes what Embr does: these
//  only decide what the screen says and whether the way into it shows.
//

import Foundation
import MillerSuite

/// What this person holds that covers Embr.
enum SuiteStanding: Equatable {
    case free, suite, ultimate, lifetime
}

enum SuiteGate {
    /// Embr is a utility, so Suite and Ultimate cover it and Player Won does not.
    static func standing(for entitlement: SuiteEntitlement?, now: Date = Date()) -> SuiteStanding {
        guard let entitlement, entitlement.isActive(at: now), entitlement.tier.covers(.utility) else { return .free }
        if entitlement.isLifetime { return .lifetime }
        return entitlement.tier == .ultimate ? .ultimate : .suite
    }

    /// The way in shows only when the App Store listed something or something is owned.
    static func showsEntry(planCount: Int, standing: SuiteStanding) -> Bool {
        planCount > 0 || standing != .free
    }

    /// Nothing is left to buy once Ultimate Lifetime is owned.
    static func offersPlans(to standing: SuiteStanding) -> Bool {
        standing != .lifetime
    }

    /// Someone who subscribes and is about to buy the lifetime is told the
    /// subscription does not cancel itself.
    static func warnsAboutRunningSubscription(standing: SuiteStanding, buyingLifetime: Bool) -> Bool {
        buyingLifetime && (standing == .suite || standing == .ultimate)
    }
}
