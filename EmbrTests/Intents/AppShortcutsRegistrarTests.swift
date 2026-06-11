//
//  AppShortcutsRegistrarTests.swift
//  EmbrTests
//
//  Guards the deferred / retried App Shortcuts registration that replaced
//  the single synchronous updateAppShortcutParameters() call in
//  EmbrApp.init(). That call raced linkd's first-install indexing and
//  failed with LNMetadataProviderErrorDomain 9004, leaving Siri's voice
//  phrase set unregistered ("Embr hasn't added support for Siri") while
//  the Shortcuts app kept working. These tests pin the retry contract.
//

import XCTest
@testable import Embr

@MainActor
final class AppShortcutsRegistrarTests: XCTestCase {

    override func tearDown() async throws {
        AppShortcutsRegistrar.cancel()
    }

    func testRefreshPerformsOneAttemptPerDelay() async {
        let attempts = expectation(description: "three attempts")
        attempts.expectedFulfillmentCount = 3
        AppShortcutsRegistrar.refresh(
            delays: [.zero, .milliseconds(1), .milliseconds(1)]
        ) {
            attempts.fulfill()
        }
        await fulfillment(of: [attempts], timeout: 5)
    }

    func testRefreshSupersedesInFlightBurst() async {
        let firstBurstStarted = expectation(description: "first burst started")
        var firstBurstAttempts = 0
        AppShortcutsRegistrar.refresh(
            delays: [.zero, .seconds(60)] // second attempt far in the future
        ) {
            firstBurstAttempts += 1
            firstBurstStarted.fulfill()
        }
        await fulfillment(of: [firstBurstStarted], timeout: 5)

        let secondBurst = expectation(description: "second burst ran")
        AppShortcutsRegistrar.refresh(delays: [.zero]) {
            secondBurst.fulfill()
        }
        await fulfillment(of: [secondBurst], timeout: 5)

        // The superseded burst must not fire its pending retry.
        XCTAssertEqual(firstBurstAttempts, 1, "cancelled burst kept running")
    }

    func testDefaultDelaysStraddleLinkdIndexingWindow() {
        // First attempt must be immediate; the burst must extend beyond the
        // ~1 s linkd indexing window observed after a fresh install.
        XCTAssertEqual(AppShortcutsRegistrar.defaultDelays.first, .zero)
        let total = AppShortcutsRegistrar.defaultDelays.reduce(Duration.zero, +)
        XCTAssertGreaterThanOrEqual(total, .seconds(5), "retry burst too short to outlast post-install indexing")
    }
}
