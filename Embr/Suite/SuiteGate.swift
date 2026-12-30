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
enum SuiteStanding: Int, Equatable {
    case free, suite, ultimate, lifetime
}

enum SuiteGate {
    /// Embr is a utility, so Suite and Ultimate cover it and Player Won does not.
    static func standing(for entitlement: SuiteEntitlement?, now: Date = Date()) -> SuiteStanding {
        guard let entitlement, entitlement.isActive(at: now), entitlement.tier.covers(.utility) else { return .free }
        if entitlement.isLifetime { return .lifetime }
        return entitlement.tier == .ultimate ? .ultimate : .suite
    }

    /// The same, read from the purchases StoreKit itself verified in Embr.
    /// The shared record can fail to read or save; what someone bought right
    /// here must open all the same.
    static func standing(owned: Set<String>) -> SuiteStanding {
        let all = owned.compactMap(SuiteProductID.parse).filter { $0.tier.covers(.utility) }.map { product -> SuiteStanding in
            if product.period == .lifetime { return .lifetime }
            return product.tier == .ultimate ? .ultimate : .suite
        }
        return best(all)
    }

    static func best(_ standings: [SuiteStanding]) -> SuiteStanding {
        standings.max { $0.rawValue < $1.rawValue } ?? .free
    }
}
