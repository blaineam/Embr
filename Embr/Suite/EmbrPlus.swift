//
//  EmbrPlus.swift
//  Embr
//
//  What Embr Plus is made of and who has it. Pure, so it is unit tested;
//  SuiteStore.swift asks the App Store and FreePlan.swift holds the limits.
//

import Foundation
import MillerSuite

/// Why the paid features are open.
enum PlusSource: Equatable {
    /// Bought Embr while it cost money: everything, for good.
    case earlierBuyer
    /// Embr Plus, monthly or yearly.
    case subscription
    /// Embr Plus Lifetime.
    case lifetime
    /// A Miller Suite or Miller Ultimate plan, bought in any app.
    case suite(SuiteStanding)
}

struct PlusStatus: Equatable {
    var access: PlusAccess
    var source: PlusSource?
}

/// Everything here has to agree with App Store Connect and with the release
/// that goes free (docs/PLANS.md).
enum EmbrPlus {
    static let name = "Embr Plus"

    static let monthlyID = "com.blaineam.Embr.plus.monthly"
    static let yearlyID = "com.blaineam.Embr.plus.yearly"
    static let lifetimeID = "com.blaineam.Embr.plus.lifetime"
    static let subscriptionIDs = [monthlyID, yearlyID]

    /// Everyone who bought Embr keeps all of it, forever. The values name the
    /// release that goes out with the free price:
    ///   - no build sold for money may be numbered `firstFreeBuild` or higher;
    ///   - `freeSince` may be earlier than the real price drop (the build
    ///     number still covers a later buyer), never later.
    static let earlierBuyers = SuiteGrandfather.Cutoff(
        firstFreeBuild: 20,
        firstFreeMacVersion: "1.6.0",
        freeSince: Date(timeIntervalSince1970: 1_798_588_800),   // 2026-12-30 00:00 UTC
        stillPaid: false)

    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyURL = URL(string: "https://wemiller.com/privacy/")!
    static let manageSubscriptionsURL = URL(string: "https://apps.apple.com/account/subscriptions")!

    /// Puts the answers together. The one-time purchases come first: they
    /// never end, so they are what the person is told they have.
    /// - Parameter lastKnown: used only when the App Store couldn't say
    ///   whether Embr was bought earlier. That is not a no.
    static func status(owned: Set<String>, standing: SuiteStanding, earlier: SuiteGrandfather.Answer,
                       lastKnown: PlusAccess) -> PlusStatus {
        if earlier == .yes { return PlusStatus(access: .plus, source: .earlierBuyer) }
        if owned.contains(lifetimeID) { return PlusStatus(access: .plus, source: .lifetime) }
        if standing != .free { return PlusStatus(access: .plus, source: .suite(standing)) }
        if !owned.isDisjoint(with: subscriptionIDs) { return PlusStatus(access: .plus, source: .subscription) }
        if earlier == .unknown { return PlusStatus(access: lastKnown, source: nil) }
        return PlusStatus(access: .free, source: nil)
    }

    /// Whether Embr's own three plans are worth offering: to anyone without
    /// Plus, and to a subscriber who may want the yearly plan or the lifetime.
    static func offersOwnPlans(to source: PlusSource?) -> Bool {
        source == nil || source == .subscription
    }

    /// Whether a product would add nothing to what this person has, so it isn't
    /// offered. A membership bought in another app counts too, which keeps
    /// anyone from paying for the same thing twice.
    static func has(_ productID: String, source: PlusSource?, owned: Set<String>) -> Bool {
        if owned.contains(productID) { return true }
        guard case .suite(let standing) = source, let product = SuiteProductID.parse(productID) else { return false }
        // Bought here: Apple switches between monthly and yearly without charging twice.
        if owned.contains(where: { SuiteProductID.parse($0)?.tier == product.tier }) { return false }
        switch standing {
        case .free: return false
        case .suite: return product.tier == .suite
        case .ultimate: return product.period != .lifetime
        case .lifetime: return true
        }
    }

    /// Whether anything is left to buy.
    static func offersAnything(to source: PlusSource?) -> Bool {
        source != .suite(.lifetime)
    }
}

/// What brought someone to the plans, so the screen opens on that.
enum PlusMoment: String, Identifiable, CaseIterable {
    case browse, debtCount, totalOwed, schedule, celebration

    var id: String { rawValue }

    init(_ reason: FreePlan.Reason) {
        switch reason {
        case .debtCount: self = .debtCount
        case .totalOwed: self = .totalOwed
        }
    }
}
