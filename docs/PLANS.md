# Free plan and Embr Plus

From 1.6.0 Embr is free to download.

| | Free | Embr Plus |
|---|---|---|
| Unpaid debts at a time | two | any number |
| What they may add up to | under $30,000, or a round amount near it in the device's currency | anything |
| Payoff plans, charts, extra payments, widgets, watch, Siri, iCloud | yes | yes |
| Scheduled payments (auto-apply) | no | yes |
| Payoff celebration | a quiet "well done" | the full one |

**Embr Plus** comes from any of: `com.blaineam.Embr.plus.monthly` ($1.99), `.plus.yearly` ($14.99),
`.plus.lifetime` ($39.99); a Miller Suite or Ultimate plan bought in any app; or having bought Embr
before it was free.

## Rules

- **A plan only decides about adding.** A debt that is in Embr stays visible, editable, payable and
  deletable for good: after a plan ends, when interest carries the total past the limit, when more
  arrive through iCloud. Never add a check that breaks this.
- Paid-off debts don't count, so paying one off makes room for the next.
- Raising a debt in its first 24 hours counts as adding it at that balance. Otherwise typing 1 and
  then 45,000 would be a way around the limit. After that, whatever the person enters is saved.
- The limit follows the currency, because Embr shows amounts without converting them (`FreePlan.totals`).
  A currency that isn't listed has no limit on the total.
- **Only a clear no from the App Store sets limits.** Until the first answer, or when the purchase
  record can't be read, nothing is limited; after that the last clear answer holds.
- Scheduled payments pause without Plus. Each debt keeps its switch and its place, so when Plus
  returns it catches up due date by due date. A balance changed by hand meanwhile is taken as current.
- The watch sells nothing. The iPhone leaves the answer in iCloud (`EmbrPlan`) and the watch reads it.
- The words on these screens are for people paying off debt: encourage, never frighten or shame.
  `EmbrPlusTests` holds a list of words that may not appear.

## Where it lives

`Shared/FreePlan.swift` the limits · `Embr/Suite/EmbrPlus.swift` products, earlier buyers, who has Plus ·
`Embr/Suite/SuiteStore.swift` asks the App Store · `Embr/Suite/EmbrPaywall.swift` words and colors ·
`Embr/Suite/EmbrArt.swift` the pictures · `Embr/Suite/PaywallArt.swift` the bundle walls (shared by every app's plans screen) ·
`Embr/Suite/PlusViews.swift` the places in the app that mention it · `Packages/MillerSuite` the shared
plans screen (`SuiteShowcaseView`) and purchase code (copied by `scripts/sync-miller-suite.sh`, don't edit) ·
`docs/plans-art/cards.html` draws the four cards (`Assets.xcassets/PlusCard1-4`) ·
`Bundle icons.xcassets` the other apps' icons, `SuiteIcon-<bundle id>`, for the two bundles. Which apps a
bundle shows comes from `miller-suite-registry.json`, so add the icon when an app joins it.

## Release day, in this order

1. In App Store Connect, check that every build ever sold is numbered **below 20** and this release is
   **20 or higher**. If not, change `firstFreeBuild` in `EmbrPlus.earlierBuyers`.
2. Drop the price to free. `freeSince` (2026-12-30) must not be later than that moment.
3. Release 1.6.0 right after. Anyone who downloads an older build in between gets everything for good.

Releasing before the price drops would lock out people who had just paid. So 1.6.0 goes to App Review
with **manual release**, and at the current price.
