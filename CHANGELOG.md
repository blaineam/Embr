# Changelog

All notable changes to Embr are documented here.

## [1.6.0] - not released yet

Embr goes free, with Embr Plus. Rules, products and release order: docs/PLANS.md.

### Added
- **Free plan**: two unpaid debts at a time, adding up to less than $30,000 (or a
  round amount near it in the device's currency). Everything else is included.
- **Embr Plus**, monthly, yearly or lifetime, and part of Miller Suite and
  Ultimate: any number of debts and any total, scheduled payments, and the payoff
  celebration. Everyone who bought Embr before keeps all of it.
- A plans screen with artwork drawn from the cards in Embr's icon, reached from
  About & Support and from the places where a paid feature is used.
- Debts already in Embr stay visible and editable whatever happens to a plan;
  scheduled payments pause and catch up when Plus returns.

### Changed
- A button on the main screen opens the plans.
- Sturdier handling of the encryption key.

(1.5.4, a Miller Suite screen for an app that locked nothing, never shipped and
is part of this release.)

### Fixed
- Purchases shared between the developer's apps are checked more strictly, and a refunded subscription stops unlocking in the other apps too.
- After Embr changes its encryption key, the old key is removed on schedule.
- The privacy manifest now lists every system API the app and its extensions use.

## [1.5.1] — 2026-12-09

### Security
- A locked or not-yet-available keychain can no longer cause Embr to replace
  your encryption key (which would have made data on your other devices
  unreadable). Embr now distinguishes "no key yet" from "keychain can't answer
  right now" and refuses to read or write the encrypted data until it can.
- Embr no longer overwrites your saved debts when this device cannot read them
  yet (new device before iCloud Keychain delivers the key, locked keychain):
  edits stay in memory, nothing is written over the real data, and the debts
  load as soon as the key arrives.
- Logging a payment (Siri, Shortcuts, Apple Watch) now says so when the debt
  can't be saved securely instead of reporting success.
- Migrating old unencrypted data keeps the original until the encrypted copy is
  safely written; key rotation refuses to start when the old key can't be read
  or backed up, and rolls back if re-encryption fails to save; an encryption key
  that could not be stored is never used.
- Keychain writes update the key in place instead of delete-then-add, so a
  failed write can't lose the key.

## [1.5.0] — 2026-10-21

Auto-apply payments.

### Added
- **Auto-apply payments (per debt, off by default).** Turn it on in a debt's
  form and Embr applies each lapsed due date's interest and payment to the
  balance for you, catching up several months if the app wasn't opened. Update
  the balance any time: it re-anchors, so nothing is applied twice. When the
  balance goes *up* on an auto-apply debt, Embr asks whether it's new spending
  (total paid off stays) or a correction of auto-applied payments (progress is
  taken back).

## [1.4.4] — 2026-10-14

Optimized for iPhone Duo.

### Added
- **Optimized for iPhone Duo.** iPhone Duo App Store screenshots (opened and
  folded) in all nine listing languages.

### Fixed
- **The extra-payment sheet could open on the wrong amount.** It read its
  starting amount and schedule straight from iCloud KVS instead of from the
  app's tracker, so the screenshot demo (and the UI tests) showed the device's
  real iCloud values. It now fills from the tracker each time it opens.
- **The debt detail header went stale.** After Update Balance or Edit from the
  detail sheet, Remaining Balance / Monthly Payment / Payoff Date (and the name
  in the delete prompt) kept showing the values the sheet opened with.
- **The "Paid Off (N)" header only toggled when its text was tapped.** Taps
  across the middle of the row landed on a non-hit-testable spacer; the whole
  row now toggles.

### Testing
- Hermetic UI-test mode (DEBUG only): `--uitesting -UITestFixture <name>` runs
  the app on an in-memory store and keychain with fixed fixtures, instead of
  clearing and seeding the developer's real iCloud data.
- UI tests: the Update Balance alert no longer flakes on iPad. The tests now
  press its buttons through one helper that submits Save with Return while the
  iPad keyboard is up, and taps other buttons only once the alert has stopped
  moving.

## [1.4.3] — 2026-09-23

Localization release: the parts of Embr that still spoke English in the other
eight languages now speak the user's language, and the App Store screenshots are
localized for every device the app ships on.

### Fixed
- **English left inside translated screens.** Several strings never reached the
  String Catalog, so they stayed English in every language:
  - Sentences built around an amount (`Text("Next Payment: \(x, specifier:
    currency + "%.2f")")`, "… Paid so far!", the extra-payment summary) got a
    runtime catalog key like `Next Payment: €%.2f` that matched nothing. Amounts
    are now formatted first (`Double.embrCurrencyText`, locale-grouped), which
    gives each sentence a stable `%@` key.
  - The chart legend and tooltip ("Paying Extra" / "Paying Minimums"), the
    payment-schedule picker (Monthly / Bi-weekly / Quarterly / Annually) and the
    debt editor's "<schedule> Payment:" header displayed enum raw values. They now
    use `localizedName` / `paymentHeader` (`Shared/LocalizedDisplay.swift`); the
    raw values are unchanged because they are persisted and key the chart series.
  - The extra-payment summary spliced a lowercased schedule word into an English
    sentence; each schedule now has its own full sentence, and the "how much
    earlier" span is a localized duration instead of an English relative-date
    phrase with " ago"/"in " cut off (which left "vor"/"dans"/"後" in place).
- **The Apple Watch app, iPhone widgets and watch complications were English in
  every language.** The String Catalog was a member of the iOS app target only, so
  those bundles shipped without any `.lproj`. It is now in all four targets, and
  the watch/complication strings ("to go", "paid", "Due tomorrow", "Next: …") are
  translated. The watch also formats amounts in the locale ("1.840,00 €" grouping).
- Apple's **Files** and **Shortcuts** apps are now called by their local names in
  every translation (文件 / Dateien / Fichiers…, 快捷指令 / Kurzbefehle /
  Raccourcis…). The translation tool had treated both as untranslatable brand
  names, but Apple ships them translated, so strings like "从 Files 打开" didn't
  match what people see on their home screen.

### Changed
- App Store screenshots for iPhone, iPad and Apple Watch are captured in all nine
  listing languages (the iPad and Watch sets were English everywhere). The capture
  rigs now take the complete scene set per locale, switch the simulator's system
  language, and wait for two identical frames before keeping one.

- The watch's payment amount crown is bounded by the debt's balance instead of
  running to 100,000 and snapping back, and it only writes when the value changes.

### Internal
- `ConfettiView` imports Combine explicitly (cleared two compiler warnings).
- Watch screenshot flow: the "payment" scene is pushed with a value-based
  navigation path. The old `navigationDestination(isPresented: .constant(true))`
  re-created `AddPaymentView` on every frame under watchOS 27, so the app never
  left its launch splash and the rig captured the splash. Launch-argument gated;
  no effect on normal runs.

## [1.4.2] — 2026-09-18

Store-only change carried on a version: the App Store name lost its hyphen
("Embr Burn Your Debts").

## v1.4.0 (build 10)

Embr is a utility, and it was wired like a game: the only support surface was pinned to the bottom of the debt list, where most people never saw it.

### Added
- **An About & Support screen** (`AboutView`), presented from a new info button in the header. The header is the one piece of chrome present in every state, so support is now reachable on a fresh install with no debts, in landscape/iPad, and without scrolling past every debt card. It carries `MillerKit`'s `AboutSection` (version, privacy policy, app page), `SupportSection` (report a bug / suggest a feature / ask a question / translation feedback), and `LoveThisAppSection` (rate it, other apps).

### Fixed
- **The support and rating sections were effectively unreachable.** `SupportSection`/`LoveThisAppSection` were rendered only in `ContentView`'s portrait branch, at the tail of the debt `List`. That meant: nothing at all when `debtTracker.debts.isEmpty` (the empty state is a bare `VStack`), nothing in the landscape branch, and otherwise below every debt card. They've moved to `AboutView` and are gone from the list.
- **The version can't go stale.** `AboutView` reads it via `MillerKit.AppVersion` from the app bundle rather than having a number typed in.

### Changed
- MillerKit 1.1.0, for `AboutSection` / `AppVersion` and a support catalog that's complete in all eight languages.

## [1.4.1] — 2026-09-01

Maintenance release: refreshed, fully localized App Store screenshots across all eight additional languages, and small under-the-hood refinements. The screenshot rig's demo mode also became an explicit flag (below).

## [Unreleased]

### Internal
- **`DebtTracker` demo mode is an explicit flag, not a type sniff.** The
  screenshot rig used to be detected as "any store that isn't
  `NSUbiquitousKeyValueStore`", so the injected `MockKeyValueStore` in
  `EmbrTests` was misread as demo mode: the tracker skipped
  `store.synchronize()` and never loaded persisted debts, failing 3 of 294
  tests. `init` now takes `demoMode:` and the screenshot rigs pass it
  explicitly; the KVS-notification and key-rotation wiring stays gated on the
  real iCloud store so injected doubles remain hermetic.
  **No user-facing effect** — in shipping code the store is always
  `NSUbiquitousKeyValueStore.default`, so the old type check already resolved
  to the correct (non-demo) branch for every real user, and demo mode is
  unreachable without the `-EmbrScreenshotScene` launch argument. The defect
  was introduced after build 8 and therefore never reached the App Store.
- **Coverage gate wired into Soren** (`coverage` suite, min 75%). Fixed two
  defects that previously made it unrunnable: it now resolves a concrete
  simulator UDID (identically-named devices across three iOS runtimes made the
  destination ambiguous) and signs with the team instead of forcing
  `CODE_SIGNING_REQUIRED=NO` (unsigned, the keychain-backed encryption tests
  fail spuriously). Skips cleanly when no simulator or signing identity exists.

## [1.2.0] — 2026-06-12 (builds 4–8)

> These changes shipped to users. Build 8 is the build attached to the live
> 1.2.0 on the App Store (uploaded 2026-06-12, READY_FOR_SALE). This section
> was mislabelled `[Unreleased]` until 2026-07-18 even though every item in it
> was already in customers' hands — do not read it as a pending backlog.

### Added
- **Watch complications now show real payoff data per family** (previously
  every family rendered the same generic content). Circular: payoff
  progress ring with a flame + "%" stacked center. Corner: progress ring
  with the days-until-due countdown ("Due today" / "Due tomorrow" /
  "Due in N days") curving along the dial edge, falling back to "% paid".
  Rectangular: balance-left + % header, mini progress bar, and a
  next-payment line ("Next $150 · Jun 15", else the projected debt-free
  date). Inline: "Next: $150 · Jun 15". Every label comes from the new
  `Shared/WatchComplicationFormat` (pure, locale-pinned, unit-tested under
  the coverage gate), the empty state is a dignified flame + "Embr" on
  every family, and the flame stays `widgetAccentable`/template-safe on
  tinted and monochrome faces.
- **Siri takes the payment amount — and the debt — in one utterance**:
  "Log a fifty dollar payment in Embr", "Pay $200 toward Car Loan in
  Embr", "When will Car Loan be paid off in Embr". App Shortcut phrases
  can only interpolate enums/entities (never raw numbers), so
  `AddPaymentIntent.amount` is now an optional `PaymentAmountEntity`:
  Siri's `\(\.$amount)` vocabulary trains on common denominations plus
  each active debt's regular payment, and its `EntityStringQuery` resolves
  arbitrary CUSTOM amounts typed or spoken in follow-ups. The
  parameterless phrases remain — without an amount the intent logs the
  debt's regular (default/minimum) payment and only asks when none is
  configured. The parameter vocabulary is re-pushed through the existing
  deferred `AppShortcutsRegistrar` burst (the linkd first-launch lesson),
  and `AppShortcutsMetadataTests` now pin the `${amount}`/`${debt}` phrase
  tokens plus the surviving parameterless variants.

### Fixed
- **Watch complications stuck on the empty state while the watch app showed
  real data** (the long-standing "complication repeatedly fails to load the
  data the app shows on tap"). Root cause: `EmbrWatchApp` constructed a bare
  `DebtTracker()` — whose `snapshotStore` is nil — so the watch app NEVER
  wrote a `WidgetSnapshot` into the `group.com.blaineam.Embr` App Group
  container and never asked WidgetKit to reload; `EmbrWatchWidgets` read an
  empty store forever. (The suspected appex entitlement gap was ruled out:
  all four targets declare the same app group and every target's
  `CODE_SIGN_ENTITLEMENTS` is wired.) The watch app now uses
  `DebtTracker.shared` (wired to `WidgetSnapshotStore.shared`), republishes
  the snapshot on every `scenePhase == .active` (so data that synced via
  iCloud KVS while backgrounded reaches the complication the moment the
  user opens the app), and the existing KVS `didChangeExternally` path
  still republishes on phone→watch sync. Defense in depth so this class of
  failure self-heals instead of camping overnight:
  - `WidgetTimelineBuilder.nextRefreshDate(for: nil, …)` now retries in
    15 minutes (`missingSnapshotRetryInterval`) instead of waiting for the
    next midnight when no snapshot exists yet.
  - `WidgetSnapshot`/`DebtWidgetInfo` decode tolerantly: missing fields
    fall back to defaults, malformed debt entries are dropped (not fatal),
    so schema drift between writer and reader builds can never strict-fail
    the provider into a dead complication.
  - The write→reload contract is a testable seam
    (`DebtTracker.widgetReloadHandler`), pinned by the new
    `WatchComplicationRecoveryTests` (17 tests: decode-tolerance matrix,
    absent/partial/current provider mapping, write→reload accounting).
  - The watch widget provider logs snapshot load success/absence to the
    `com.blaineam.Embr.watch.widgets` subsystem for on-hardware QA via
    `log stream`.
- **Siri voice invocation: App Shortcuts registration raced first-launch
  indexing** (root cause of the persistent "Embr hasn't added support for
  Siri", surviving build 5 and a device reboot). Forensics on the build-5
  IPA proved every static artifact healthy — single `Metadata.appintents`
  in `Embr.app` only (no duplicates in the widget/watch bundles), all four
  shortcuts with parameterless `${applicationName}` phrases, NLU trained
  with both Embr/Ember spellings — and `log stream` against linkd/
  siriactionsd in the iOS 26.4 simulator showed registration, interpolation,
  Biome phrase donation, and contextual-action indexing all succeed. The
  one real failure: `EmbrAppShortcuts.updateAppShortcutParameters()` was
  called synchronously in `EmbrApp.init()`, ~7 ms into the first launch
  after an install — before linkd finishes indexing the new bundle
  (~1 s) — and failed in-process with `LNMetadataProviderErrorDomain 9004`
  ("No app shortcuts provider mangled type name in bundle"). The API
  returns `Void`, so the failure was silent and never retried: the
  app-side push that activates Siri's voice phrase set never landed on
  exactly the launch QA performs after a TestFlight install (the Shortcuts
  app reads static bundle metadata and kept working). New
  `AppShortcutsRegistrar` defers registration to `scenePhase == .active`
  and retries on a 0 s/2 s/8 s burst that straddles the indexing window,
  re-arming on every foreground activation (iOS is known to expire voice
  registrations for rarely used apps — FB16978432).
- **Siri couldn't match the spoken app name** ("Sorry, Embr hasn't added
  support for Siri" for App Shortcut phrases like "Log a payment in Embr",
  even though the intents worked in the Shortcuts app). Build 4's bundle
  metadata was verified complete (`Metadata.appintents` with all four
  shortcuts and trained NLU assets shipped in the IPA), but the SSU phrase
  model trained the `${applicationName}` slot with only the literal spelling
  "Embr" — Siri's speech recognizer transcribes the spoken name as "Ember",
  so voice invocations never matched. Added `INAlternativeAppNames` to the
  app `Info.plist` with an "Ember" alias (+ pronunciation hint), which App
  Intents SSU training now includes as an app-name synonym. Note: after
  installing an update, Siri can take a few minutes (or a reboot) to index
  new phrases.

### Internal
- **Build 8**: `CURRENT_PROJECT_VERSION` 7 → 8 across all shipping
  targets/configs (app, Widgets, Watch app, Watch widgets).
- **Build 7**: `CURRENT_PROJECT_VERSION` 6 → 7 across all shipping
  targets/configs (app, Widgets, Watch app, Watch widgets).
- **Local CI wrapper**: `scripts/local-ci-archive.sh` thin wrapper over the
  shared `_shared/local-ci-archive.sh` (per-project tweaks live in
  `.local-ci.conf`).
- **Build 6**: `CURRENT_PROJECT_VERSION` 5 → 6 across all shipping
  targets/configs (app, Widgets, Watch app, Watch widgets).
- **App Shortcuts test hardening**: `AppShortcutsMetadataTests` now also
  walks every embedded bundle (`PlugIns/*.appex`, `Watch/*.app` and its
  PlugIns) and asserts none declares App Shortcuts or extracts an
  `AppShortcutsProvider` — duplicate providers in extensions can break
  Siri resolution app-wide. New `AppShortcutsRegistrarTests` (3 tests) pin
  the retry contract: one attempt per delay, superseding cancels in-flight
  bursts, and the default burst outlasts the post-install indexing window.
- **Build 5**: `CURRENT_PROJECT_VERSION` 4 → 5 across all shipping
  targets/configs (app, Widgets, Watch app, Watch widgets).
- **App Shortcuts metadata regression tests**: new hermetic
  `AppShortcutsMetadataTests` (5 tests) run against the host app bundle and
  assert `Metadata.appintents/extract.actionsdata` is present, all four App
  Shortcuts are extracted, every phrase contains the `${applicationName}`
  token, and the "Ember" `INAlternativeAppNames` alias survives — guarding
  the Siri phrase pipeline against silent extraction regressions.
- **Build 4**: `CURRENT_PROJECT_VERSION` 3 → 4 across all shipping
  targets/configs (app, Widgets, Watch app, Watch widgets).
- **Coverage gate**: `Shared/EmbrTheme.swift` (pure SwiftUI widget styling)
  added to the explicit view-body exclusions; the new `Shared/DeepLink.swift`
  logic IS gated and fully covered (app-logic coverage 77.1% → 78.7%).
- **Integer build numbers**: `CURRENT_PROJECT_VERSION` migrated from dotted
  `1.2.0` to integer `3` across all shipping targets/configs (app, Widgets,
  Watch app, Watch widgets); `MARKETING_VERSION` stays `1.2.0`. First
  segment 3 > 1, so build 3 sorts above every prior dotted build on the
  App Store Connect train.

### Added
- **Ember Glow widget theming**: every widget family redesigned to match the
  brand's Ember Glow look (new `Shared/EmbrTheme.swift`): deep
  charcoal-brown → ember radial-glow `containerBackground` (warm cream glow
  in light mode), ember→amber gradient gauges and progress bars with a
  subtle glow, flame accent glyphs, and rounded brand typography — with
  information density unchanged. Lock-screen/watch-face accessories stay
  monochrome-safe (`AccessoryWidgetBackground` for circular/corner, clear
  inline); the watch Smart Stack rectangular gets the dark glow. Static
  gradients only, so timeline snapshot rendering stays cheap; in-code widget
  previews (`#Preview(as:)`) added for every family.
- **systemLarge Payoff Progress widget**: a large home-screen family showing
  the total payoff gauge plus up to four tappable debt rows.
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
- **Per-debt widget deep links**: tapping a debt row in the medium/large
  Payoff Progress widget now opens that debt's detail sheet instead of just
  launching the app. Widget side: each listed debt is its own
  `Link(destination: embr://debt/<uuid>)` rather than one family-level
  `widgetURL` that always landed on the dashboard (single-tap families keep
  `widgetURL` to their most relevant target). App side: URLs are parsed via
  the new shared typed `DeepLink`, and a debt link that cold-launches the
  app before the iCloud KVS debt list loads is queued
  (`PendingDeepLinkQueue`) and presented as soon as the debt appears —
  previously the route was silently dropped. `embr://summary` now also
  dismisses any covering sheet. 19 hermetic tests cover URL
  construction/parsing round-trips and the pending-route queue.
- **Watch add-payment layout**: the debt name no longer collides with the
  "Amount" navigation title on the crown amount screen.

## [1.2.0] — 2026-06-11 (build 3, initial 1.2.0 submission)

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
