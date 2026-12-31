//
//  IntentAuthenticationTests.swift
//  EmbrTests
//
//  Siri runs App Intents on a locked device unless they say otherwise, and
//  every Embr intent reads or changes the person's debts or settings.
//

import AppIntents
import XCTest
@testable import Embr

final class IntentAuthenticationTests: XCTestCase {

    func testEveryIntentNeedsAnUnlockedDevice() {
        let intents: [any AppIntent.Type] = [
            AddPaymentIntent.self, GetBalanceIntent.self, GetPayoffDateIntent.self, GetTotalDebtIntent.self,
            ListDebtsIntent.self, GetSettingIntent.self, SetSettingIntent.self,
        ]
        for intent in intents {
            XCTAssertEqual(intent.authenticationPolicy, .requiresAuthentication, "\(intent)")
        }
    }

    /// A new intent has to be added to the list above, or it would go unchecked.
    func testNoIntentIsMissingFromTheList() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Embr")
        guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil),
              FileManager.default.fileExists(atPath: folder.path) else {
            throw XCTSkip("The sources aren't on this machine")
        }
        var found = 0
        for case let url as URL in walker where url.pathExtension == "swift" {
            found += try String(contentsOf: url, encoding: .utf8).components(separatedBy: ": AppIntent {").count - 1
        }
        XCTAssertEqual(found, 7)
    }
}
