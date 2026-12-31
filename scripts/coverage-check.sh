#!/usr/bin/env bash
#
# Embr app-logic coverage gate (ratchet).
#
# Runs the hermetic unit suite (EmbrTests — no UI tests) with code coverage
# enabled, computes APP-LOGIC line coverage, and FAILS (exit 1) if it drops
# below MIN_COVERAGE. Raise MIN_COVERAGE as coverage grows; never lower it.
#
# APP-LOGIC coverage = covered/executable lines over all non-test targets,
# deduplicated per source file (Shared/ compiles into four targets; each file
# counts once, at its best-covered instance), MINUS the explicit exclusions
# below. Exclusions are explicit by design — never silent:
#   - test bundles (EmbrTests.xctest, EmbrUITests.xctest)
#   - app SwiftUI view bodies + app shell (ContentView, EmbrApp, ChartView,
#     ConfettiView, DebtCardView, DebtDetailView, DebtSummaryCardView,
#     ExtraPaymentButtonView, MutatingDebtView, TextFieldDynamicWidth):
#     their only coverage comes incidentally from the test HOST app
#     launching, which is nondeterministic run-to-run — unusable under a
#     ratchet, and view bodies aren't unit-testable logic
#   - EmbrWatch/, EmbrWidgets/, EmbrWatchWidgets/ target-local sources:
#     watch/widget SwiftUI bodies (their shared logic lives in Shared/,
#     which IS gated — WidgetSnapshot 93%, WidgetTimelineBuilder 92%,
#     WatchPaymentViewModel 98%)
#   - Embr/Testing/, Shared/Testing/ (TestingConfiguration, UITestFixtures: UI-test-mode plumbing
#     that only executes under launch arguments)
#   - Embr/Intents/EmbrAppShortcuts.swift (declarative AppShortcuts phrase
#     list — no branching logic; Siri-exercised, not unit-testable)
#   - Shared/EmbrTheme.swift (Ember Glow widget palette/background — pure
#     SwiftUI view styling, same rationale as the other view bodies; the
#     deep-link logic in Shared/DeepLink.swift IS gated)
#   - Embr/Suite/EmbrPaywall.swift, EmbrArt.swift, PlusViews.swift (views) and
#     SuiteStore.swift (StoreKit, keychain and CloudKit I/O); the rules are in
#     EmbrPlus.swift, SuiteGate.swift and Shared/FreePlan.swift, which ARE gated
#   - Packages/MillerSuite/ (vendored copy; its tests run in its own repo)
#   - SourcePackages/checkouts/MillerKit/ (downloaded package; not Embr's code)
#   - generated code (*/DerivedSources/*, *GeneratedAssetSymbols*)
#
# Skips cleanly (exit 0) when no iOS simulator runtime is available, so an
# archive-only Xcode Cloud workflow stays green.
#
# Env:
#   MIN_COVERAGE   gate threshold, integer percent (default: ratchet below)

set -euo pipefail

# ── The ratchet. Only raise, never lower. ──
# Measured 77.1% app-logic on 2026-06-11 (after EncryptionManager tests
# lifted that file 39.5% → 80.2%), then 86.2% on 2026-10-05 (key lifecycle,
# keychain, legacy migration, cloud sync, PaymentLogic, payoff summary,
# localized display and Spotlight entity tests). MIN sits ~2% under the
# measurement to absorb host-app-launch coverage noise in DebtTracker/managers.
MIN_COVERAGE="${MIN_COVERAGE:-84}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCHEME="Embr"
TEST_TARGET="EmbrTests"
DD="/tmp/embr-coverage-dd"
XCRESULT="/tmp/embr-coverage-$$.xcresult"

echo "=== Embr app-logic coverage gate (min ${MIN_COVERAGE}%) ==="

# ── Simulator selection ──────────────────────────────────────────────────────
# Resolve a CONCRETE device UDID instead of passing a bare `name=`. Machines
# routinely carry several iOS runtimes exposing identically-named devices (this
# one has 26.5 plus two distinct 27.0 builds, all with an "iPhone 17 Pro"), and
# an unpinned name makes the destination ambiguous: xcodebuild either hangs
# before the first test or dies with
#   "Mach error -308 - (ipc/mig) server died - Failed to install or launch the
#    test runner".
# A UDID is unambiguous by construction. Selection prefers the newest iOS
# runtime, then the device names below, with a stable UDID tiebreak so repeat
# runs land on the same simulator.
SIM_SELECT_PY='
import json, re, sys
PREFERRED = ["iPhone 17 Pro Max", "iPhone 17 Pro", "iPhone 17", "iPhone 17e"]
try:
    devices = json.load(sys.stdin).get("devices", {})
except Exception:
    sys.exit(0)
best = None
for runtime, devs in devices.items():
    m = re.search(r"SimRuntime\.iOS-(\d+)-(\d+)", runtime)
    if not m:
        continue
    version = (int(m.group(1)), int(m.group(2)))
    for d in devs:
        name = d.get("name", "")
        if not d.get("isAvailable") or not name.startswith("iPhone") or "Duo" in name:  # Duo sims belong to the shared capture rig
            continue
        rank = PREFERRED.index(name) if name in PREFERRED else len(PREFERRED)
        key = (version, -rank, d["udid"])
        if best is None or key > best[0]:
            best = (key, d["udid"], "%s (iOS %d.%d)" % (name, version[0], version[1]))
if best:
    print("%s\t%s" % (best[1], best[2]))
'
# EMBR_IOS_SIM_UDID (shared with soren.config.mjs) pins a specific device.
if [ -n "${EMBR_IOS_SIM_UDID:-}" ]; then
    SIM_LINE="$EMBR_IOS_SIM_UDID	pinned by EMBR_IOS_SIM_UDID"
else
    SIM_LINE="$(xcrun simctl list devices available --json 2>/dev/null \
        | python3 -c "$SIM_SELECT_PY" 2>/dev/null || true)"
fi
SIM_UDID="${SIM_LINE%%	*}"
SIM_LABEL="${SIM_LINE#*	}"
if [ -z "$SIM_UDID" ]; then
    echo "  no iOS simulator available → skipping coverage gate (exit 0)."
    exit 0
fi
echo "  simulator: $SIM_LABEL — $SIM_UDID"

# ── Code signing ─────────────────────────────────────────────────────────────
# MUST be signed. EncryptionManagerTests and DebtTrackerTests are not pure
# Swift: they drive the REAL keychain through EncryptionManager.shared. Built
# unsigned, the test host carries no keychain entitlement, KeychainManager's
# read returns nil, getOrCreateKey reads that nil as "no key yet" and mints a
# FRESH key on every call — so each encrypt and its matching decrypt use
# different keys and 10 tests fail with "decryptionFailed" / "0 is not equal
# to 3", none of them real regressions. (Project-wide keychain hazard: a nil
# read means LOCKED-or-unentitled, not absent.)
#
# When the machine has no codesigning identity at all we skip cleanly (exit 0)
# rather than falling back to unsigned, which would produce exactly the bogus
# failures above — same contract as the no-simulator skip, so an archive-only
# Xcode Cloud workflow stays green.
SIGN_TEAM="${SIGN_TEAM:-8ZVSPZYSVF}"
# A GitHub runner has no identity and says so with SOREN_ADHOC_SIGN=1: a
# simulator only needs the entitlements embedded, which ad-hoc signing does.
if [ "${SOREN_ADHOC_SIGN:-0}" = 1 ]; then
    SIGN_ARGS=(CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=YES)
    echo "  signing: ad hoc"
elif ! security find-identity -v -p codesigning 2>/dev/null \
        | grep -qE '^ +[0-9]+\) [0-9A-F]{40} '; then
    echo "  no codesigning identity available → skipping coverage gate (exit 0)."
    exit 0
else
    SIGN_ARGS=(-allowProvisioningUpdates DEVELOPMENT_TEAM="$SIGN_TEAM" CODE_SIGN_STYLE=Automatic)
    echo "  signing: automatic, team $SIGN_TEAM"
fi

rm -rf "$XCRESULT"
cd "$ROOT"
LOG="/tmp/embr-coverage-$$.log"
if ! xcodebuild test \
        -project "Embr.xcodeproj" \
        -scheme "$SCHEME" \
        -only-testing:"$TEST_TARGET" \
        -destination "platform=iOS Simulator,id=$SIM_UDID" \
        -enableCodeCoverage YES \
        -parallel-testing-enabled NO \
        -derivedDataPath "$DD" \
        -resultBundlePath "$XCRESULT" \
        "${SIGN_ARGS[@]}" \
        > "$LOG" 2>&1; then
    echo "  UNIT TESTS FAILED — log: $LOG"
    tail -30 "$LOG"
    exit 1
fi
echo "  unit suite passed."

xcrun xccov view --report --json "$XCRESULT" > "/tmp/embr-coverage-$$.json"

python3 - "$MIN_COVERAGE" "/tmp/embr-coverage-$$.json" << 'PYEOF'
import json, fnmatch, sys
min_cov = float(sys.argv[1])
d = json.load(open(sys.argv[2]))
EXCLUDE = [
    "*/EmbrTests/*", "*/EmbrUITests/*",
    "*/Embr/ContentView.swift", "*/Embr/EmbrApp.swift",
    "*/Embr/ChartView.swift", "*/Embr/ConfettiView.swift",
    "*/Embr/DebtCardView.swift", "*/Embr/DebtDetailView.swift",
    "*/Embr/DebtSummaryCardView.swift", "*/Embr/ExtraPaymentButtonView.swift",
    "*/Embr/MutatingDebtView.swift", "*/Embr/TextFieldDynamicWidth.swift",
    "*/EmbrWatch/*", "*/EmbrWidgets/*", "*/EmbrWatchWidgets/*",
    "*/Embr/Testing/*", "*/Shared/Testing/*",
    "*/Embr/Intents/EmbrAppShortcuts.swift",
    "*/Shared/EmbrTheme.swift",
    "*/Embr/Suite/EmbrPaywall.swift", "*/Embr/Suite/EmbrArt.swift", "*/Embr/Suite/PlusViews.swift", "*/Embr/Suite/SuiteStore.swift",
    "*/Packages/MillerSuite/*",
    "*/SourcePackages/checkouts/MillerKit/*",
    "*/DerivedSources/*", "*GeneratedAssetSymbols*",
]
files = {}
for t in d["targets"]:
    if t["name"].endswith("Tests.xctest"):
        continue
    for f in t["files"]:
        p = f["path"]
        if any(fnmatch.fnmatch(p, pat) for pat in EXCLUDE):
            continue
        prev = files.get(p)
        if prev is None or f["coveredLines"] > prev["coveredLines"]:
            files[p] = f
cov = sum(f["coveredLines"] for f in files.values())
ex = sum(f["executableLines"] for f in files.values())
pct = 100.0 * cov / ex if ex else 0.0
print(f"  app-logic coverage: {pct:.2f}% ({cov}/{ex} lines, {len(files)} files)")
print(f"  raw total (no exclusions): {d['lineCoverage']*100:.2f}%")
if pct < min_cov:
    print(f"  FAIL: below MIN_COVERAGE={min_cov:.0f}%")
    worst = sorted(files.values(), key=lambda f: f["lineCoverage"])[:8]
    for f in worst:
        print(f"    {f['lineCoverage']*100:5.1f}%  {f['path'].rsplit('/',1)[-1]}")
    sys.exit(1)
print(f"  OK: >= MIN_COVERAGE={min_cov:.0f}%")
PYEOF

rm -rf "$XCRESULT" "/tmp/embr-coverage-$$.json" "$LOG"
echo "=== coverage gate passed ==="
