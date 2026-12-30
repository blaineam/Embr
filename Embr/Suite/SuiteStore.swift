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

/// Asks the App Store and the Miller Suite who has Embr Plus, and tells the
/// debt tracker, which holds the free plan's rules.
@MainActor
@Observable
final class SuiteStore {
    static let shared = SuiteStore()

    /// Why Plus is open, for the About screen; nil when it isn't, or not yet known.
    private(set) var source: PlusSource?
    /// The products bought in Embr that count right now.
    private(set) var owned: Set<String> = []

    @ObservationIgnored private weak var tracker: DebtTracker?
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var refreshing: Task<Void, Never>?

    private init() {}

    /// The unit tests' host app: it never asks the App Store.
    private static let isUnitTest = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    /// Called at launch: asks now, and again whenever a purchase changes
    /// outside a tap (an offer code, an approval, a renewal, another device).
    func start(for tracker: DebtTracker) {
        guard updates == nil, !Self.isUnitTest else { return }
        self.tracker = tracker
        updates = Task { [weak self] in
            for await update in StoreKit.Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refresh()
            }
        }
        Task { await refresh() }
    }

    /// Ask every source again. Calls at the same time share one pass.
    func refresh() async {
        guard let tracker else { return }
        if let refreshing { await refreshing.value; return }
        let pass = Task {
            let owned = await Self.currentPurchases()
            let standing = SuiteGate.best([SuiteGate.standing(for: await SuiteMembership.access?.refresh()),
                                           SuiteGate.standing(owned: owned)])
            let status = EmbrPlus.status(owned: owned, standing: standing,
                                         earlier: await SuiteGrandfather.answer(cutoff: EmbrPlus.earlierBuyers),
                                         lastKnown: tracker.access)
            source = status.source
            self.owned = owned
            tracker.apply(access: status.access)
        }
        refreshing = pass
        await pass.value
        refreshing = nil
    }

    /// Embr's own purchases that count right now. StoreKit lists a
    /// subscription here through Apple's billing grace too, so its end date
    /// isn't checked again.
    private static func currentPurchases() async -> Set<String> {
        var ids: Set<String> = []
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.revocationDate == nil { ids.insert(transaction.productID) }
        }
        return ids
    }

    /// The plans to list for this person: Embr Plus and the Miller Suite, or
    /// the Suite alone once Embr itself has nothing left to sell them.
    func makePlans() -> SuitePaywallModel {
        let own = EmbrPlus.offersOwnPlans(to: source)
        return SuitePaywallModel(bundleID: SuiteMembership.bundleID, family: .utility,
                                 lifetimeProductID: own ? EmbrPlus.lifetimeID : nil,
                                 ownSubscriptionIDs: own ? EmbrPlus.subscriptionIDs : [],
                                 ownName: EmbrPlus.name)
    }
}
