//
//  PaymentScheduleTests.swift
//  EmbrTests
//
//  Unit tests for PaymentSchedule and ExtraPaymentSchedule enums.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class PaymentScheduleTests: XCTestCase {

    // MARK: - PaymentSchedule Monthly Multiplier Tests

    func testMonthlyMultiplier_Monthly() {
        XCTAssertEqual(PaymentSchedule.monthly.monthlyMultiplier, 1.0)
    }

    func testMonthlyMultiplier_Biweekly() {
        // 26 bi-weekly periods per year / 12 months = 2.166...
        let expected = 26.0 / 12.0
        XCTAssertEqual(PaymentSchedule.biweekly.monthlyMultiplier, expected, accuracy: 0.0001)
    }

    func testMonthlyMultiplier_Quarterly() {
        // 4 quarters per year / 12 months = 0.333...
        let expected = 1.0 / 3.0
        XCTAssertEqual(PaymentSchedule.quarterly.monthlyMultiplier, expected, accuracy: 0.0001)
    }

    func testMonthlyMultiplier_Annually() {
        // 1 payment per year / 12 months = 0.0833...
        let expected = 1.0 / 12.0
        XCTAssertEqual(PaymentSchedule.annually.monthlyMultiplier, expected, accuracy: 0.0001)
    }

    // MARK: - PaymentSchedule Raw Values Tests

    func testPaymentSchedule_RawValues() {
        XCTAssertEqual(PaymentSchedule.monthly.rawValue, "Monthly")
        XCTAssertEqual(PaymentSchedule.biweekly.rawValue, "Bi-weekly")
        XCTAssertEqual(PaymentSchedule.quarterly.rawValue, "Quarterly")
        XCTAssertEqual(PaymentSchedule.annually.rawValue, "Annually")
    }

    // MARK: - PaymentSchedule CaseIterable Tests

    func testPaymentSchedule_AllCases() {
        XCTAssertEqual(PaymentSchedule.allCases.count, 4)
        XCTAssertTrue(PaymentSchedule.allCases.contains(.monthly))
        XCTAssertTrue(PaymentSchedule.allCases.contains(.biweekly))
        XCTAssertTrue(PaymentSchedule.allCases.contains(.quarterly))
        XCTAssertTrue(PaymentSchedule.allCases.contains(.annually))
    }

    // MARK: - PaymentSchedule Codable Tests

    func testPaymentSchedule_Encoding() throws {
        let schedules: [PaymentSchedule] = [.monthly, .biweekly, .quarterly, .annually]

        for schedule in schedules {
            // Use JSONEncoder which handles single enum values better
            let encoded = try JSONEncoder().encode(schedule)
            let decoded = try JSONDecoder().decode(PaymentSchedule.self, from: encoded)
            XCTAssertEqual(decoded, schedule)
        }
    }

    // MARK: - ExtraPaymentSchedule Tests

    func testExtraPaymentSchedule_AllCases() {
        XCTAssertEqual(ExtraPaymentSchedule.allCases.count, 4)
        XCTAssertTrue(ExtraPaymentSchedule.allCases.contains(.monthly))
        XCTAssertTrue(ExtraPaymentSchedule.allCases.contains(.biweekly))
        XCTAssertTrue(ExtraPaymentSchedule.allCases.contains(.quarterly))
        XCTAssertTrue(ExtraPaymentSchedule.allCases.contains(.annually))
    }

    func testExtraPaymentSchedule_RawValues() {
        XCTAssertEqual(ExtraPaymentSchedule.monthly.rawValue, "Monthly")
        XCTAssertEqual(ExtraPaymentSchedule.biweekly.rawValue, "Bi-weekly")
        XCTAssertEqual(ExtraPaymentSchedule.quarterly.rawValue, "Quarterly")
        XCTAssertEqual(ExtraPaymentSchedule.annually.rawValue, "Annually")
    }

    func testExtraPaymentSchedule_MonthlyMultiplier_Monthly() {
        XCTAssertEqual(ExtraPaymentSchedule.monthly.monthlyMultiplier, 1.0)
    }

    func testExtraPaymentSchedule_MonthlyMultiplier_Biweekly() {
        let expected = 26.0 / 12.0
        XCTAssertEqual(ExtraPaymentSchedule.biweekly.monthlyMultiplier, expected, accuracy: 0.0001)
    }

    func testExtraPaymentSchedule_MonthlyMultiplier_Quarterly() {
        let expected = 1.0 / 3.0
        XCTAssertEqual(ExtraPaymentSchedule.quarterly.monthlyMultiplier, expected, accuracy: 0.0001)
    }

    func testExtraPaymentSchedule_MonthlyMultiplier_Annually() {
        let expected = 1.0 / 12.0
        XCTAssertEqual(ExtraPaymentSchedule.annually.monthlyMultiplier, expected, accuracy: 0.0001)
    }

    // MARK: - Multiplier Calculation Tests

    func testBiweeklyMultiplierCalculation() {
        // If someone pays $100 bi-weekly, they pay 26 times per year
        // Monthly equivalent = $100 * 26 / 12 = $216.67
        let biweeklyPayment = 100.0
        let monthlyEquivalent = biweeklyPayment * PaymentSchedule.biweekly.monthlyMultiplier

        XCTAssertEqual(monthlyEquivalent, 216.67, accuracy: 0.01)
    }

    func testQuarterlyMultiplierCalculation() {
        // If someone pays $300 quarterly, they pay 4 times per year
        // Monthly equivalent = $300 * 4 / 12 = $100
        let quarterlyPayment = 300.0
        let monthlyEquivalent = quarterlyPayment * PaymentSchedule.quarterly.monthlyMultiplier

        XCTAssertEqual(monthlyEquivalent, 100.0, accuracy: 0.01)
    }

    func testAnnualMultiplierCalculation() {
        // If someone pays $1200 annually, they pay 1 time per year
        // Monthly equivalent = $1200 * 1 / 12 = $100
        let annualPayment = 1200.0
        let monthlyEquivalent = annualPayment * PaymentSchedule.annually.monthlyMultiplier

        XCTAssertEqual(monthlyEquivalent, 100.0, accuracy: 0.01)
    }
}
