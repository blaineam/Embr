//
//  SuiteGate.swift
//  Embr
//
//  What a Miller Suite membership means in Embr, kept pure so it is unit
//  tested. Suite and Ultimate both include Embr Plus.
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
}
