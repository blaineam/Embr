// soren.config.mjs — QA suites for Embr.
//
// Run locally:   node ../../_shared/soren/soren.mjs run Embr
//                node ../../_shared/soren/soren.mjs run Embr unit
//                node ../../_shared/soren/soren.mjs doctor Embr
//
// Soren (🦉, the QA counterpart to Rocket) lives in _shared/soren and is pluggable
// per project via this file. See _shared/soren/docs/config.md for every field.
//
// LAYOUT NOTE: the git repo is NESTED — Apps/Embr/Embr. Soren's discovery only
// scans one level (Apps/<Dir>/soren.config.mjs), so a one-line re-export shim
// lives at Apps/Embr/soren.config.mjs and points here. Because that shim makes
// the *resolved* config path the OUTER directory, `root` is pinned explicitly to
// this file's own directory rather than left to default.
//
// SIMULATOR NOTE: `OS=latest` is not decoration. This machine carries three iOS
// runtimes (26.5 and TWO distinct 27.0 builds) exposing identically-named devices;
// an unpinned `name=…` destination is ambiguous and intermittently dies with
// "Mach error -308 (ipc/mig) server died" before a single test runs.

import { fileURLToPath } from 'node:url';

export default {
  name: 'Embr',
  root: fileURLToPath(new URL('.', import.meta.url)),

  suites: {
    // ── The hermetic unit suite: the payoff math (PaymentLogic, DebtTracker — the
    //    "avalanche vs. paying-extra" plans a CPA signed off on), the AES-GCM
    //    EncryptionManager + its 90-day key rotation, the KVS sync layer (exercised
    //    through MockKeyValueStore), the widget snapshot/timeline builders, the
    //    watch payment view model, and deep-link parsing.
    //
    //    This is the highest-value suite in the repo: Embr's whole product claim is
    //    that the numbers are right, and every number flows through Shared/.
    //
    //    SIGNED — and this one was learned the hard way. EncryptionManagerTests and
    //    DebtTrackerTests are NOT pure-Swift: they drive the REAL keychain through
    //    EncryptionManager.shared. Run unsigned, the test host has no keychain
    //    entitlement, KeychainManager's read returns nil, getOrCreateKey reads that
    //    as "no key yet" and mints a FRESH key on every call — so every encrypt and
    //    the matching decrypt use different keys and 10 tests fail with
    //    "decryptionFailed" / "0 is not equal to 3", none of which is a real
    //    regression. Signing with the team makes those 10 go green. (This is the
    //    project-wide keychain hazard: a nil read means LOCKED-or-unentitled, not
    //    absent.)
    unit: {
      type: 'xcodebuild-test',
      project: 'Embr.xcodeproj',
      scheme: 'Embr',
      destination: 'platform=iOS Simulator,name=iPhone 17 Pro Max,OS=latest',
      signing: { team: '8ZVSPZYSVF' },
      extraArgs: ['-only-testing:EmbrTests', '-parallel-testing-enabled', 'NO'],
      description: 'EmbrTests — payoff math, encryption, KVS sync, widgets, watch VM',
    },
    // KNOWN RED (3 of 294, pre-existing, deterministic — NOT flaky, NOT caused by
    // this wiring). DebtTrackerTests.testInitialization_CallsSynchronize,
    // .testInitialization_LoadsFromStore and .testSave_MultipleDebts_AllPersisted
    // cannot pass against today's app code. Root cause is one line in
    // Shared/DebtTracker.swift:98 —
    //     let isScreenshotMode = !(store is NSUbiquitousKeyValueStore)
    // Screenshot/demo mode is inferred from the store's TYPE, so ANY injected store
    // — including EmbrTests' MockKeyValueStore — is treated as demo mode. In that
    // branch DebtTracker never calls store.synchronize() and never loads persisted
    // debts, so the three assertions (synchronizeCalled, and 3 debts loaded back)
    // are unreachable by construction. The tests are asserting the CORRECT
    // behaviour; the type-sniffing is the bug. The fix is an explicit demo/screenshot
    // FLAG on the initializer instead of a type check.
    //
    // Deliberately NOT skipped: unlike Luma's Photos hang, these fail fast and
    // terminate, so the gate still works — it is correctly reporting a real defect.
    // Embr will not go release-green until DebtTracker's mode detection is fixed.

    // ── NOT WIRED: scripts/coverage-check.sh (app-logic coverage ratchet, min 75%
    //    — the strictest of these four apps, and right for a financial calculator).
    //    It is still the archive-time gate via .local-ci.conf PREBUILD_CMD, but it
    //    is not a soren suite because it would fail here for two environmental
    //    reasons that have nothing to do with the code:
    //      1. it picks its simulator with `simctl list … | grep iPhone | head -1`
    //         and passes it to xcodebuild by NAME with no OS pin — this machine has
    //         three iOS runtimes exposing identically-named devices, so the
    //         destination is ambiguous and the run hangs or dies with
    //         "Mach error -308 (ipc/mig) server died";
    //      2. it forces CODE_SIGNING_REQUIRED=NO, which is exactly the unsigned
    //         keychain trap described on the `unit` suite above — 10 encryption and
    //         persistence tests fail before coverage is ever computed.
    //    Fix both in the script (pin OS=latest, sign with the team) and this becomes
    //    a legitimate third suite. The same defect exists in Deepsi's and
    //    Mi Speaks's copies of the script.

    // ── The UI suite: page-object-driven XCUITests (EmbrUITests/{Pages,Flows,Helpers})
    //    covering add/edit/delete debt, the context menu, the zero-balance
    //    celebration, and an accessibility audit. Real tests, not a screenshot rig —
    //    the screenshot rigs are separate shell entry points
    //    (scripts/capture_screenshots.sh, scripts/capture_ios_screenshots.sh) and are
    //    intentionally NOT suites: they are capture tools, not tests.
    //
    //    SIGNED, with the team. Embr's debts are AES-GCM encrypted under a key held
    //    in the *iCloud* keychain (kSecAttrSynchronizable), read through a keychain
    //    access group shared with the watch, and the widgets read an App Group
    //    (group.com.blaineam.Embr) snapshot. An unsigned simulator build has none of
    //    those entitlements, so KeychainManager silently fails, DebtTracker decrypts
    //    nothing, and every dashboard assertion fails for a reason that has nothing
    //    to do with the code under test.
    ui: {
      type: 'xcodebuild-test',
      project: 'Embr.xcodeproj',
      scheme: 'Embr',
      destination: 'platform=iOS Simulator,name=iPhone 17 Pro Max,OS=latest',
      signing: { team: '8ZVSPZYSVF' },
      extraArgs: ['-only-testing:EmbrUITests', '-parallel-testing-enabled', 'NO'],
      description: 'EmbrUITests (signed — keychain + App Group entitlements)',
    },
  },

  // No separate build-only gate for the EmbrWatch / EmbrWidgets / EmbrWatchWidgets
  // schemes. Unlike Haven's HavenMac — a genuinely separate app that nothing else
  // compiles — all three of Embr's satellite targets are PBXTargetDependencies of
  // the Embr app and are copied in by its "Embed Watch Content" / "Embed Foundation
  // Extensions" phases, so building the `Embr` scheme already compiles every one of
  // them (EmbrWatch and EmbrWatchWidgets for the watchOS simulator SDK). Adding
  // build-only suites would re-compile them for no extra signal.

  // Embr DOES have a real migration surface: the encryption key rolls every 90 days
  // with transparent re-encryption of previously stored payloads, so old-key data
  // must stay readable across a rotation. Those tests live in EmbrTests.
  migration: ['unit'],

  release: { requireGreen: ['unit', 'ui'] },
};
