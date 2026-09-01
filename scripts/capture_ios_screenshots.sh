#!/usr/bin/env bash
#
# Embr App Store screenshots — iPhone and iPad.
#
# Uses the iOS app's gated screenshot flow: launching with
#   -EmbrScreenshotScene <scene>
# lands on a deterministic, PII-free demo scene (fictional debts in an
# in-memory store — the user's iCloud data is never read or written).
#
# Scenes:
#   01-dashboard   main debt list / portfolio overview (chart + summary card)
#   02-payoff      payoff projection chart (debt detail sheet)
#   03-addpayment  update-balance alert with the first debt selected
#   (iPad only)
#   01-dashboard   same dashboard layout in the wider iPad canvas
#
# Output:
#   screenshots/iphone-17-pro/NN-name.png  (1290×2796 native → ASC APP_IPHONE_67)
#   screenshots/ipad-pro-m5-11/NN-name.png (1488×2266 native → ASC APP_IPAD_PRO_3GEN_11)
#
# Framing + upload happen in the shared update-screenshots.sh pipeline
# (.local-screenshots.conf + docs/appstore-screenshots/*.monkr drive it).
#
# Usage: ./scripts/capture_ios_screenshots.sh

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT"

# shellcheck disable=SC1091
source "$PROJECT_ROOT/../../_shared/screenshots/capture-lib.sh"

BUNDLE_ID="com.blaineam.Embr"
# iPadOS prints the FOREGROUND app's own name in the status bar — name it so
# the OCR leak guard only rejects OTHER apps' names (Embr iPad legs were
# false-positiving on their own name).
export CAP_APP_NAME="Embr"
# Narrow the OCR leak-guard band (Kern precedent): the dashboard's top stats ("Lt:6") enter the default 6% strip.
export CAP_STATUSBAR_STRIP=0.03
SCHEME="Embr"
PROJECT="Embr.xcodeproj"
ROUTE_FLAG="EmbrScreenshotScene"

IPHONE_NAME="iPhone 17 Pro"
IPAD_NAME="iPad Pro 11-inch (M5)"
IPHONE_OUT="$PROJECT_ROOT/screenshots/iphone-17-pro"
IPAD_OUT="$PROJECT_ROOT/screenshots/ipad-pro-m5-11"

# ── Audio: mute for the capture window only, restore on exit ──────────────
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

# ── Build (shared for both simulators) ───────────────────────────────────
# EMBR_IPHONE_UDID / EMBR_IPAD_UDID override name resolution so captures can
# run on dedicated simulators (shared-name sims get dirtied by other apps'
# permission prompts when several automation jobs run at once).
IPHONE_UDID="${EMBR_IPHONE_UDID:-$(cap_resolve_udid "$IPHONE_NAME")}"
IPAD_UDID="${EMBR_IPAD_UDID:-$(cap_resolve_udid "$IPAD_NAME")}"

echo "==> Building $SCHEME for iOS Simulator…"
DERIVED="$PROJECT_ROOT/build/screenshots-ios-dd"
mkdir -p "$DERIVED"
if ! xcodebuild -project "$PROJECT" -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,id=$IPHONE_UDID" -configuration Debug \
    -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO build \
    >"$DERIVED/build.log" 2>&1; then
    echo "  build failed; tail of log:" >&2
    tail -40 "$DERIVED/build.log" >&2
    exit 1
fi
APP="$(find "$DERIVED/Build/Products/Debug-iphonesimulator" -maxdepth 1 -name "*.app" | head -1)"
[ -n "$APP" ] || { echo "  no .app produced" >&2; exit 1; }
echo "  → $APP"

mute_on

# ── iPhone 17 Pro ─────────────────────────────────────────────────────────
echo ""
echo "==> $IPHONE_NAME  (UDID: $IPHONE_UDID)"
rm -rf "$IPHONE_OUT"

cap_boot "$IPHONE_UDID"
cap_clean_statusbar "$IPHONE_UDID"

xcrun simctl terminate "$IPHONE_UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl uninstall "$IPHONE_UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl install "$IPHONE_UDID" "$APP"

# Warm-up launch in demo mode so KVS never loads user's real data.
xcrun simctl launch "$IPHONE_UDID" "$BUNDLE_ID" "-$ROUTE_FLAG" "dashboard" >/dev/null 2>&1 || true
sleep 8

iphone_launch() { cap_launch "$IPHONE_UDID" "$BUNDLE_ID" "$1" "$ROUTE_FLAG"; }
iphone_shot()   { cap_screenshot "$IPHONE_UDID" "$IPHONE_OUT/$1.png" 5; }

# 1. HERO: dashboard in dark mode (leads the set; the dashboard appears
#    ONLY here — no light duplicate of the same scene).
xcrun simctl ui "$IPHONE_UDID" appearance dark
iphone_launch dashboard; iphone_shot 01-hero-dark
xcrun simctl ui "$IPHONE_UDID" appearance light

# 2. Payoff: projection chart in debt detail sheet (light)
iphone_launch payoff; iphone_shot 02-payoff

# 3. Add payment: update-balance alert pre-opened (light)
iphone_launch addpayment; cap_screenshot "$IPHONE_UDID" "$IPHONE_OUT/03-addpayment.png" 4

# Localized hero captures (CAP_LOCALES=big8) → iphone-17-pro/<locale>/
if [ -n "$(cap_locales)" ]; then
  for LOCALE in $(cap_locales); do
    echo "  — locale $LOCALE"
    mkdir -p "$IPHONE_OUT/$LOCALE"
    export CAP_EXTRA_LAUNCH_ARGS="$(cap_locale_args "$LOCALE")"
    xcrun simctl ui "$IPHONE_UDID" appearance dark
    iphone_launch dashboard; cap_screenshot "$IPHONE_UDID" "$IPHONE_OUT/$LOCALE/01-hero-dark.png" 5
    xcrun simctl ui "$IPHONE_UDID" appearance light
    iphone_launch payoff;    cap_screenshot "$IPHONE_UDID" "$IPHONE_OUT/$LOCALE/02-payoff.png" 5
    iphone_launch addpayment; cap_screenshot "$IPHONE_UDID" "$IPHONE_OUT/$LOCALE/03-addpayment.png" 4
    unset CAP_EXTRA_LAUNCH_ARGS
  done
fi

cap_teardown "$IPHONE_UDID" "$BUNDLE_ID"

echo ""
echo "  Raw iPhone screenshots:"
ls -la "$IPHONE_OUT" 2>/dev/null || true

# ── iPad Pro 11-inch (M5) ─────────────────────────────────────────────────
echo ""
echo "==> $IPAD_NAME  (UDID: $IPAD_UDID)"
rm -rf "$IPAD_OUT"

cap_boot "$IPAD_UDID"
cap_clean_statusbar "$IPAD_UDID"

# Install the same .app (universal binary — iphonesimulator SDK covers iPad sim)
xcrun simctl terminate "$IPAD_UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl uninstall "$IPAD_UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl install "$IPAD_UDID" "$APP"

xcrun simctl launch "$IPAD_UDID" "$BUNDLE_ID" "-$ROUTE_FLAG" "dashboard" >/dev/null 2>&1 || true
sleep 8

ipad_launch() { cap_launch "$IPAD_UDID" "$BUNDLE_ID" "$1" "$ROUTE_FLAG"; }
ipad_shot()   { cap_screenshot "$IPAD_UDID" "$IPAD_OUT/$1.png" 5; }

# 1. HERO: dashboard in dark mode (leads the set; the dashboard appears
#    ONLY here — no light duplicate of the same scene).
xcrun simctl ui "$IPAD_UDID" appearance dark
ipad_launch dashboard; ipad_shot 01-hero-dark
xcrun simctl ui "$IPAD_UDID" appearance light

# 2. Payoff: projection chart in debt detail sheet (light)
ipad_launch payoff; ipad_shot 02-payoff

# 3. Add payment: update-balance alert pre-opened (light)
ipad_launch addpayment; cap_screenshot "$IPAD_UDID" "$IPAD_OUT/03-addpayment.png" 4

cap_teardown "$IPAD_UDID" "$BUNDLE_ID"

echo ""
echo "  Raw iPad screenshots:"
ls -la "$IPAD_OUT" 2>/dev/null || true

mute_off

echo ""
echo "==> Done."
echo "    iPhone: $IPHONE_OUT"
echo "    iPad:   $IPAD_OUT"
