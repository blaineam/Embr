//
//  DateExtensionTests.swift
//  EmbrTests
//
//  Unit tests for Date extensions.
//

import XCTest
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

final class DateExtensionTests: XCTestCase {

    // MARK: - getStartofMonthWithOffset Tests

    func testGetStartofMonthWithOffset_ZeroOffset_ReturnsStartOfCurrentMonth() {
        let now = Date()
        let result = now.getStartofMonthWithOffset(0)

        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: result)

        XCTAssertEqual(components.day, 1, "Day should be 1 (start of month)")
    }

    func testGetStartofMonthWithOffset_ZeroOffset_SameMonthAndYear() {
        let now = Date()
        let result = now.getStartofMonthWithOffset(0)

        let calendar = Calendar.current
        let nowComponents = calendar.dateComponents([.year, .month], from: now)
        let resultComponents = calendar.dateComponents([.year, .month], from: result)

        XCTAssertEqual(resultComponents.year, nowComponents.year)
        XCTAssertEqual(resultComponents.month, nowComponents.month)
    }

    func testGetStartofMonthWithOffset_PositiveOffset_ReturnsFutureMonth() {
        let now = Date()
        let result = now.getStartofMonthWithOffset(3)

        let calendar = Calendar.current
        let nowComponents = calendar.dateComponents([.year, .month], from: now)
        let resultComponents = calendar.dateComponents([.year, .month], from: result)

        // Calculate expected month (handling year rollover)
        var expectedMonth = (nowComponents.month ?? 1) + 3
        var expectedYear = nowComponents.year ?? 2025

        while expectedMonth > 12 {
            expectedMonth -= 12
            expectedYear += 1
        }

        XCTAssertEqual(resultComponents.month, expectedMonth)
        XCTAssertEqual(resultComponents.year, expectedYear)
        XCTAssertEqual(calendar.component(.day, from: result), 1)
    }

    func testGetStartofMonthWithOffset_NegativeOffset_ReturnsPastMonth() {
        let now = Date()
        let result = now.getStartofMonthWithOffset(-1)

        XCTAssertLessThan(result, now, "Result should be in the past")

        let calendar = Calendar.current
        XCTAssertEqual(calendar.component(.day, from: result), 1)
    }

    func testGetStartofMonthWithOffset_LargePositiveOffset() {
        let now = Date()
        let result = now.getStartofMonthWithOffset(24) // 2 years

        let calendar = Calendar.current
        let nowComponents = calendar.dateComponents([.year], from: now)
        let resultComponents = calendar.dateComponents([.year], from: result)

        // Should be approximately 2 years in the future
        XCTAssertEqual(resultComponents.year ?? 0, (nowComponents.year ?? 0) + 2, accuracy: 1)
        XCTAssertEqual(calendar.component(.day, from: result), 1)
    }

    func testGetStartofMonthWithOffset_LargeNegativeOffset() {
        let now = Date()
        let result = now.getStartofMonthWithOffset(-12) // 1 year ago

        let calendar = Calendar.current
        let nowComponents = calendar.dateComponents([.year], from: now)
        let resultComponents = calendar.dateComponents([.year], from: result)

        // Should be approximately 1 year in the past
        XCTAssertEqual(resultComponents.year ?? 0, (nowComponents.year ?? 0) - 1, accuracy: 1)
        XCTAssertEqual(calendar.component(.day, from: result), 1)
    }

    func testGetStartofMonthWithOffset_ConsecutiveMonths() {
        let now = Date()

        let month0 = now.getStartofMonthWithOffset(0)
        let month1 = now.getStartofMonthWithOffset(1)
        let month2 = now.getStartofMonthWithOffset(2)

        // Each successive month should be greater than the previous
        XCTAssertLessThan(month0, month1)
        XCTAssertLessThan(month1, month2)
    }

    func testGetStartofMonthWithOffset_YearBoundary() {
        // Test December to January transition
        let calendar = Calendar.current
        var components = DateComponents()
        components.year = 2024
        components.month = 12
        components.day = 15

        guard let decemberDate = calendar.date(from: components) else {
            XCTFail("Could not create December date")
            return
        }

        let januaryNext = decemberDate.getStartofMonthWithOffset(1)
        let januaryComponents = calendar.dateComponents([.year, .month, .day], from: januaryNext)

        XCTAssertEqual(januaryComponents.year, 2025)
        XCTAssertEqual(januaryComponents.month, 1)
        XCTAssertEqual(januaryComponents.day, 1)
    }

    func testGetStartofMonthWithOffset_AllMonthsHaveDay1() {
        let now = Date()

        for offset in -12...12 {
            let result = now.getStartofMonthWithOffset(offset)
            let day = Calendar.current.component(.day, from: result)
            XCTAssertEqual(day, 1, "Month at offset \(offset) should have day 1")
        }
    }

    // MARK: - Practical Usage Tests

    func testGetStartofMonthWithOffset_UsedForChartDataGeneration() {
        // This mimics how the app uses this function for chart data
        let now = Date()
        var chartPoints: [Date] = []

        for month in 0..<12 {
            chartPoints.append(now.getStartofMonthWithOffset(month))
        }

        XCTAssertEqual(chartPoints.count, 12)

        // Verify each point is the 1st of its month
        for point in chartPoints {
            let day = Calendar.current.component(.day, from: point)
            XCTAssertEqual(day, 1)
        }

        // Verify points are in chronological order
        for i in 0..<(chartPoints.count - 1) {
            XCTAssertLessThan(chartPoints[i], chartPoints[i + 1])
        }
    }

    // MARK: - Edge Case Tests

    func testGetStartofMonthWithOffset_LeapYear() {
        let calendar = Calendar.current
        var components = DateComponents()
        components.year = 2024 // Leap year
        components.month = 2
        components.day = 29

        guard let leapDay = calendar.date(from: components) else {
            XCTFail("Could not create leap day date")
            return
        }

        let marchStart = leapDay.getStartofMonthWithOffset(1)
        let marchComponents = calendar.dateComponents([.year, .month, .day], from: marchStart)

        XCTAssertEqual(marchComponents.year, 2024)
        XCTAssertEqual(marchComponents.month, 3)
        XCTAssertEqual(marchComponents.day, 1)
    }

    func testGetStartofMonthWithOffset_LastDayOfMonth() {
        let calendar = Calendar.current
        var components = DateComponents()
        components.year = 2024
        components.month = 1
        components.day = 31

        guard let jan31 = calendar.date(from: components) else {
            XCTFail("Could not create Jan 31 date")
            return
        }

        // Should still return Feb 1 for offset 1
        let febStart = jan31.getStartofMonthWithOffset(1)
        let febComponents = calendar.dateComponents([.year, .month, .day], from: febStart)

        XCTAssertEqual(febComponents.month, 2)
        XCTAssertEqual(febComponents.day, 1)
    }
}
