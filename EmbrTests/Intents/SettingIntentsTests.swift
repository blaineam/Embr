//
//  SettingIntentsTests.swift
//  EmbrTests
//
//  Tests for Get/Set setting intents, including the secrets gate.
//

import XCTest
@testable import Embr

final class SettingIntentsTests: XCTestCase {

    var mockStore: MockKeyValueStore!
    var tracker: DebtTracker!

    override func setUp() {
        super.setUp()
        mockStore = MockKeyValueStore()
        tracker = DebtTracker([], store: mockStore)
        AppIntentsEnvironment.trackerProvider = { [tracker] in tracker! }
    }

    override func tearDown() {
        AppIntentsEnvironment.trackerProvider = { DebtTracker.shared }
        tracker = nil
        mockStore = nil
        super.tearDown()
    }

    private func entity(_ key: String) -> SettingEntity {
        SettingEntity(descriptor: SettingDescriptor.descriptor(for: key)!)
    }

    // MARK: - Get

    func testGetSetting_ExtraPaymentAmount() async throws {
        tracker.updateExtraPayment(125.5)

        let intent = GetSettingIntent()
        intent.setting = entity("extra-payment-amount")

        let result = try await intent.perform()
        XCTAssertEqual(result.value, "125.50")
    }

    func testGetSetting_ExtraPaymentSchedule() async throws {
        tracker.updateExtraPaymentSchedule(.biweekly)

        let intent = GetSettingIntent()
        intent.setting = entity("extra-payment-schedule")

        let result = try await intent.perform()
        XCTAssertEqual(result.value, "Bi-weekly")
    }

    func testGetSetting_SecretSetting_IsRefused() async {
        // No secret settings exist yet, so build one directly to prove the
        // gate holds for any future secret-flagged setting.
        let secret = SettingDescriptor(key: "future-secret", title: "Future Secret", isSecret: true, allowedValues: nil)

        let intent = GetSettingIntent()
        intent.setting = SettingEntity(descriptor: secret)

        do {
            _ = try await intent.perform()
            XCTFail("Secret settings must never be gettable")
        } catch {
            // expected: SettingIntentError.secretNotReadable
        }
    }

    // MARK: - Set

    func testSetSetting_ExtraPaymentAmount_Persists() async throws {
        let intent = SetSettingIntent()
        intent.setting = entity("extra-payment-amount")
        intent.value = "200"

        _ = try await intent.perform()

        XCTAssertEqual(tracker.getExtraPayment(), 200.0)
        XCTAssertEqual(mockStore.double(forKey: "EmbrMonthlyExtraPayment"), 200.0)
    }

    func testSetSetting_Schedule_Persists() async throws {
        let intent = SetSettingIntent()
        intent.setting = entity("extra-payment-schedule")
        intent.value = "quarterly"

        _ = try await intent.perform()

        let schedule = await MainActor.run { tracker.extraPaymentSchedule }
        XCTAssertEqual(schedule, .quarterly)
        XCTAssertEqual(mockStore.string(forKey: "EmbrExtraPaymentSchedule"), "Quarterly")
    }

    func testSetSetting_InvalidScheduleValue_Throws() async {
        let intent = SetSettingIntent()
        intent.setting = entity("extra-payment-schedule")
        intent.value = "fortnightly-ish"

        do {
            _ = try await intent.perform()
            XCTFail("Invalid schedule values must be rejected")
        } catch {
            // expected
        }
    }

    func testSetSetting_NegativeAmount_Throws() async {
        let intent = SetSettingIntent()
        intent.setting = entity("extra-payment-amount")
        intent.value = "not a number"

        do {
            _ = try await intent.perform()
            XCTFail("Non-numeric amounts must be rejected")
        } catch {
            // expected
        }
    }

    // MARK: - Catalog

    func testSettingQuery_ListsCatalog() async throws {
        let all = try await SettingEntityQuery().suggestedEntities()
        XCTAssertEqual(Set(all.map(\.id)), ["extra-payment-amount", "extra-payment-schedule"])
        XCTAssertTrue(all.allSatisfy { !$0.isSecret })
    }
}
