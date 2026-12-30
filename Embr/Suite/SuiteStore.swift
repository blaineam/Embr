//
//  SuiteStore.swift
//  Embr
//
//  The Miller Suite's StoreKit and storage side. A membership bought here or in
//  another of the apps is shared through the Suite's keychain group and its
//  iCloud container; Apple's own signature is checked again on every read.
//

import Foundation
import MillerSuite
import Observation
import StoreKit

enum SuiteMembership {
    static let bundleID = "com.blaineam.Embr"
    /// `<team>.com.blainemiller.suite`: the keychain group every app of the Suite shares.
    static let keychainGroup = "8ZVSPZYSVF.com.blainemiller.suite"
    static let keychainService = "com.blainemiller.suite.entitlement"
    static let cloudContainer = "iCloud.com.blainemiller.suite"

    static func catalog() -> SuiteCatalog? {
        guard let url = Bundle.main.url(forResource: "miller-suite-registry", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? SuiteCatalog(registryJSON: data)
    }

    static let access: SuiteAccess? = {
        guard let url = Bundle.main.url(forResource: "AppleRootCA-G3", withExtension: "cer"),
              let root = try? Data(contentsOf: url), let catalog = catalog() else { return nil }
        // TestFlight and App Review buy in Apple's sandbox; an App Store install takes real purchases only.
        let verifier = SuiteVerifier.forThisBuild(trust: AppleChainTrust(rootCertificateDER: root),
                                                  allowedBundleIDs: catalog.sellingBundleIDs)
        let keychain = KeychainEntitlementStore(accessGroup: keychainGroup, service: keychainService)
        // CKContainer traps where the container is not in the signed entitlements, as in the simulator.
        #if targetEnvironment(simulator)
        let stores: [any SuiteEntitlementStore] = [keychain]
        #else
        let stores: [any SuiteEntitlementStore] = [keychain, CloudKitEntitlementStore(containerID: cloudContainer)]
        #endif
        return SuiteAccess(verifier: verifier, stores: stores,
                           own: StoreKitSuiteSource(bundleID: bundleID), catalog: catalog)
    }()
}

@MainActor
@Observable
final class SuiteStore {
    static let shared = SuiteStore()

    /// Embr's five products: Suite monthly and yearly, Ultimate monthly, yearly and lifetime.
    let plans = SuitePaywallModel(bundleID: SuiteMembership.bundleID, family: .utility)
    private(set) var standing: SuiteStanding = .free

    @ObservationIgnored private var updates: Task<Void, Never>?

    private init() {
        plans.onPurchased = { [weak self] in await self?.refreshStanding() }
    }

    var showsEntry: Bool { SuiteGate.showsEntry(planCount: plans.plans.count, standing: standing) }

    /// Called at launch: finishes purchases that arrive outside a tap (an
    /// offer code, an approval, a renewal) and keeps the shared record current.
    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update, SuiteProductID.parse(transaction.productID) != nil {
                    await transaction.finish()
                }
                await self?.refreshStanding()
            }
        }
        Task { await refreshStanding() }
    }

    func load() async {
        await refreshStanding()
        await plans.load()
    }

    func refreshStanding() async {
        standing = SuiteGate.standing(for: await SuiteMembership.access?.refresh())
    }
}
