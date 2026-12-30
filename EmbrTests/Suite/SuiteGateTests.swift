//
//  SuiteGateTests.swift
//  EmbrTests
//

import XCTest
import MillerSuite
@testable import Embr

final class SuiteGateTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func entitlement(_ tier: SuiteTier, _ period: SuitePeriod, expiresIn: TimeInterval = 86_400) -> SuiteEntitlement {
        let id = SuiteProductID(bundleID: SuiteMembership.bundleID, tier: tier, period: period).string
        return SuiteEntitlement(tier: tier, productID: id, sourceBundleID: SuiteMembership.bundleID,
                                originalTransactionID: "1",
                                expiresAt: period == .lifetime ? SuiteEntitlement.neverExpires : now.addingTimeInterval(expiresIn),
                                willAutoRenew: false, environment: .xcode, transactionJWS: "")
    }

    func testStanding() {
        XCTAssertEqual(SuiteGate.standing(for: nil, now: now), .free)
        XCTAssertEqual(SuiteGate.standing(for: entitlement(.suite, .monthly), now: now), .suite)
        XCTAssertEqual(SuiteGate.standing(for: entitlement(.ultimate, .yearly), now: now), .ultimate)
        XCTAssertEqual(SuiteGate.standing(for: entitlement(.ultimate, .lifetime), now: now), .lifetime)
    }

    func testLapsedAndGamesOnlyMembershipsDoNotCount() {
        XCTAssertEqual(SuiteGate.standing(for: entitlement(.suite, .monthly, expiresIn: -60), now: now), .free)
        XCTAssertEqual(SuiteGate.standing(for: entitlement(.playerWon, .monthly), now: now), .free)
    }

    func testWhatWasBoughtInEmbrCountsWithoutTheSharedRecord() {
        func id(_ tier: SuiteTier, _ period: SuitePeriod) -> String {
            SuiteProductID(bundleID: SuiteMembership.bundleID, tier: tier, period: period).string
        }
        XCTAssertEqual(SuiteGate.standing(owned: []), .free)
        XCTAssertEqual(SuiteGate.standing(owned: [EmbrPlus.lifetimeID]), .free, "Embr's own plans aren't the Suite")
        XCTAssertEqual(SuiteGate.standing(owned: [id(.suite, .monthly)]), .suite)
        XCTAssertEqual(SuiteGate.standing(owned: [id(.suite, .monthly), id(.ultimate, .yearly)]), .ultimate)
        XCTAssertEqual(SuiteGate.standing(owned: [id(.ultimate, .lifetime), id(.suite, .yearly)]), .lifetime)
        XCTAssertEqual(SuiteGate.best([.suite, .free]), .suite)
    }

    func testBundledRegistrySellsFiveProducts() throws {
        let catalog = try XCTUnwrap(SuiteMembership.catalog())
        XCTAssertEqual(catalog.family(of: SuiteMembership.bundleID), .utility)
        XCTAssertEqual(StoreKitSuiteSource.productIDs(bundleID: SuiteMembership.bundleID, family: .utility), [
            "com.blaineam.Embr.suite.suite.monthly",
            "com.blaineam.Embr.suite.suite.yearly",
            "com.blaineam.Embr.suite.ultimate.monthly",
            "com.blaineam.Embr.suite.ultimate.yearly",
            "com.blaineam.Embr.suite.ultimate.lifetime",
        ])
    }
}
