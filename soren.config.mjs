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
import { execFileSync } from 'node:child_process';

// watchOS simulator for the `watch` suite, resolved to a concrete UDID at
// config load. A NAMED watch destination ("name=Apple Watch Series 11 (46mm)")
// does not resolve in xcodebuild — the parenthesised size breaks the matcher
// (Tri-Add hit the same thing) — and this machine has the same watch name on
// two watchOS runtimes, so a UDID is the only unambiguous pin. Newest runtime
// wins, then the preferred model, then a stable UDID tiebreak.
function watchDestination() {
  const preferred = ['Apple Watch Series 11 (46mm)', 'Apple Watch Series 12 (46mm)', 'Apple Watch Ultra 3 (49mm)'];
  try {
    const { devices } = JSON.parse(execFileSync('xcrun', ['simctl', 'list', 'devices', 'available', '--json'], { encoding: 'utf8' }));
    let best = null;
    for (const [runtime, devs] of Object.entries(devices)) {
      const m = runtime.match(/SimRuntime\.watchOS-(\d+)-(\d+)/);
      if (!m) continue;
      const version = Number(m[1]) * 1000 + Number(m[2]);
      for (const d of devs) {
        if (!d.isAvailable || !preferred.includes(d.name)) continue;
        const key = [version, -preferred.indexOf(d.name), d.udid];
        const better = !best || key[0] > best.key[0] || (key[0] === best.key[0] && (key[1] > best.key[1] || (key[1] === best.key[1] && key[2] > best.key[2])));
        if (better) best = { key, udid: d.udid };
      }
    }
    if (best) return `platform=watchOS Simulator,id=${best.udid}`;
  } catch { /* no Xcode / simctl on this host — soren reports the suite skipped */ }
  return 'platform=watchOS Simulator,name=Apple Watch Series 11 (46mm),OS=latest';
}

// DEDICATED UI SIMULATOR. The default "iPhone 17 Pro Max" is shared by every
// app's suites, and several agents (and Hopps) run them at once. On 2026-10-05
// Embr's `ui` lost a test to exactly that: a second Embr run launched the app on
// the same device mid-test, and the runner waited 18 minutes for a launch that
// never completed. `ui` therefore runs on a simulator only it uses, created on
// first use on the newest iOS runtime and shut down afterwards.
function dedicatedSimulator(name, deviceType, platform = 'iOS') {
  try {
    const list = (...a) => JSON.parse(execFileSync('xcrun', ['simctl', 'list', ...a, '--json'], { encoding: 'utf8' }));
    for (const devs of Object.values(list('devices').devices)) {
      const hit = devs.find((d) => d.name === name && d.isAvailable);
      if (hit) return `platform=${platform} Simulator,id=${hit.udid}`;
    }
    const runtimes = list('runtimes').runtimes
      .filter((r) => r.platform === platform && r.isAvailable)
      .sort((x, y) => y.version.localeCompare(x.version, undefined, { numeric: true }));
    // The first device type a runtime accepts, on the newest that does. Some runtimes are for one model only.
    for (const type of [deviceType].flat()) {
      const runtime = runtimes.find((r) => (r.supportedDeviceTypes ?? []).some((d) => d.identifier === type));
      if (!runtime) continue;
      try {
        // simctl may explain its choice before the new id.
        const udid = execFileSync('xcrun', ['simctl', 'create', name, type, runtime.identifier], { encoding: 'utf8' })
          .match(/[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}/g)?.pop();
        if (udid) return `platform=${platform} Simulator,id=${udid}`;
      } catch { /* this runtime has no such device — try the next */ }
    }
  } catch { /* no simctl on this host — fall through */ }
  return null;
}

const PRO_MAX = [
  'com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max',
  'com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro-Max',
];

// SIMULATOR OVERRIDES. A loaded machine (or an agent lane told to boot at most
// one simulator) can pin every suite to a device it already has booted instead
// of letting each suite pick/boot its own:
//   EMBR_IOS_SIM_UDID    → unit, ui (and scripts/coverage-check.sh)
//   EMBR_IPAD_SIM_UDID   → ui-ipad
//   EMBR_WATCH_SIM_UDID  → watch, ui-watch
// Unset, every suite keeps its normal destination below.
const pinned = (env, platform) => (process.env[env] ? `platform=${platform} Simulator,id=${process.env[env]}` : null);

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
      buildGroup: 'ios',
      project: 'Embr.xcodeproj',
      scheme: 'Embr',
      destination: pinned('EMBR_IOS_SIM_UDID', 'iOS')
        ?? dedicatedSimulator('Embr UI iPhone Pro Max', PRO_MAX)
        ?? 'platform=iOS Simulator,name=iPhone 18 Pro Max,OS=latest',
      signing: { team: '8ZVSPZYSVF' },
      extraArgs: ['-only-testing:EmbrTests', '-parallel-testing-enabled', 'NO'],
      description: 'EmbrTests — payoff math, encryption, KVS sync, widgets, watch VM',
    },
    // ── The app-logic coverage ratchet (min 84% — the strictest of these apps, and
    //    right for a financial calculator), and also the archive-time gate
    //    (.local-ci.conf PREBUILD_CMD) — same script, one source of truth, so a drop
    //    is caught here rather than at archive time. It runs EmbrTests a second time
    //    with coverage on; that duplicate run is the price of the ratchet and is why
    //    it is a separate suite rather than folded into `unit`.
    //
    //    Two defects had to be fixed in the script before it could be wired in:
    //      1. it picked its simulator with `simctl list … | grep iPhone | head -1`
    //         and passed it to xcodebuild by NAME with no OS pin — this machine has
    //         three iOS runtimes exposing identically-named devices, so the
    //         destination was ambiguous and the run hung or died with
    //         "Mach error -308 (ipc/mig) server died". It now resolves a concrete
    //         device UDID, which is unambiguous by construction.
    //      2. it forced CODE_SIGNING_REQUIRED=NO — exactly the unsigned keychain trap
    //         described on the `unit` suite above, failing 10 encryption and
    //         persistence tests before coverage was ever computed. It now signs with
    //         team 8ZVSPZYSVF, and skips cleanly (exit 0) when the machine has no
    //         codesigning identity at all, so the archive pipeline still works
    //         elsewhere.
    coverage: {
      type: 'cmd',
      cmd: './scripts/coverage-check.sh',
      description: 'app-logic coverage ratchet (min 84%)',
    },

    // ── The UI suite: page-object-driven XCUITests (EmbrUITests/{Pages,Flows,Helpers})
    //    covering the dashboard summary and cards, add/edit/delete debt, the
    //    detail sheet, the context menu, the zero-balance celebration, the
    //    Paid Off section, extra payments, About, widget deep links, the
    //    landscape layout, and an accessibility audit. Each test launches the
    //    app with --uitesting -UITestFixture <name>: a DEBUG-only in-memory
    //    store + keychain (Shared/Testing/UITestFixtures.swift), so nothing
    //    touches the developer's real iCloud data. Real tests, not a screenshot rig —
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
      buildGroup: 'ios',
      project: 'Embr.xcodeproj',
      scheme: 'Embr',
      destination: pinned('EMBR_IOS_SIM_UDID', 'iOS')
        ?? dedicatedSimulator('Embr UI iPhone Pro Max', PRO_MAX)
        ?? 'platform=iOS Simulator,name=iPhone 18 Pro Max,OS=latest',
      shutdownSimulator: true,
      signing: { team: '8ZVSPZYSVF' },
      extraArgs: ['-only-testing:EmbrTests', '-only-testing:EmbrUITests', '-parallel-testing-enabled', 'NO'],
      coverageExclude: [/^EmbrWatch(Widgets)?\.(app|appex)$/],
      description: 'EmbrTests + EmbrUITests (signed — keychain + App Group entitlements)',
    },

    // ── The same EmbrUITests on an iPad: the iPad layouts (side-by-side
    //    chart + list in landscape, sheets as form sheets) and every flow at
    //    iPad size. Dedicated simulator for the same reason as `ui`.
    'ui-ipad': {
      type: 'xcodebuild-test',
      buildGroup: 'ios',
      project: 'Embr.xcodeproj',
      scheme: 'Embr',
      destination: pinned('EMBR_IPAD_SIM_UDID', 'iOS')
        ?? dedicatedSimulator('Embr UI iPad Pro 11 M5', 'com.apple.CoreSimulator.SimDeviceType.iPad-Pro-11-inch-M5-12GB')
        ?? 'platform=iOS Simulator,name=iPad Pro 11-inch (M5),OS=latest',
      shutdownSimulator: true,
      signing: { team: '8ZVSPZYSVF' },
      extraArgs: ['-only-testing:EmbrTests', '-only-testing:EmbrUITests', '-parallel-testing-enabled', 'NO'],
      coverageExclude: [/^EmbrWatch(Widgets)?\.(app|appex)$/],
      description: 'EmbrTests + EmbrUITests on iPad (signed)',
    },

    // ── watchOS UI tests (EmbrWatchUITests): the watch dashboard's empty /
    //    populated / all-paid-off states and the Log Payment flow, on the same
    //    hermetic --uitesting fixtures as the iOS UI tests. Dedicated watch
    //    simulator, shut down afterwards.
    'ui-watch': {
      type: 'xcodebuild-test',
      buildGroup: 'watch',
      project: 'Embr.xcodeproj',
      scheme: 'EmbrWatch',
      destination: pinned('EMBR_WATCH_SIM_UDID', 'watchOS')
        ?? dedicatedSimulator('Embr UI Watch S11 46mm', ['com.apple.CoreSimulator.SimDeviceType.Apple-Watch-Series-11-46mm', 'com.apple.CoreSimulator.SimDeviceType.Apple-Watch-Series-12-46mm'], 'watchOS')
        ?? watchDestination(),
      shutdownSimulator: true,
      signing: { team: '8ZVSPZYSVF' },
      extraArgs: ['-only-testing:EmbrWatchTests', '-only-testing:EmbrWatchUITests', '-parallel-testing-enabled', 'NO'],
      coverageExclude: [/^Embr(Widgets)?\.(app|appex)$/],
      description: 'EmbrWatchTests + EmbrWatchUITests — watch dashboard + Log Payment flow',
    },

    // ── watchOS-native unit tests: EmbrWatchTests is hosted by the EmbrWatch
    //    app and compiles the watch build of Shared/ — the payoff math, the
    //    encryption key lifecycle, legacy migration, KVS sync, PaymentLogic,
    //    the Digital Crown payment view model and the complication snapshot
    //    decoding — and runs it on the watchOS simulator (the `unit` suite only
    //    ever ran that code on iOS). It shares those test files with EmbrTests
    //    through folder membership exceptions, plus EmbrWatchTests/ for watch-
    //    only guards (the build-7 "watch tracker has no snapshot store" bug).
    //    Signed for the same keychain reason as `unit`.
    watch: {
      type: 'xcodebuild-test',
      buildGroup: 'watch',
      project: 'Embr.xcodeproj',
      scheme: 'EmbrWatch',
      destination: pinned('EMBR_WATCH_SIM_UDID', 'watchOS') ?? watchDestination(),
      signing: { team: '8ZVSPZYSVF' },
      extraArgs: ['-only-testing:EmbrWatchTests', '-parallel-testing-enabled', 'NO'],
      description: 'EmbrWatchTests — watchOS-native shared logic + watch VM + build-7 guard',
    },

    // ── The last release writes debts, this build reads them (installed over it).
    upgrade: {
      type: 'cmd',
      cmd: './scripts/upgrade-check.sh',
      description: 'data saved by the last release shows in this build',
    },

    // ── Localization gate: every catalog key translated (state `translated`)
    //    in all 8 shipped non-English locales, format specifiers consistent
    //    with the source, and Localizable.xcstrings a member of all four
    //    text-bearing targets (app, watch, widgets, watch widgets). Pure node,
    //    no simulator, ~0.1 s.
    l10n: {
      type: 'cmd',
      cmd: 'node',
      args: ['scripts/check-xcstrings.mjs'],
      description: 'xcstrings completeness (9 locales) + specifiers + target membership',
    },
  },

  // No separate build-only gate for the EmbrWidgets / EmbrWatchWidgets schemes
  // (EmbrWatch now has its own test suite, `watch`, above). Unlike Haven's HavenMac — a genuinely separate app that nothing else
  // compiles — all three of Embr's satellite targets are PBXTargetDependencies of
  // the Embr app and are copied in by its "Embed Watch Content" / "Embed Foundation
  // Extensions" phases, so building the `Embr` scheme already compiles every one of
  // them (EmbrWatch and EmbrWatchWidgets for the watchOS simulator SDK). Adding
  // build-only suites would re-compile them for no extra signal.

  // Embr DOES have a real migration surface: the encryption key rolls every 90 days
  // with transparent re-encryption of previously stored payloads, so old-key data
  // must stay readable across a rotation, and pre-encryption plaintext debts are
  // migrated on first launch. Those tests (EncryptionKeyLifecycleTests,
  // LegacyMigrationTests, EncryptionManagerTests) live in EmbrTests.
  migration: ['unit'],

  release: { requireGreen: ['unit', 'ui', 'coverage', 'upgrade', 'watch', 'l10n'] },
};
