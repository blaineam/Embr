//
//  AppStoreRatingManagerTests.swift
//  EmbrTests
//
//  Unit tests for AppStoreRatingManager.
//

import XCTest
@testable import Embr

final class AppStoreRatingManagerTests: XCTestCase {

    var sut: AppStoreRatingManager!

    override func setUp() {
        super.setUp()
        sut = AppStoreRatingManager.shared
        sut.resetForTesting()
    }

    override func tearDown() {
        sut.resetForTesting()
        sut = nil
        super.tearDown()
    }

    // MARK: - incrementLaunchCount Tests

    func testIncrementLaunchCount_IncreasesCount() {
        let initialCount = UserDefaults.standard.integer(forKey: "AppStoreRating_LaunchCount")

        sut.incrementLaunchCount()

        let newCount = UserDefaults.standard.integer(forKey: "AppStoreRating_LaunchCount")
        XCTAssertEqual(newCount, initialCount + 1)
    }

    func testIncrementLaunchCount_MultipleIncrements() {
        sut.incrementLaunchCount()
        sut.incrementLaunchCount()
        sut.incrementLaunchCount()

        let count = UserDefaults.standard.integer(forKey: "AppStoreRating_LaunchCount")
        XCTAssertEqual(count, 3)
    }

    // MARK: - incrementSignificantActionCount Tests

    func testIncrementSignificantActionCount_IncreasesCount() {
        let initialCount = UserDefaults.standard.integer(forKey: "AppStoreRating_SignificantActionCount")

        sut.incrementSignificantActionCount()

        let newCount = UserDefaults.standard.integer(forKey: "AppStoreRating_SignificantActionCount")
        XCTAssertEqual(newCount, initialCount + 1)
    }

    func testIncrementSignificantActionCount_MultipleIncrements() {
        sut.incrementSignificantActionCount()
        sut.incrementSignificantActionCount()
        sut.incrementSignificantActionCount()
        sut.incrementSignificantActionCount()
        sut.incrementSignificantActionCount()

        let count = UserDefaults.standard.integer(forKey: "AppStoreRating_SignificantActionCount")
        XCTAssertEqual(count, 5)
    }

    // MARK: - resetForTesting Tests

    func testResetForTesting_ClearsLaunchCount() {
        for _ in 0..<5 {
            sut.incrementLaunchCount()
        }

        sut.resetForTesting()

        XCTAssertEqual(UserDefaults.standard.integer(forKey: "AppStoreRating_LaunchCount"), 0)
    }

    func testResetForTesting_ClearsSignificantActionCount() {
        for _ in 0..<5 {
            sut.incrementSignificantActionCount()
        }

        sut.resetForTesting()

        XCTAssertEqual(UserDefaults.standard.integer(forKey: "AppStoreRating_SignificantActionCount"), 0)
    }

    func testResetForTesting_ClearsHasRequestedReview() {
        UserDefaults.standard.set(true, forKey: "AppStoreRating_HasRequestedReview")

        sut.resetForTesting()

        XCTAssertFalse(UserDefaults.standard.bool(forKey: "AppStoreRating_HasRequestedReview"))
    }

    func testResetForTesting_SetsNewFirstLaunchDate() {
        let oldDate = UserDefaults.standard.object(forKey: "AppStoreRating_FirstLaunchDate") as? Date

        // Wait a tiny bit to ensure dates are different
        Thread.sleep(forTimeInterval: 0.01)

        sut.resetForTesting()

        let newDate = UserDefaults.standard.object(forKey: "AppStoreRating_FirstLaunchDate") as? Date
        XCTAssertNotNil(newDate)

        if let old = oldDate, let new = newDate {
            XCTAssertGreaterThanOrEqual(new, old)
        }
    }

    // MARK: - requestReviewIfAppropriate Tests

    func testRequestReviewIfAppropriate_NotEnoughLaunches_DoesNotSetFlag() {
        // Only 5 launches, need 10
        for _ in 0..<5 {
            sut.incrementLaunchCount()
        }

        sut.requestReviewIfAppropriate()

        XCTAssertFalse(UserDefaults.standard.bool(forKey: "AppStoreRating_HasRequestedReview"))
    }

    func testRequestReviewIfAppropriate_AlreadyRequested_StaysTrue() {
        UserDefaults.standard.set(true, forKey: "AppStoreRating_HasRequestedReview")

        sut.requestReviewIfAppropriate()

        XCTAssertTrue(UserDefaults.standard.bool(forKey: "AppStoreRating_HasRequestedReview"))
    }

    func testRequestReviewIfAppropriate_NotEnoughSignificantActions_DoesNotSetFlag() {
        // Enough launches
        for _ in 0..<15 {
            sut.incrementLaunchCount()
        }
        // But only 1 significant action (need 3)
        sut.incrementSignificantActionCount()

        sut.requestReviewIfAppropriate()

        // Should not request because not enough significant actions
        // Note: Also needs 7 days since first launch
        XCTAssertFalse(UserDefaults.standard.bool(forKey: "AppStoreRating_HasRequestedReview"))
    }

    func testRequestReviewIfAppropriate_NewUser_NotEnoughDays_DoesNotSetFlag() {
        // Enough launches
        for _ in 0..<15 {
            sut.incrementLaunchCount()
        }
        // Enough significant actions
        for _ in 0..<5 {
            sut.incrementSignificantActionCount()
        }

        // First launch date is now (set by resetForTesting), so not 7 days yet
        sut.requestReviewIfAppropriate()

        XCTAssertFalse(UserDefaults.standard.bool(forKey: "AppStoreRating_HasRequestedReview"))
    }

    // MARK: - Singleton Tests

    func testShared_ReturnsSameInstance() {
        let instance1 = AppStoreRatingManager.shared
        let instance2 = AppStoreRatingManager.shared

        XCTAssertTrue(instance1 === instance2)
    }

    // MARK: - First Launch Date Tests

    func testFirstLaunchDate_SetOnInit() {
        // resetForTesting sets a new first launch date
        sut.resetForTesting()

        let firstLaunchDate = UserDefaults.standard.object(forKey: "AppStoreRating_FirstLaunchDate")

        XCTAssertNotNil(firstLaunchDate)
        XCTAssertTrue(firstLaunchDate is Date)
    }

    // MARK: - Integration-like Tests

    func testTypicalUserJourney_NotEligibleOnFirstDay() {
        sut.resetForTesting()

        // User launches app 15 times on first day
        for _ in 0..<15 {
            sut.incrementLaunchCount()
        }

        // User pays off 5 debts
        for _ in 0..<5 {
            sut.incrementSignificantActionCount()
        }

        // Try to request review
        sut.requestReviewIfAppropriate()

        // Should not show - not enough days since first launch
        XCTAssertFalse(UserDefaults.standard.bool(forKey: "AppStoreRating_HasRequestedReview"))
    }
}
