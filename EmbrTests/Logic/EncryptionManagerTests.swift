//
//  EncryptionManagerTests.swift
//  EmbrTests
//
//  Hermetic tests for EncryptionManager (AES-256-GCM + key rotation).
//  These run against the simulator test host's keychain, which is sandboxed
//  per simulator and reset-safe. Key rotation always preserves the previous
//  key for fallback decryption, so these tests never strand host-app data.
//

import XCTest
@testable import Embr

final class EncryptionManagerTests: XCTestCase {

    private let manager = EncryptionManager.shared

    // MARK: - Roundtrip

    func testEncryptDecryptDataRoundtrip() throws {
        let plaintext = Data("Embr financial payload \u{1F4B0} — 1234.56".utf8)

        let ciphertext = try manager.encrypt(plaintext)

        XCTAssertNotEqual(ciphertext, plaintext, "ciphertext must differ from plaintext")
        XCTAssertGreaterThanOrEqual(ciphertext.count, 28, "AES-GCM combined = 12B nonce + tag(16B) minimum")

        let decrypted = try manager.decrypt(ciphertext)
        XCTAssertEqual(decrypted, plaintext)
    }

    func testEncryptDecryptCodableRoundtrip() throws {
        struct Payload: Codable, Equatable {
            var name: String
            var balance: Double
            var dates: [Date]
        }
        let original = Payload(
            name: "Visa",
            balance: 1234.56,
            dates: [Date(timeIntervalSince1970: 0), Date(timeIntervalSince1970: 1_700_000_000)]
        )

        let ciphertext = try manager.encrypt(original)
        let decoded = try manager.decrypt(ciphertext, as: Payload.self)

        XCTAssertEqual(decoded, original)
    }

    // MARK: - Failure paths

    func testDecryptTamperedCiphertextThrows() throws {
        var ciphertext = try manager.encrypt(Data("tamper me".utf8))
        // Flip a bit in the GCM tag region (last 16 bytes) — must fail authentication.
        ciphertext[ciphertext.count - 1] ^= 0xFF

        XCTAssertThrowsError(try manager.decrypt(ciphertext))
    }

    // MARK: - isEncrypted heuristic / tryDecrypt

    func testIsEncryptedHeuristicAndTryDecrypt() throws {
        let plaintext = Data("just a plain old plist-ish string, definitely not sealed".utf8)
        let ciphertext = try manager.encrypt(plaintext)

        XCTAssertTrue(manager.isEncrypted(ciphertext))
        XCTAssertFalse(manager.isEncrypted(Data("short".utf8)), "below 28-byte AES-GCM minimum")
        // Note: isEncrypted is a SIZE heuristic — any >=28-byte blob parses as
        // a combined SealedBox, so large plaintext also reports true. Only the
        // authenticated tryDecrypt distinguishes real ciphertext.
        XCTAssertTrue(manager.isEncrypted(plaintext))

        XCTAssertEqual(manager.tryDecrypt(ciphertext), plaintext)
        XCTAssertNil(manager.tryDecrypt(plaintext), "unauthenticated blob must fail GCM open")
    }

    // MARK: - Key lifecycle

    func testKeyExistsAndFreshKeyNeedsNoRotation() {
        _ = manager.getOrCreateKey()
        XCTAssertTrue(manager.hasKey())
        // Key was just created (or timestamp back-filled) — 90-day window not elapsed.
        XCTAssertFalse(manager.needsKeyRotation())
    }

    func testForceKeyRotationKeepsOldCiphertextDecryptable() throws {
        let plaintext = Data("pre-rotation data".utf8)
        let oldCiphertext = try manager.encrypt(plaintext)

        var reEncryptCalled = false
        let rotated = manager.forceKeyRotation {
            reEncryptCalled = true
        }

        XCTAssertTrue(rotated)
        XCTAssertTrue(reEncryptCalled)
        // Old ciphertext must still decrypt via the previous-key fallback.
        XCTAssertEqual(try manager.decrypt(oldCiphertext), plaintext)
        // And new encryptions roundtrip under the rotated key.
        let newCiphertext = try manager.encrypt(plaintext)
        XCTAssertEqual(try manager.decrypt(newCiphertext), plaintext)
    }

    func testForceKeyRotationRollsBackWhenReEncryptionFails() throws {
        struct ReEncryptFailure: Error {}
        let plaintext = Data("rollback data".utf8)
        let oldCiphertext = try manager.encrypt(plaintext)

        let rotated = manager.forceKeyRotation {
            throw ReEncryptFailure()
        }

        XCTAssertFalse(rotated)
        // Rollback restored the original key — old ciphertext decrypts directly.
        XCTAssertEqual(try manager.decrypt(oldCiphertext), plaintext)
    }
}
