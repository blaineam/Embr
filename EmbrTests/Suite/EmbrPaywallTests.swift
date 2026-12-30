//
//  EmbrPaywallTests.swift
//  EmbrTests
//
//  The plans screen's offers and pictures.
//

import XCTest
import MillerSuite
@testable import Embr

@MainActor
final class EmbrPaywallTests: XCTestCase {

    func testYearlyIsPreselectedAndLifetimeForYearlySubscribers() {
        let new = EmbrPaywall.content(.browse, source: nil, owned: [])
        XCTAssertEqual(new.featured, [EmbrPlus.monthlyID, EmbrPlus.yearlyID, EmbrPlus.lifetimeID])
        XCTAssertEqual(new.preselected, EmbrPlus.yearlyID)
        let yearly = EmbrPaywall.content(.browse, source: .subscription, owned: [EmbrPlus.yearlyID])
        XCTAssertEqual(yearly.featured, [EmbrPlus.lifetimeID])
        XCTAssertEqual(yearly.preselected, EmbrPlus.lifetimeID)
    }

    func testEveryScreenShowsAllThreeFeaturesAndBothBundles() {
        for moment in PlusMoment.allCases {
            let content = EmbrPaywall.content(moment, source: nil, owned: [])
            let titles = content.sections.flatMap { section -> [String] in
                switch section {
                case .card(let card): [card.title]
                case .pair(let left, let right): [left.title, right.title]
                case .shelf, .grid: []
                }
            }
            XCTAssertEqual(Set(titles).count, 3, "\(moment)")
            XCTAssertEqual(content.bundles.map(\.tier), [.suite, .ultimate])
            XCTAssertNotNil(content.freeNote)
        }
    }

    /// Every app a bundle covers has a picture, and none is drawn twice.
    func testBundleIcons() throws {
        let catalog = try XCTUnwrap(SuiteMembership.catalog())
        for tier in [SuiteTier.suite, .ultimate] {
            let ids = PaywallBundles.ids(tier)
            XCTAssertFalse(ids.isEmpty, "\(tier)")
            XCTAssertEqual(SuiteIconLayout.unique(ids).count, ids.count, "\(tier)")
            for id in ids { XCTAssertNotNil(UIImage(named: "SuiteIcon-\(id)"), id) }
        }
        for id in PaywallBundles.ids(.suite) { XCTAssertEqual(catalog.family(of: id), .utility, id) }
        XCTAssertTrue(PaywallBundles.ids(.suite).contains(SuiteMembership.bundleID))
    }

    func testSampleAmountsAreOrdinaryInEachCurrency() {
        XCTAssertEqual(SampleMoney.text(9_640, locale: Locale(identifier: "en_US")), "$9,640")
        XCTAssertEqual(SampleMoney.text(0, locale: Locale(identifier: "en_US")), "$0")
        XCTAssertTrue(SampleMoney.text(9_640, locale: Locale(identifier: "ja_JP")).contains("1,500,000"))
    }
}
