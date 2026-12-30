//
//  EmbrPlusTests.swift
//  EmbrTests
//
//  Who has Embr Plus: the three plans, a Miller Suite membership, and
//  everyone who bought Embr while it cost money.
//

import XCTest
import MillerSuite
@testable import Embr

final class EmbrPlusTests: XCTestCase {

    private func status(owned: Set<String> = [], standing: SuiteStanding = .free,
                        earlier: SuiteGrandfather.Answer = .no, lastKnown: PlusAccess = .free) -> PlusStatus {
        EmbrPlus.status(owned: owned, standing: standing, earlier: earlier, lastKnown: lastKnown)
    }

    func testNothingOwnedIsFree() {
        XCTAssertEqual(status(), PlusStatus(access: .free, source: nil))
        XCTAssertEqual(status(owned: ["com.blaineam.Embr.something.else"]).access, .free)
    }

    func testEveryPlanOpensPlus() {
        XCTAssertEqual(status(owned: [EmbrPlus.monthlyID]), PlusStatus(access: .plus, source: .subscription))
        XCTAssertEqual(status(owned: [EmbrPlus.yearlyID]), PlusStatus(access: .plus, source: .subscription))
        XCTAssertEqual(status(owned: [EmbrPlus.lifetimeID]), PlusStatus(access: .plus, source: .lifetime))
        for standing in [SuiteStanding.suite, .ultimate, .lifetime] {
            XCTAssertEqual(status(standing: standing), PlusStatus(access: .plus, source: .suite(standing)))
        }
    }

    func testWhatNeverEndsIsNamedFirst() {
        XCTAssertEqual(status(owned: [EmbrPlus.monthlyID], standing: .suite, earlier: .yes).source, .earlierBuyer)
        XCTAssertEqual(status(owned: [EmbrPlus.monthlyID, EmbrPlus.lifetimeID], standing: .suite).source, .lifetime)
    }

    func testAnUnreadablePurchaseRecordIsNotANo() {
        XCTAssertEqual(status(earlier: .unknown, lastKnown: .plus).access, .plus)
        XCTAssertEqual(status(earlier: .unknown, lastKnown: .unknown).access, .unknown)
        XCTAssertEqual(status(earlier: .unknown, lastKnown: .free).access, .free)
        XCTAssertEqual(status(owned: [EmbrPlus.monthlyID], earlier: .unknown).access, .plus)
    }

    // MARK: Earlier buyers

    private func boughtEarlier(_ version: String?, on date: Date? = nil,
                               _ environment: SuiteGrandfather.Environment = .production) -> Bool {
        SuiteGrandfather.isGrandfathered(originalAppVersion: version, originalPurchaseDate: date,
                                         environment: environment, cutoff: EmbrPlus.earlierBuyers)
    }

    func testEveryBuildSoldForMoneyKeepsEverything() {
        for build in 1...19 { XCTAssertTrue(boughtEarlier("\(build)"), "build \(build)") }
        for version in ["1.0", "1.4.4", "1.5.2", "1.5.4"] { XCTAssertTrue(boughtEarlier(version), version) }
    }

    func testTheFreeReleaseAndLaterStartOnTheFreePlan() {
        let release = EmbrPlus.earlierBuyers.freeSince!.addingTimeInterval(86_400 * 30)
        for version in ["20", "21", "120", "1.6.0", "1.10", "2.0"] { XCTAssertFalse(boughtEarlier(version, on: release), version) }
    }

    func testAnOldPurchaseDateIsEnough() {
        XCTAssertTrue(boughtEarlier(nil, on: EmbrPlus.earlierBuyers.freeSince!.addingTimeInterval(-1)))
        XCTAssertFalse(boughtEarlier("1.0", .sandbox), "TestFlight always says 1.0")
    }

    func testTheRunningBuildIsNotOneThatWasSold() throws {
        let build = try XCTUnwrap(Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""))
        XCTAssertGreaterThanOrEqual(build, EmbrPlus.earlierBuyers.firstFreeBuild!)
        let version = try XCTUnwrap(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
        XCTAssertNotEqual(version.compare(EmbrPlus.earlierBuyers.firstFreeMacVersion!, options: .numeric), .orderedAscending)
    }

    // MARK: What is offered

    func testOwnersAreNotSoldWhatTheyHave() {
        XCTAssertTrue(EmbrPlus.offersOwnPlans(to: nil))
        XCTAssertTrue(EmbrPlus.offersOwnPlans(to: .subscription))
        for source in [PlusSource.earlierBuyer, .lifetime, .suite(.suite), .suite(.ultimate), .suite(.lifetime)] {
            XCTAssertFalse(EmbrPlus.offersOwnPlans(to: source))
        }
        XCTAssertFalse(EmbrPlus.offersAnything(to: .suite(.lifetime)))
        XCTAssertTrue(EmbrPlus.offersAnything(to: .earlierBuyer))
    }

    func testNobodyIsOfferedTheSameThingTwice() {
        func id(_ tier: SuiteTier, _ period: SuitePeriod) -> String {
            SuiteProductID(bundleID: "com.blaineam.Embr", tier: tier, period: period).string
        }
        XCTAssertTrue(EmbrPlus.has(EmbrPlus.monthlyID, source: .subscription, owned: [EmbrPlus.monthlyID]))
        XCTAssertFalse(EmbrPlus.has(EmbrPlus.yearlyID, source: .subscription, owned: [EmbrPlus.monthlyID]))
        XCTAssertFalse(EmbrPlus.has(id(.suite, .yearly), source: .earlierBuyer, owned: []))
        // A Suite plan from another app: Ultimate is still something new.
        XCTAssertTrue(EmbrPlus.has(id(.suite, .monthly), source: .suite(.suite), owned: []))
        XCTAssertFalse(EmbrPlus.has(id(.ultimate, .yearly), source: .suite(.suite), owned: []))
        XCTAssertTrue(EmbrPlus.has(id(.suite, .yearly), source: .suite(.ultimate), owned: []))
        XCTAssertTrue(EmbrPlus.has(id(.ultimate, .monthly), source: .suite(.ultimate), owned: []))
        XCTAssertFalse(EmbrPlus.has(id(.ultimate, .lifetime), source: .suite(.ultimate), owned: []))
        XCTAssertTrue(EmbrPlus.has(id(.ultimate, .lifetime), source: .suite(.lifetime), owned: []))
        // Bought in Embr itself: monthly can become yearly.
        XCTAssertFalse(EmbrPlus.has(id(.suite, .yearly), source: .suite(.suite), owned: [id(.suite, .monthly)]))
    }

    func testLimitsOpenTheMatchingScreen() {
        XCTAssertEqual(PlusMoment(.debtCount), .debtCount)
        XCTAssertEqual(PlusMoment(.totalOwed), .totalOwed)
    }

    /// The plans screen speaks to people paying off debt.
    func testTheWordsNeverFrightenOrShame() {
        let banned = ["warning", "danger", "worry", "afraid", "fear", "shame", "guilt", "bad ", "drowning", "crisis",
                      "too late", "hurry", "last chance", "limited time", "locked", "must "]
        for moment in PlusMoment.allCases {
            for source in [nil, PlusSource.earlierBuyer, .lifetime, .subscription, .suite(.suite)] {
                let text = (EmbrPaywall.headline(moment) + " " + EmbrPaywall.covers(moment, source: source)).lowercased()
                XCTAssertFalse(text.isEmpty)
                for word in banned { XCTAssertFalse(text.contains(word), "\(moment): \(word)") }
            }
        }
    }

    func testThemeKeepsTheHouseColors() {
        XCTAssertTrue(EmbrPaywall.light.forbiddenColors.isEmpty)
        XCTAssertTrue(EmbrPaywall.dark.forbiddenColors.isEmpty)
    }
}
