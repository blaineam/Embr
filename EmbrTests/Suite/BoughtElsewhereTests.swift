//
//  BoughtElsewhereTests.swift
//  EmbrTests
//
//  A membership bought in another app reaches Embr as that app's signed record
//  in the shared store. The whole path, with a key of our own standing in for Apple's.
//

import CryptoKit
import XCTest
import MillerSuite
@testable import Embr

final class BoughtElsewhereTests: XCTestCase {
    private struct OneKey: SuiteTrust {
        let key: P256.Signing.PublicKey
        func leafKey(chain: [Data], at date: Date) throws -> P256.Signing.PublicKey { key }
    }

    private let apple = P256.Signing.PrivateKey()

    private func otherApp(_ catalog: SuiteCatalog) throws -> String {
        try XCTUnwrap(catalog.sellingBundleIDs.sorted().first { $0 != SuiteMembership.bundleID })
    }

    private func part(_ object: [String: Any]) throws -> String {
        try JSONSerialization.data(withJSONObject: object).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    /// The record another app left behind, and what Embr makes of it.
    private func status(_ tier: SuiteTier, _ period: SuitePeriod, revoked: Bool = false,
                        signedBy signer: P256.Signing.PrivateKey? = nil) async throws -> PlusStatus {
        let catalog = try XCTUnwrap(SuiteMembership.catalog())
        let seller = try otherApp(catalog)
        let product = SuiteProductID(bundleID: seller, tier: tier, period: period).string
        var payload: [String: Any] = ["bundleId": seller, "productId": product, "originalTransactionId": "7", "environment": "Xcode"]
        if period != .lifetime { payload["expiresDate"] = (Date().timeIntervalSince1970 + 86_400) * 1000 }
        if revoked { payload["revocationDate"] = Date().timeIntervalSince1970 * 1000 }
        let body = try part(["alg": "ES256", "x5c": ["AA=="]]) + "." + part(payload)
        let signature = try (signer ?? apple).signature(for: Data(body.utf8)).rawRepresentation.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        let shared = InMemoryEntitlementStore(value: SuiteEntitlement(
            tier: tier, productID: product, sourceBundleID: seller, originalTransactionID: "7",
            expiresAt: SuiteEntitlement.neverExpires, willAutoRenew: false, environment: .xcode,
            transactionJWS: body + "." + signature))
        let access = SuiteAccess(verifier: SuiteVerifier(trust: OneKey(key: apple.publicKey), allowedBundleIDs: catalog.sellingBundleIDs,
                                                         acceptedEnvironments: [.xcode]),
                                 stores: [shared], catalog: catalog)
        let standing = SuiteGate.standing(for: await access.refresh())
        return EmbrPlus.status(owned: [], standing: standing, earlier: .no, lastKnown: .free)
    }

    func testAMembershipBoughtInAnotherAppOpensPlus() async throws {
        for (tier, period, standing) in [(SuiteTier.suite, SuitePeriod.monthly, SuiteStanding.suite),
                                         (.ultimate, .yearly, .ultimate), (.ultimate, .lifetime, .lifetime)] {
            let found = try await status(tier, period)
            XCTAssertEqual(found, PlusStatus(access: .plus, source: .suite(standing)), "\(tier) \(period)")
        }
    }

    func testARefundedOrForgedRecordOpensNothing() async throws {
        let refunded = try await status(.suite, .yearly, revoked: true)
        XCTAssertEqual(refunded, PlusStatus(access: .free, source: nil))
        let forged = try await status(.ultimate, .lifetime, signedBy: P256.Signing.PrivateKey())
        XCTAssertEqual(forged, PlusStatus(access: .free, source: nil))
    }
}
