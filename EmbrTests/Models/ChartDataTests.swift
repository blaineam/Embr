//
//  ChartDataTests.swift
//  EmbrTests
//
//  Unit tests for ChartData, ChartPoint, and ChartCategory.
//

import XCTest
@testable import Embr

final class ChartDataTests: XCTestCase {

    // MARK: - ChartCategory Tests

    func testChartCategory_RawValues() {
        XCTAssertEqual(ChartCategory.payingExtra.rawValue, "Paying Extra")
        XCTAssertEqual(ChartCategory.payingMinimums.rawValue, "Paying Minimums")
    }

    func testChartCategory_AllCases() {
        XCTAssertEqual(ChartCategory.allCases.count, 2)
        XCTAssertTrue(ChartCategory.allCases.contains(.payingExtra))
        XCTAssertTrue(ChartCategory.allCases.contains(.payingMinimums))
    }

    func testChartCategory_Codable() throws {
        let categories: [ChartCategory] = [.payingExtra, .payingMinimums]

        for category in categories {
            // Use JSONEncoder which handles single values better
            let encoded = try JSONEncoder().encode(category)
            let decoded = try JSONDecoder().decode(ChartCategory.self, from: encoded)
            XCTAssertEqual(decoded, category)
        }
    }

    // MARK: - ChartPoint Tests

    func testChartPoint_Initialization() {
        let date = Date()
        let point = ChartPoint(category: .payingExtra, month: date, amount: 1500.0)

        XCTAssertEqual(point.category, .payingExtra)
        XCTAssertEqual(point.month, date)
        XCTAssertEqual(point.amount, 1500.0)
    }

    func testChartPoint_IdIsComputed() {
        let point = ChartPoint(category: .payingExtra, month: Date(), amount: 100.0)

        // Each access to id generates a new UUID (computed property)
        // This is the current behavior - each call returns a different UUID
        let id1 = point.id
        let id2 = point.id

        // Note: This tests current behavior where id is computed, not stored
        XCTAssertNotEqual(id1, id2, "ChartPoint.id is a computed property that generates new UUIDs")
    }

    func testChartPoint_Codable() throws {
        let original = ChartPoint(category: .payingMinimums, month: Date(), amount: 2500.0)

        let encoded = try PropertyListEncoder().encode(original)
        let decoded = try PropertyListDecoder().decode(ChartPoint.self, from: encoded)

        XCTAssertEqual(decoded.category, original.category)
        XCTAssertEqual(decoded.amount, original.amount)
        // Month should be approximately equal (may have minor precision differences)
        XCTAssertEqual(decoded.month.timeIntervalSince1970, original.month.timeIntervalSince1970, accuracy: 1.0)
    }

    func testChartPoint_WithZeroAmount() {
        let point = ChartPoint(category: .payingExtra, month: Date(), amount: 0.0)

        XCTAssertEqual(point.amount, 0.0)
    }

    func testChartPoint_WithLargeAmount() {
        let point = ChartPoint(category: .payingMinimums, month: Date(), amount: 1_000_000.0)

        XCTAssertEqual(point.amount, 1_000_000.0)
    }

    // MARK: - ChartData Class Tests

    func testChartData_DefaultInitialization() {
        let chartData = ChartData()

        XCTAssertTrue(chartData.data.isEmpty)
    }

    func testChartData_InitializationWithData() {
        let points = ChartDataFixtures.sampleChartPoints
        let chartData = ChartData(points)

        XCTAssertEqual(chartData.data.count, points.count)
    }

    func testChartData_SampleData_NotEmpty() {
        XCTAssertFalse(ChartData.sampleData.isEmpty)
        XCTAssertGreaterThan(ChartData.sampleData.count, 0)
    }

    func testChartData_SampleData_ContainsBothCategories() {
        let hasPayingExtra = ChartData.sampleData.contains { $0.category == .payingExtra }
        let hasPayingMinimums = ChartData.sampleData.contains { $0.category == .payingMinimums }

        XCTAssertTrue(hasPayingExtra)
        XCTAssertTrue(hasPayingMinimums)
    }

    func testChartData_SampleData_EndsAtZero() {
        // Verify that the sample data shows debts being paid off
        let lastPayingExtra = ChartData.sampleData.filter { $0.category == .payingExtra }.last
        let lastPayingMinimums = ChartData.sampleData.filter { $0.category == .payingMinimums }.last

        XCTAssertEqual(lastPayingExtra?.amount, 0.0)
        XCTAssertEqual(lastPayingMinimums?.amount, 0.0)
    }

    func testChartData_DataProperty_IsMutable() {
        let chartData = ChartData()
        let newPoint = ChartPoint(category: .payingExtra, month: Date(), amount: 500.0)

        chartData.data.append(newPoint)

        XCTAssertEqual(chartData.data.count, 1)
        XCTAssertEqual(chartData.data.first?.amount, 500.0)
    }

    // MARK: - ChartDataFixtures Tests

    func testChartDataFixtures_SampleChartPoints() {
        let points = ChartDataFixtures.sampleChartPoints

        XCTAssertFalse(points.isEmpty)
        XCTAssertEqual(points.count, 6)
    }

    func testChartDataFixtures_EmptyChartData() {
        let empty = ChartDataFixtures.emptyChartData

        XCTAssertTrue(empty.isEmpty)
    }

    func testChartDataFixtures_PaidOffChartData() {
        let paidOff = ChartDataFixtures.paidOffChartData

        XCTAssertFalse(paidOff.isEmpty)

        // Should end with zero amounts
        let lastPayingExtra = paidOff.filter { $0.category == .payingExtra }.last
        let lastPayingMinimums = paidOff.filter { $0.category == .payingMinimums }.last

        XCTAssertEqual(lastPayingExtra?.amount, 0.0)
        XCTAssertEqual(lastPayingMinimums?.amount, 0.0)
    }
}
