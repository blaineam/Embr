//
//  DeepLinkTests.swift
//  EmbrTests
//
//  Hermetic tests for the embr:// deep-link vocabulary (URL construction as
//  used by every widget family, and parsing as used by the app's onOpenURL
//  handler) plus the pending-route queue that survives cold launches where
//  a widget tap beats the debt data load.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class DeepLinkTests: XCTestCase {

    private let id = UUID(uuidString: "DEADBEEF-0000-4000-8000-000000000001")!
    private let otherID = UUID(uuidString: "DEADBEEF-0000-4000-8000-000000000002")!

    // MARK: - URL construction (what the widgets emit)

    func testSummaryURL() {
        XCTAssertEqual(DeepLink.summary.url.absoluteString, "embr://summary")
    }

    func testDebtURL_EmbedsUUID() {
        XCTAssertEqual(
            DeepLink.debt(id).url.absoluteString,
            "embr://debt/DEADBEEF-0000-4000-8000-000000000001"
        )
    }

    func testDebtURL_MatchesRegisteredScheme() {
        XCTAssertEqual(DeepLink.debt(id).url.scheme, DeepLink.scheme)
        XCTAssertEqual(DeepLink.summary.url.scheme, DeepLink.scheme)
    }

    // MARK: - Parsing (what the app's onOpenURL receives)

    func testParse_Summary() {
        XCTAssertEqual(DeepLink(url: URL(string: "embr://summary")!), .summary)
    }

    func testParse_Debt_RoundTripsConstruction() {
        XCTAssertEqual(DeepLink(url: DeepLink.debt(id).url), .debt(id))
        XCTAssertEqual(DeepLink(url: DeepLink.summary.url), .summary)
    }

    func testParse_CaseInsensitiveSchemeAndHost() {
        let url = URL(string: "EMBR://DEBT/\(id.uuidString)")!
        XCTAssertEqual(DeepLink(url: url), .debt(id))
        XCTAssertEqual(DeepLink(url: URL(string: "Embr://Summary")!), .summary)
    }

    func testParse_LowercaseUUID() {
        let url = URL(string: "embr://debt/\(id.uuidString.lowercased())")!
        XCTAssertEqual(DeepLink(url: url), .debt(id))
    }

    func testParse_WrongScheme_IsNil() {
        XCTAssertNil(DeepLink(url: URL(string: "https://debt/\(id.uuidString)")!))
    }

    func testParse_UnknownHost_IsNil() {
        XCTAssertNil(DeepLink(url: URL(string: "embr://nope")!))
    }

    func testParse_DebtWithoutUUID_IsNil() {
        XCTAssertNil(DeepLink(url: URL(string: "embr://debt")!))
        XCTAssertNil(DeepLink(url: URL(string: "embr://debt/")!))
    }

    func testParse_MalformedUUID_IsNil() {
        XCTAssertNil(DeepLink(url: URL(string: "embr://debt/not-a-uuid")!))
    }

    // MARK: - Pending route queue (cold-launch race)

    func testHandleDebt_AlreadyLoaded_PresentsImmediately() {
        var queue = PendingDeepLinkQueue()
        let presented = queue.handle(.debt(id), isLoaded: { _ in true })
        XCTAssertEqual(presented, id)
        XCTAssertNil(queue.pendingDebtID)
    }

    func testHandleDebt_NotLoaded_Queues() {
        var queue = PendingDeepLinkQueue()
        let presented = queue.handle(.debt(id), isLoaded: { _ in false })
        XCTAssertNil(presented)
        XCTAssertEqual(queue.pendingDebtID, id)
    }

    func testDebtsDidChange_ResolvesPendingAndClears() {
        var queue = PendingDeepLinkQueue()
        _ = queue.handle(.debt(id), isLoaded: { _ in false })

        let resolved = queue.debtsDidChange(isLoaded: { $0 == id })
        XCTAssertEqual(resolved, id)
        XCTAssertNil(queue.pendingDebtID)

        // One-shot: a later change must not re-present.
        XCTAssertNil(queue.debtsDidChange(isLoaded: { _ in true }))
    }

    func testDebtsDidChange_StillMissing_StaysQueued() {
        var queue = PendingDeepLinkQueue()
        _ = queue.handle(.debt(id), isLoaded: { _ in false })

        XCTAssertNil(queue.debtsDidChange(isLoaded: { _ in false }))
        XCTAssertEqual(queue.pendingDebtID, id)
    }

    func testDebtsDidChange_NoPending_ReturnsNil() {
        var queue = PendingDeepLinkQueue()
        XCTAssertNil(queue.debtsDidChange(isLoaded: { _ in true }))
    }

    func testHandleSummary_ClearsPendingDebt() {
        var queue = PendingDeepLinkQueue()
        _ = queue.handle(.debt(id), isLoaded: { _ in false })

        XCTAssertNil(queue.handle(.summary, isLoaded: { _ in true }))
        XCTAssertNil(queue.pendingDebtID)
        XCTAssertNil(queue.debtsDidChange(isLoaded: { _ in true }))
    }

    func testHandleNewerDebtLink_ReplacesPending() {
        var queue = PendingDeepLinkQueue()
        _ = queue.handle(.debt(id), isLoaded: { _ in false })
        _ = queue.handle(.debt(otherID), isLoaded: { _ in false })

        XCTAssertEqual(queue.pendingDebtID, otherID)
        XCTAssertEqual(queue.debtsDidChange(isLoaded: { $0 == otherID }), otherID)
    }

    func testHandleDebt_LoadedLink_ClearsStalePending() {
        var queue = PendingDeepLinkQueue()
        _ = queue.handle(.debt(id), isLoaded: { _ in false })

        // A second tap on a debt that IS loaded presents it and drops the
        // stale queued route.
        XCTAssertEqual(queue.handle(.debt(otherID), isLoaded: { _ in true }), otherID)
        XCTAssertNil(queue.pendingDebtID)
    }
}
