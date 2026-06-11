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
#   - Embr/Testing/ (TestingConfiguration: screenshot/demo-mode plumbing
#     that only executes under launch arguments)
#   - Embr/Intents/EmbrAppShortcuts.swift (declarative AppShortcuts phrase
#     list — no branching logic; Siri-exercised, not unit-testable)
#   - Shared/EmbrTheme.swift (Ember Glow widget palette/background — pure
#     SwiftUI view styling, same rationale as the other view bodies; the
#     deep-link logic in Shared/DeepLink.swift IS gated)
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
# lifted that file 39.5% → 80.2%). MIN sits ~2% under the measurement to
# absorb host-app-launch coverage noise in DebtTracker/managers.
MIN_COVERAGE="${MIN_COVERAGE:-75}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCHEME="Embr"
TEST_TARGET="EmbrTests"
DD="/tmp/embr-coverage-dd"
XCRESULT="/tmp/embr-coverage-$$.xcresult"

echo "=== Embr app-logic coverage gate (min ${MIN_COVERAGE}%) ==="

SIM_NAME="$(xcrun simctl list devices available 2>/dev/null \
    | grep -E '^\s+iPhone' | head -1 | sed -E 's/^ +//; s/ \([0-9A-F-]+\).*//')"
if [ -z "$SIM_NAME" ]; then
    echo "  no iOS simulator available → skipping coverage gate (exit 0)."
    exit 0
fi
echo "  simulator: $SIM_NAME"

rm -rf "$XCRESULT"
cd "$ROOT"
LOG="/tmp/embr-coverage-$$.log"
if ! xcodebuild test \
        -project "Embr.xcodeproj" \
        -scheme "$SCHEME" \
        -only-testing:"$TEST_TARGET" \
        -destination "platform=iOS Simulator,name=$SIM_NAME" \
        -enableCodeCoverage YES \
        -parallel-testing-enabled NO \
        -derivedDataPath "$DD" \
        -resultBundlePath "$XCRESULT" \
        CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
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
    "*/Embr/Testing/*",
    "*/Embr/Intents/EmbrAppShortcuts.swift",
    "*/Shared/EmbrTheme.swift",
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
