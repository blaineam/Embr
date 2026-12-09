# Security Audit

- **Last audit:** 2026-12-09 (AI-assisted, Claude, iterative loop)
- **Audited commit:** a0c882563cfffd81530a6ef36791bfae60955ac5
- **Result:** clean after 2 passes (owner action pending, QA build needed)
- **Method:** see AUDIT-PROMPT.md template (checklist + fix-until-clean loop)

Scope: private repo, fully offline app (no networking code, no ATS exceptions,
no WebViews, no third-party code dependencies). Data lives in iCloud KVS,
AES-256-GCM encrypted with a key in iCloud Keychain.

## Findings fixed
| # | Severity | Area | Summary | Fix commit |
|---|----------|------|---------|------------|
| 1 | High | Keychain/crypto | getData mapped every failure (locked, no entitlement) to nil and getOrCreateKey minted + stored a new key, deleting the synced one first: cross-device data loss. Added three-way read (found/absent/unavailable); encrypt/decrypt throw when unavailable. | see git log |
| 2 | Low | Keychain | setData deleted then added; a failed add lost the key. Now update-in-place first. | see git log |
| 4 | High | Data loss (DebtTracker) | Init fell back to an empty list when the stored payload could not be decrypted and the next save() overwrote the user's iCloud ciphertext (also the 90-day rotation re-encrypted the empty list). Now an unreadable-payload flag blocks all writes and rotation, retries on foreground/cloud notification and merges local-only debts once readable. (Rescan 2026-12-09; earlier audit left this as an XCTExpectFailure.) | see git log |
| 5 | High | Migration | Legacy plaintext migration deleted the plaintext copy even when the encrypted save failed (key unavailable). Now only removed after a successful save. | see git log |
| 6 | High | Key rotation | Rotation read the current key with the two-way getData (locked keychain = nil, no backup) then replaced the key; a failing backup/new-key write was ignored; reEncryptAllData swallowed save failures so the old key could be discarded while the payload still used it. Rotation now requires a positive key read + backup, aborts on write failure, rolls back from the captured key and reEncrypt throws. | see git log |
| 7 | Medium | Key lifecycle | A newly minted key whose keychain write failed was still used to encrypt (unrecoverable ciphertext). Now keyUnavailable. needsKeyRotation no longer rewrites the timestamp when the keychain is merely locked. | see git log |
| 8 | Low | Payments | Log-a-payment (intent/watch) reported success when the save could not be persisted. Now throws storageUnavailable (localized, 9 languages). | see git log |
| 3 | Info | Repo hygiene | .gitignore now covers .p8/.pem/.key/.env.*/AuthKey_*. | see git log |

## Verified clean
- gitleaks over full history (120 commits): no findings. No key/cert/provisioning files tracked.
- osv-scanner on Package.resolved: no issues.
- embr:// deep link: strict scheme/host match, UUID-validated, no side effects beyond navigation.
- Entitlements minimal (iCloud KVS, app group). No exported components, no cleartext.

## Accepted risks (do not re-raise)
- Widget snapshot (names, balances, due days) is stored unencrypted in the app-group UserDefaults so widgets render without keychain access. Sandboxed to the app group.
- Release builds print non-sensitive error descriptions (no financial values) to the console.

## Owner action required
- None blocking. Optional: key rotation cleanup of the previous key uses an in-process 7-day timer that is lost on app exit (previous key may linger); consider persisting a deadline.

## Needs QA build
- Run EmbrTests (EncryptionKeyLifecycleTests, EncryptionManagerTests, DebtTrackerPersistenceSafetyTests) and a device check of key persistence across launch (update-in-place path of SecItemUpdate with kSecAttrSynchronizableAny).

## History
| Date | Commit | Passes | Result |
|------|--------|--------|--------|
| 2026-12-09 | a0c882563cfffd81530a6ef36791bfae60955ac5 | 2 | fixes applied, QA pending |
| 2026-12-09 | independent rescan (see git log) | 2 | findings 4-8 fixed, QA pending |
