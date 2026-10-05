//
//  LocalizedDisplayTests.swift
//  EmbrTests
//
//  Display text for persisted English identifiers, and the compiled
//  translations behind it. The enums keep English raw values on disk, so the
//  UI must show `localizedName` — these tests prove every case has a real
//  translation in every shipped language of the built app bundle, and that
//  currency text follows the locale's grouping and decimal separators.
//

import XCTest
@testable import Embr

final class LocalizedDisplayTests: XCTestCase {

    static let shippedLocales = ["en", "zh-Hans", "ja", "de", "fr", "es", "ko", "pt-BR", "it"]

    /// The compiled lproj for `locale` inside the host app (Embr.app).
    private func bundle(for locale: String) throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: locale, ofType: "lproj"),
                                 "Embr.app has no \(locale).lproj")
        return try XCTUnwrap(Bundle(path: path))
    }

    private func translation(_ key: String, _ locale: String) throws -> String {
        let missing = "\u{0}MISSING\u{0}"
        let value = try bundle(for: locale).localizedString(forKey: key, value: missing, table: "Localizable")
        XCTAssertNotEqual(value, missing, "\(locale) has no entry for \(key)")
        return value
    }

    // MARK: - Currency text

    func testCurrencyText_USEnglish() {
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(1840.0.embrCurrencyText(in: us), "$1,840.00")
        XCTAssertEqual(0.5.embrCurrencyText(in: us), "$0.50")
        XCTAssertEqual(21_089.6.embrWholeCurrencyText(in: us), "$21,090")
    }

    func testCurrencyText_German_UsesDotGroupingAndCommaDecimals() {
        let de = Locale(identifier: "de_DE")
        XCTAssertEqual(1840.0.embrCurrencyText(in: de), "€1.840,00")
        XCTAssertEqual(21_089.4.embrWholeCurrencyText(in: de), "€21.089")
    }

    func testCurrencyText_Japanese_HasYenSymbol() {
        let ja = Locale(identifier: "ja_JP")
        XCTAssertTrue(1234.0.embrWholeCurrencyText(in: ja).hasSuffix("1,234"))
        XCTAssertTrue(1234.0.embrWholeCurrencyText(in: ja).hasPrefix(ja.currencySymbol ?? "?"))
    }

    func testCurrencyText_CurrentLocaleProperty_MatchesExplicitCurrent() {
        XCTAssertEqual(1234.5.embrCurrencyText, 1234.5.embrCurrencyText(in: .current))
        XCTAssertEqual(1234.5.embrWholeCurrencyText, 1234.5.embrWholeCurrencyText(in: .current))
    }

    // MARK: - Enum display names

    func testLocalizedNames_AreNonEmptyForEveryCase() {
        for c in ChartCategory.allCases { XCTAssertFalse(c.localizedName.isEmpty, "\(c)") }
        for s in PaymentSchedule.allCases {
            XCTAssertFalse(s.localizedName.isEmpty, "\(s)")
            XCTAssertTrue(s.paymentHeader.hasSuffix(":") || s.paymentHeader.hasSuffix("："), "\(s.paymentHeader)")
        }
        for s in ExtraPaymentSchedule.allCases { XCTAssertFalse(s.localizedName.isEmpty, "\(s)") }
    }

    func testScheduleNames_AreTranslatedInEveryShippedLanguage() throws {
        let keys = ["Monthly", "Bi-weekly", "Quarterly", "Annually", "Paying Extra", "Paying Minimums",
                    "Monthly Payment:", "Bi-weekly Payment:", "Quarterly Payment:", "Annual Payment:"]
        for locale in Self.shippedLocales where locale != "en" {
            var differsFromEnglish = 0
            for key in keys {
                let value = try translation(key, locale)
                XCTAssertFalse(value.isEmpty, "\(locale) \(key)")
                if value != key { differsFromEnglish += 1 }
            }
            XCTAssertGreaterThan(differsFromEnglish, keys.count / 2, "\(locale) looks untranslated")
        }
    }

    func testGermanScheduleNames_AreGerman() throws {
        XCTAssertEqual(try translation("Monthly", "de"), "Monatlich")
        XCTAssertNotEqual(try translation("Paying Extra", "de"), "Paying Extra")
    }

    // MARK: - Improvement sentence

    func testImprovementSentence_InterpolatesBothValuesForEverySchedule() {
        var sentences = Set<String>()
        for schedule in ExtraPaymentSchedule.allCases {
            let sentence = schedule.improvementSentence(amount: "$123.00", improvement: "7 months")
            XCTAssertTrue(sentence.contains("$123.00"), sentence)
            XCTAssertTrue(sentence.contains("7 months"), sentence)
            sentences.insert(sentence)
        }
        XCTAssertEqual(sentences.count, ExtraPaymentSchedule.allCases.count, "each schedule has its own sentence")
    }

    func testImprovementSentence_TranslationsKeepBothPlaceholders() throws {
        let key = "Your extra monthly payment of %@ will allow you to pay off your debts at least %@ early."
        for locale in Self.shippedLocales where locale != "en" {
            let value = try translation(key, locale)
            let placeholders = value.components(separatedBy: "%").count - 1
            XCTAssertEqual(placeholders, 2, "\(locale): \(value)")
            XCTAssertNotEqual(value, key, "\(locale) is untranslated")
        }
    }

    func testPaymentErrors_AreTranslated() throws {
        for locale in ["de", "ja", "fr"] {
            XCTAssertNotEqual(try translation("That debt could not be found.", locale), "That debt could not be found.")
        }
    }
}
