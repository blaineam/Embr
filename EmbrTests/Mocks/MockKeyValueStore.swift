//
//  MockKeyValueStore.swift
//  EmbrTests
//
//  Mock implementation of KeyValueStoreProtocol for testing without iCloud dependencies.
//

import Foundation
#if os(watchOS)
@testable import EmbrWatch   // also compiled into EmbrWatchTests
#else
@testable import Embr
#endif

/// Mock key-value store for testing that simulates NSUbiquitousKeyValueStore behavior
class MockKeyValueStore: KeyValueStoreProtocol {

    // MARK: - Properties

    private var storage: [String: Any] = [:]

    /// Tracks how many times synchronize was called
    var synchronizeCallCount = 0

    /// Whether synchronize was called at least once
    var synchronizeCalled: Bool { synchronizeCallCount > 0 }

    // MARK: - KeyValueStoreProtocol

    @discardableResult
    func synchronize() -> Bool {
        synchronizeCallCount += 1
        return true
    }

    func data(forKey key: String) -> Data? {
        return storage[key] as? Data
    }

    func set(_ data: Data?, forKey key: String) {
        if let data = data {
            storage[key] = data
        } else {
            storage.removeValue(forKey: key)
        }
    }

    func double(forKey key: String) -> Double {
        return storage[key] as? Double ?? 0.0
    }

    func set(_ value: Double, forKey key: String) {
        storage[key] = value
    }

    func string(forKey key: String) -> String? {
        return storage[key] as? String
    }

    func set(_ aString: String?, forKey key: String) {
        if let aString = aString {
            storage[key] = aString
        } else {
            storage.removeValue(forKey: key)
        }
    }

    func removeObject(forKey key: String) {
        storage.removeValue(forKey: key)
    }

    // MARK: - Test Helpers

    /// Resets the mock store to initial state
    func reset() {
        storage.removeAll()
        synchronizeCallCount = 0
    }

    /// Zeroes the synchronize counter without clearing stored values.
    func resetSynchronizeCount() {
        synchronizeCallCount = 0
    }

    /// Preloads debts into the store for testing
    func preloadDebts(_ debts: [Debt]) throws {
        let data = try PropertyListEncoder().encode(debts)
        storage["EmbrDebts"] = data
    }

    /// Preloads extra payment settings
    func preloadExtraPayment(_ amount: Double, schedule: ExtraPaymentSchedule = .monthly) {
        storage["EmbrMonthlyExtraPayment"] = amount
        storage["EmbrExtraPaymentSchedule"] = schedule.rawValue
    }

    /// Returns the current stored keys for debugging
    var storedKeys: [String] {
        Array(storage.keys)
    }
}
