//
//  KeyValueStoreProtocol.swift
//  Embr
//
//  Protocol abstraction for NSUbiquitousKeyValueStore to enable dependency injection and testing.
//

import Foundation

/// Protocol that abstracts key-value storage operations for testability
protocol KeyValueStoreProtocol {
    @discardableResult
    func synchronize() -> Bool

    func data(forKey key: String) -> Data?
    func set(_ data: Data?, forKey key: String)

    func double(forKey key: String) -> Double
    func set(_ value: Double, forKey key: String)

    func string(forKey key: String) -> String?
    func set(_ aString: String?, forKey key: String)

    func removeObject(forKey key: String)
}

// MARK: - NSUbiquitousKeyValueStore Conformance

extension NSUbiquitousKeyValueStore: KeyValueStoreProtocol {
    func set(_ data: Data?, forKey key: String) {
        self.set(data as Any?, forKey: key)
    }

    func set(_ aString: String?, forKey key: String) {
        self.set(aString as Any?, forKey: key)
    }
}
