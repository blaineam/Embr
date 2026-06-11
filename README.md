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

Data flow: debts are AES-GCM encrypted and synced through iCloud Key-Value
Storage; the encryption key lives in iCloud Keychain (shared with the watch
via a keychain access group). Widgets read an unencrypted-on-device snapshot
written to the `group.com.blaineam.Embr` App Group container.

> Release note: the App Group (`group.com.blaineam.Embr`) and the new
> watch/widget bundle ids need to exist in the developer portal before
> device/archive builds; automatic signing in Xcode will register them on
> first device build.
