//
//  AppShortcutsMetadataTests.swift
//  EmbrTests
//
//  Guards the Siri / App Shortcuts pipeline. These tests run against the
//  HOST APP BUNDLE (EmbrTests is hosted in Embr.app), so they verify the
//  artifacts the system actually consumes:
//
//  1. Metadata.appintents/extract.actionsdata must be present in Embr.app —
//     if the appintentsmetadataprocessor ever skips the app target
//     ("No AppIntents.framework dependency found"), Siri and the Shortcuts
//     app both lose every intent.
//  2. Every App Shortcut phrase must contain the ${applicationName} token —
//     phrases without it fail SSU training and never reach Siri.
//  3. INAlternativeAppNames must keep the "Ember" alias — Siri's speech
//     recognizer transcribes the spoken app name as "Ember", and without
//     the alias the trained phrase model only knows the literal spelling
//     "Embr", so voice invocation fails with "hasn't added support for
//     Siri" even though the Shortcuts app works.
//

import XCTest
@testable import Embr

final class AppShortcutsMetadataTests: XCTestCase {

    // MARK: - Helpers

    /// The host application bundle (Embr.app), not the test bundle.
    private var hostBundle: Bundle { Bundle(for: DebtTracker.self) }

    private func loadActionsData() throws -> [String: Any] {
        let metadataURL = hostBundle.bundleURL
            .appendingPathComponent("Metadata.appintents")
            .appendingPathComponent("extract.actionsdata")
        let data = try XCTUnwrap(
            try? Data(contentsOf: metadataURL),
            "Embr.app is missing Metadata.appintents/extract.actionsdata — App Intents metadata was not extracted into the app bundle"
        )
        let json = try JSONSerialization.jsonObject(with: data)
        return try XCTUnwrap(json as? [String: Any], "extract.actionsdata is not a JSON dictionary")
    }

    private func autoShortcuts() throws -> [[String: Any]] {
        let actionsData = try loadActionsData()
        return try XCTUnwrap(
            actionsData["autoShortcuts"] as? [[String: Any]],
            "extract.actionsdata has no autoShortcuts section — AppShortcutsProvider was not extracted"
        )
    }

    // MARK: - Bundle metadata

    func testAppBundleContainsAppIntentsMetadata() throws {
        let actionsData = try loadActionsData()
        let actions = try XCTUnwrap(actionsData["actions"] as? [String: Any])
        for intentName in ["AddPaymentIntent", "GetTotalDebtIntent", "ListDebtsIntent", "GetPayoffDateIntent"] {
            XCTAssertNotNil(actions[intentName], "\(intentName) missing from extracted App Intents actions")
        }
    }

    func testAppShortcutsProviderExtracted() throws {
        let actionsData = try loadActionsData()
        let mangledName = try XCTUnwrap(actionsData["autoShortcutProviderMangledName"] as? String)
        XCTAssertTrue(mangledName.contains("AppShortcuts"), "Unexpected AppShortcutsProvider mangled name: \(mangledName)")
    }

    func testAllAppShortcutsExtractedWithPhrases() throws {
        let shortcuts = try autoShortcuts()
        let identifiers = Set(shortcuts.compactMap { $0["actionIdentifier"] as? String })
        XCTAssertEqual(
            identifiers,
            ["AddPaymentIntent", "GetTotalDebtIntent", "ListDebtsIntent", "GetPayoffDateIntent"],
            "App Shortcuts in the bundle metadata don't match EmbrAppShortcuts"
        )
    }

    // MARK: - Phrase hygiene

    func testEveryPhraseContainsApplicationNameToken() throws {
        for shortcut in try autoShortcuts() {
            let identifier = shortcut["actionIdentifier"] as? String ?? "<unknown>"
            let templates = try XCTUnwrap(
                shortcut["phraseTemplates"] as? [[String: Any]],
                "\(identifier) has no phrase templates"
            )
            XCTAssertFalse(templates.isEmpty, "\(identifier) has no phrases")
            for template in templates {
                let phrase = try XCTUnwrap(template["key"] as? String)
                XCTAssertTrue(
                    phrase.contains("${applicationName}"),
                    "\(identifier) phrase \"\(phrase)\" is missing the applicationName token — Siri will never match it"
                )
            }
        }
    }

    // MARK: - Spoken-name alias

    func testAlternativeAppNamesIncludeEmberAlias() throws {
        let altNames = try XCTUnwrap(
            hostBundle.object(forInfoDictionaryKey: "INAlternativeAppNames") as? [[String: String]],
            "INAlternativeAppNames missing from Info.plist — Siri's transcription of the spoken name (\"Ember\") won't match \"Embr\""
        )
        XCTAssertTrue(
            altNames.contains { $0["INAlternativeAppName"] == "Ember" },
            "INAlternativeAppNames must include the \"Ember\" alias for Siri voice matching"
        )
    }
}
