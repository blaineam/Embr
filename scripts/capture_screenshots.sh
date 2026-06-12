#!/usr/bin/env bash
#
# Embr App Store screenshots — Apple Watch.
#
# Uses the watch app's gated screenshot flow: launching with
#   -EmbrScreenshotScene <dashboard|payment>
# lands on a deterministic, PII-free demo scene (fictional debts in an
# in-memory store — the user's iCloud data is never read or written).
#
# Scenes:
#   01-dashboard  payoff progress rings (total + per-debt)
#   02-payment    log-a-payment crown amount screen
#
# Output: screenshots/watch-46mm/NN-name.png at the watch sim's native
# 416x496 — exactly the ASC APP_WATCH_SERIES_10 size. Framing + upload happen
# in the shared update-screenshots.sh pipeline (.local-screenshots.conf +
# docs/appstore-screenshots/Embr-watch.monkr drive it).
#
# Usage: ./scripts/capture_screenshots.sh

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT"

# shellcheck disable=SC1091
source "$PROJECT_ROOT/../../_shared/screenshots/capture-lib.sh"

WATCH_BUNDLE_ID="com.blaineam.Embr.watchkitapp"
SCHEME="EmbrWatch"
PROJECT="Embr.xcodeproj"
ROUTE_FLAG="EmbrScreenshotScene"
WATCH="Apple Watch Series 11 (46mm)"
OUT_DIR="$PROJECT_ROOT/screenshots/watch-46mm"

# ── Audio: simulators play app audio out loud. Mute the Mac for the capture
#    window only (the build stays unmuted) and restore the exact previous
#    mute state afterwards — including on abnormal exit (trap).
SAVED_MUTED=""
MUTE_STARTED_AT=0
mute_on() {
    [ -n "$SAVED_MUTED" ] && return 0
    SAVED_MUTED="$(osascript -e 'output muted of (get volume settings)')"
    osascript -e 'set volume output muted true'
    MUTE_STARTED_AT=$(date +%s)
}
mute_off() {
    [ -z "$SAVED_MUTED" ] && return 0
    osascript -e "set volume output muted $SAVED_MUTED" || true
    echo "  (muted window: $(( $(date +%s) - MUTE_STARTED_AT ))s)"
    SAVED_MUTED=""
}
trap mute_off EXIT

echo "==> $WATCH"
UDID="$(cap_resolve_udid "$WATCH")"
echo "  UDID: $UDID"

echo "  Building…"
DERIVED="$PROJECT_ROOT/build/screenshots-dd"
mkdir -p "$DERIVED"
if ! xcodebuild -project "$PROJECT" -scheme "$SCHEME" \
    -destination "platform=watchOS Simulator,id=$UDID" -configuration Debug \
    -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO build \
    >"$DERIVED/build.log" 2>&1; then
    echo "  build failed; tail of log:" >&2
    tail -40 "$DERIVED/build.log" >&2
    exit 1
fi
APP="$(find "$DERIVED/Build/Products/Debug-watchsimulator" -maxdepth 1 -name "*.app" | head -1)"
[ -n "$APP" ] || { echo "  no watch .app produced" >&2; exit 1; }

rm -rf "$OUT_DIR"
mute_on
cap_boot "$UDID"
xcrun simctl terminate "$UDID" "$WATCH_BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl uninstall "$UDID" "$WATCH_BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl install "$UDID" "$APP"

launch() { cap_launch "$UDID" "$WATCH_BUNDLE_ID" "$1" "$ROUTE_FLAG"; }
# watchOS UI takes longer to settle than iOS — use 8s for first launch (cold
# SwiftUI render + iCloud KVS suppressed) and 6s for subsequent scenes.
shot()   { cap_screenshot "$UDID" "$OUT_DIR/$1.png" 8; }

# Warm-up WITH the screenshot flag so demo mode activates on the very first
# launch and the shared iCloud KVS never loads the user's real debt names.
xcrun simctl launch "$UDID" "$WATCH_BUNDLE_ID" "-$ROUTE_FLAG" "dashboard" >/dev/null 2>&1 || true
sleep 8

# 1. Dashboard: total payoff ring + per-debt rings (demo debts)
launch dashboard; shot 01-dashboard

# 2. Log payment: crown-driven amount entry for the first demo debt
launch payment;   cap_screenshot "$UDID" "$OUT_DIR/02-payment.png" 6

cap_teardown "$UDID" "$WATCH_BUNDLE_ID"
mute_off

echo ""
echo "==> Done. Raw screenshots in: $OUT_DIR"
ls -la "$OUT_DIR" 2>/dev/null || true
