# Embr - Burn Down Debts

Embr is a debt payoff planning app for iPhone, iPad, and Apple Watch.
It features:
* A clean interface
* fast calculations
* Privacy Centered with zero data collection
* Automatic iCloud Sync across your Apple Devices
* Siri & Shortcuts support — log payments and look up balances hands-free
* Home screen and lock screen widgets for payoff progress and the next payment due — Ember Glow themed, with tappable per-debt rows that deep link straight to each debt's details
* An Apple Watch app with payoff rings, a Smart Stack complication, and payment logging from the wrist
* Available in English, Simplified Chinese, Japanese, German, French, Spanish, Korean, Brazilian Portuguese and Italian — on iPhone, iPad, Apple Watch and in the widgets

Simple add the details about your debts in the app and instantly see two possible payoff plans to help motivate you to get out of debt fast.
Want to focus on an individual debt first, drag and reorder the debts around and see the calculations instantly update.

Embr is developed from the inherent need for a good app in the space and the math was approved by a CPA.

The "Paying Extra" plan uses the order of your debts and carries the minnimum monthly amount over to the next debt, factoring in interest and a configured monthly extra payment towards debt.

## Project layout

| Folder | Target | Notes |
| --- | --- | --- |
| `Embr/` | iOS app | SwiftUI app, App Intents in `Embr/Intents/` |
| `Shared/` | all | Models, DebtTracker, encryption, widget snapshot + payment logic shared across every target |
| `EmbrWidgets/` | iOS widget extension | Payoff Progress + Next Payment Due (system + lock screen families) |
| `EmbrWatch/` | watchOS app | Progress rings + Digital Crown payment flow |
| `EmbrWatchWidgets/` | watchOS widget extension | Smart Stack / complication families |
| `EmbrTests/`, `EmbrUITests/` | tests | Run with `xcodebuild test -scheme Embr` (parallel testing off) |
| `EmbrWatchTests/` | watchOS tests | Hosted by EmbrWatch; also compiles the shared `EmbrTests` logic suites. Run with `xcodebuild test -scheme EmbrWatch -only-testing:EmbrWatchTests` on a watchOS simulator (by UDID) |

GitHub runs lint, build, unit, qa and e2e on its Macs (`.github/pipeline.json`). The same stages by hand on a Mac:
`node ../../_shared/ci/pipeline/pipeline.mjs run [stage] [--full | --skip-tests]`.

Localization: one String Catalog, `Embr/Localizable.xcstrings`, is a member of
all four targets (app, widgets, watch app, watch widgets) — a bundle without it
renders English. Values persisted as English identifiers (payment schedules,
chart series) are shown through `Shared/LocalizedDisplay.swift`, never via
`rawValue`.

App Store screenshots: `./scripts/update-screenshots.sh --no-upload` runs both
capture rigs (watch, then iPhone + iPad) and captures the complete scene set in
every listing language (`screenshots/<device>/<locale>/`). Point the rigs at
dedicated simulators with `EMBR_WATCH_UDID`, `EMBR_IPHONE_UDID` and
`EMBR_IPAD_UDID`.

Data flow: debts are AES-GCM encrypted and synced through iCloud Key-Value
Storage; the encryption key lives in iCloud Keychain (shared with the watch
via a keychain access group). Widgets read an unencrypted-on-device snapshot
written to the `group.com.blaineam.Embr` App Group container.

> Release note: the App Group (`group.com.blaineam.Embr`) and the new
> watch/widget bundle ids need to exist in the developer portal before
> device/archive builds; automatic signing in Xcode will register them on
> first device build.

## License

Embr is free software under the [GNU AGPL, version 3 or later](LICENSE). Copyright (C) Blaine Miller.
The name, icon and artwork are not part of that license: see [TRADEMARKS.md](TRADEMARKS.md).
Third-party parts keep their own licenses: see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
Outside contributions need the [contributor agreement](CLA.md).
