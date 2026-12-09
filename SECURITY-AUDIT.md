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
