# Changelog

All notable changes to Embr are documented here.

## [Unreleased]

### Internal
- **Integer build numbers**: `CURRENT_PROJECT_VERSION` migrated from dotted
  `1.2.0` to integer `3` across all shipping targets/configs (app, Widgets,
  Watch app, Watch widgets); `MARKETING_VERSION` stays `1.2.0`. First
  segment 3 > 1, so build 3 sorts above every prior dotted build on the
  App Store Connect train.

### Added
- **Code-coverage gate**: `scripts/coverage-check.sh` runs the hermetic
  EmbrTests suite with coverage and fails local CI (`PREBUILD_CMD` in
  `.local-ci.conf`) if app-logic line coverage drops below 75% (measured
  77.1%; ratchet — raise as coverage grows, never lower). View bodies,
  test bundles, demo-mode plumbing, and the declarative AppShortcuts list
  are explicitly excluded; everything else counts. Skips cleanly when no
  iOS simulator runtime is available.
- **EncryptionManager tests**: 7 hermetic tests covering AES-GCM
  encrypt/decrypt roundtrips (Data + Codable), tamper detection, the
  `isEncrypted` size heuristic + `tryDecrypt`, key existence/rotation
  windows, and forced key rotation incl. previous-key fallback decryption
  and rollback on re-encryption failure (file: 39.5% -> 80.2%).
- **Watch App Store screenshots**: the watch app gained a gated screenshot
  flow (`-EmbrScreenshotScene dashboard|payment`) that renders fictional,
  PII-free demo debts from an in-memory store — the user's iCloud data is
  never read or written. `scripts/capture_screenshots.sh` captures both scenes
  on an Apple Watch Series 11 46mm simulator (native 416x496, the ASC
  `APP_WATCH_SERIES_10` size) and `docs/appstore-screenshots/Embr-watch.monkr`
  (space-gray Series 11 frame on an Ember Glow gradient) frames them via the
  shared Monkr pipeline (`.local-screenshots.conf`).

### Fixed
- **Watch add-payment layout**: the debt name no longer collides with the
  "Amount" navigation title on the crown amount screen.

## [1.2.0] — 2026-06-11

### Added
- **App Intents / Shortcuts**: Log a payment, get a debt's balance or payoff
  date, get total debt, list debts, and read/update the extra-payment settings
  from Shortcuts and Siri. Debts are indexed with Spotlight so "car loan"
  finds the actual debt on the device.
- **Widgets**: Payoff Progress (home screen small/medium + lock screen
  circular/rectangular/inline) and Next Payment Due (small + lock screen
  families). Widgets deep link into the app (`embr://`) and carry Smart Stack
  relevance around payment due dates.
- **Apple Watch app**: payoff progress rings (total + per debt), a Smart
  Stack complication, and a Log Payment flow (pick debt, Digital Crown amount
  entry, confirm). Syncs through the same encrypted iCloud Key-Value Store +
  iCloud Keychain pipeline as the iPhone app — no phone required nearby.

### Changed
- Confetti celebration stops its animation timer once every piece has fallen
  off screen (battery + responsiveness win).
- Chart legend uses primary-colored labels for better contrast.
- Icon-only buttons now expose human-readable accessibility labels.

### Fixed
- Watch app icon: the watch asset catalog's 1024px slot was empty, which
  blocked App Store archives; it now carries artwork derived from the iOS
  icon (card stack centered for the circular watch mask).
- Fixed a 32-bit integer overflow in the "never pays off" payoff-date
  sentinel that broke release builds for watchOS (arm64_32).
- UI test infrastructure: removed a recursive `waitForExistence` helper that
  crashed the test runner; corrected debt-form field queries; tests now run
  with animations disabled and the full suite completes reliably.
- Unit test fixes: persistence test now checks the encrypted storage key;
  interest projection test is no longer day-of-month dependent.

## [1.1.4] — earlier

- Security hardening: privacy manifest, debug-only logging, input validation,
  encrypted-at-rest debt data with 90-day key rotation.
