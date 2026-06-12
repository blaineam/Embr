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
//  4. Embedded extension bundles (PlugIns/*.appex, Watch/*.app and its
//     PlugIns) must NOT declare App Shortcuts. Extensions that extract an
//     AppShortcutsProvider produce duplicate registrations that can break
//     Siri resolution for the whole app. Embr's widgets use static
//     WidgetKit configurations and need no App Intents metadata at all.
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

    private func phrases(for actionIdentifier: String) throws -> [String] {
        let shortcut = try XCTUnwrap(
            try autoShortcuts().first { ($0["actionIdentifier"] as? String) == actionIdentifier },
            "\(actionIdentifier) has no extracted App Shortcut"
        )
        let templates = try XCTUnwrap(shortcut["phraseTemplates"] as? [[String: Any]])
        return templates.compactMap { $0["key"] as? String }
    }

    /// The parameterized phrases must survive extraction: ${amount} and
    /// ${debt} tokens are what let "Log a fifty dollar payment in Embr"
    /// resolve in one utterance (App Intents allows one parameter per
    /// phrase, so amount and debt live in separate variants) — and the
    /// parameterless variants must stay so the default/minimum-payment
    /// path keeps working.
    func testAddPaymentPhrasesCarryAmountAndDebtTokens() throws {
        let phrases = try phrases(for: "AddPaymentIntent")
        XCTAssertTrue(
            phrases.contains { $0.contains("${amount}") },
            "No AddPaymentIntent phrase carries the ${amount} token — custom spoken amounts won't work"
        )
        XCTAssertTrue(
            phrases.contains { $0.contains("${debt}") },
            "No AddPaymentIntent phrase carries the ${debt} token"
        )
        XCTAssertTrue(
            phrases.contains { !$0.contains("${amount}") && !$0.contains("${debt}") },
            "The parameterless phrase variants must remain for the default-payment path"
        )
    }

    func testPayoffDatePhrasesCarryDebtToken() throws {
        let phrases = try phrases(for: "GetPayoffDateIntent")
        XCTAssertTrue(
            phrases.contains { $0.contains("${debt}") },
            "No GetPayoffDateIntent phrase carries the ${debt} token"
        )
        XCTAssertTrue(
            phrases.contains { !$0.contains("${debt}") },
            "The parameterless payoff-date phrases must remain"
        )
    }

    // MARK: - Extension bundles must not declare App Shortcuts

    /// Every bundle embedded in Embr.app (widget appexes, the watch app and
    /// its appexes). Bundles that aren't part of this build (e.g. the watch
    /// app in a simulator test host) are simply absent from the list.
    private func embeddedBundleURLs() -> [URL] {
        let fm = FileManager.default
        let root = hostBundle.bundleURL
        var candidates: [URL] = []

        func appendContents(of dir: URL, withExtension ext: String) {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
            candidates += items.filter { $0.pathExtension == ext }
        }

        appendContents(of: root.appendingPathComponent("PlugIns"), withExtension: "appex")
        let watchDir = root.appendingPathComponent("Watch")
        if let watchApps = try? fm.contentsOfDirectory(at: watchDir, includingPropertiesForKeys: nil) {
            for watchApp in watchApps where watchApp.pathExtension == "app" {
                candidates.append(watchApp)
                appendContents(of: watchApp.appendingPathComponent("PlugIns"), withExtension: "appex")
            }
        }
        return candidates
    }

    func testEmbeddedBundlesDeclareNoAppShortcuts() throws {
        for bundleURL in embeddedBundleURLs() {
            let actionsDataURL = bundleURL
                .appendingPathComponent("Metadata.appintents")
                .appendingPathComponent("extract.actionsdata")
            guard let data = try? Data(contentsOf: actionsDataURL) else {
                // No App Intents metadata in this bundle at all — ideal.
                continue
            }
            let json = try XCTUnwrap(
                try JSONSerialization.jsonObject(with: data) as? [String: Any],
                "\(bundleURL.lastPathComponent): extract.actionsdata is not a JSON dictionary"
            )
            let shortcuts = json["autoShortcuts"] as? [[String: Any]] ?? []
            XCTAssertTrue(
                shortcuts.isEmpty,
                "\(bundleURL.lastPathComponent) declares \(shortcuts.count) App Shortcuts — only the app target may host the AppShortcutsProvider"
            )
            let provider = json["autoShortcutProviderMangledName"] as? String ?? ""
            XCTAssertTrue(
                provider.isEmpty,
                "\(bundleURL.lastPathComponent) extracted AppShortcutsProvider \(provider) — provider must be app-target-only"
            )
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
