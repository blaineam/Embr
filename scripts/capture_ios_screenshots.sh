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
# Localized sets: every Big-8 locale gets the COMPLETE scene set in
# <rawKey>/<locale>/ (a locale dir uploads as that locale's whole set). The
# app renders in the locale via -AppleLanguages/-AppleLocale launch args AND
# the simulator's system language is switched too, so anything drawn outside
# the app bundle follows. CAP_LOCALES defaults to big8 here; CAP_LOCALES=none
# captures English only. The iPad 12.9" set is re-framed from the 11" raws,
# so ipad-pro-129/ is refreshed from ipad-pro-m5-11/ at the end.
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
[ "${CAP_LOCALES:-big8}" = "none" ] && CAP_LOCALES="" || CAP_LOCALES="${CAP_LOCALES:-big8}"
export CAP_LOCALES
ONLY="${EMBR_ONLY:-}"   # "iphone" | "ipad" | empty = both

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

# System language of the whole simulator (not just the app's launch args).
set_sim_language() {
    local udid="$1" loc="$2" lang region
    case "$loc" in
        en-US)   lang="en";      region="en_US" ;;
        zh-Hans) lang="zh-Hans"; region="zh_CN" ;;
        pt-BR)   lang="pt-BR";   region="pt_BR" ;;
        it)      lang="it";      region="it_IT" ;;
        ja)      lang="ja";      region="ja_JP" ;;
        ko)      lang="ko";      region="ko_KR" ;;
        *)       lang="${loc%%-*}"; region="${loc//-/_}" ;;
    esac
    xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array "$lang"
    xcrun simctl spawn "$udid" defaults write -g AppleLocale -string "$region"
}

# Launch-screen detector: a frame that is almost one flat colour is the
# launch screen (or a blank window), which can sit still long enough under
# load to pass the identical-frames test.
frame_is_blank() {
    python3 - "$1" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("L").resize((200, 400))
h = im.histogram()
sys.exit(0 if max(h) / sum(h) > 0.97 else 1)
PY
}

# Wait until two consecutive non-blank frames are byte-identical (spinners,
# sheet and alert animations, chart draw-in), then take the verified capture.
stable_shot() {
    local udid="$1" out="$2" settle="${3:-3}" prev="" cur="" i
    sleep "$settle"
    for i in $(seq 1 30); do
        local tmp="${TMPDIR:-/tmp}/.embr-stable-$$-$i.png"
        xcrun simctl io "$udid" screenshot "$tmp" >/dev/null 2>&1 || { sleep 1; continue; }
        if frame_is_blank "$tmp"; then rm -f "$tmp"; prev=""; sleep 2; continue; fi
        cur="$(md5 -q "$tmp")"; rm -f "$tmp"
        [ -n "$prev" ] && [ "$cur" = "$prev" ] && break
        prev="$cur"; sleep 1.5
    done
    if [ -z "$cur" ] || [ "$cur" != "$prev" ]; then
        echo "  ✗ $(basename "$out"): never reached a settled app frame" >&2
        return 1
    fi
    cap_screenshot "$udid" "$out" 0
}

# capture_set UDID OUTDIR — the three scenes: dark hero, payoff, add payment.
capture_set() {
    local udid="$1" out="$2"
    xcrun simctl ui "$udid" appearance dark
    cap_launch "$udid" "$BUNDLE_ID" dashboard "$ROUTE_FLAG"; stable_shot "$udid" "$out/01-hero-dark.png" 5
    xcrun simctl ui "$udid" appearance light
    cap_launch "$udid" "$BUNDLE_ID" payoff "$ROUTE_FLAG"; stable_shot "$udid" "$out/02-payoff.png" 5
    cap_launch "$udid" "$BUNDLE_ID" addpayment "$ROUTE_FLAG"; stable_shot "$udid" "$out/03-addpayment.png" 4
}

# SpringBoard reads the system language only at startup, and iPadOS prints
# the weekday and date in the status bar — without a reboot every iPad frame
# said "Thu Sep 24" in English. Reboot, then restore light mode and the
# pinned status bar (neither survives it).
reboot_sim() {
    local udid="$1"
    xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
    xcrun simctl boot "$udid"
    xcrun simctl bootstatus "$udid" >/dev/null 2>&1 || true
    sleep 5
    xcrun simctl ui "$udid" appearance light
    cap_clean_statusbar "$udid"
}

# capture_device NAME UDID OUTDIR [REBOOT] — English base set + every
# locale's set. REBOOT=1 reboots per language (iPad: the status bar shows a
# localized date); the iPhone bar is just the pinned 9:41, so it skips that.
capture_device() {
    local name="$1" udid="$2" out="$3" reboot="${4:-0}"
    echo ""
    echo "==> $name  (UDID: $udid)"
    rm -rf "$out"
    cap_boot "$udid"
    xcrun simctl ui "$udid" appearance light
    cap_clean_statusbar "$udid"
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl uninstall "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl install "$udid" "$APP"
    # Warm-up launch in demo mode so KVS never loads user's real data.
    xcrun simctl launch "$udid" "$BUNDLE_ID" "-$ROUTE_FLAG" "dashboard" >/dev/null 2>&1 || true
    sleep 8

    set_sim_language "$udid" en-US
    [ "$reboot" = "1" ] && reboot_sim "$udid"
    capture_set "$udid" "$out"
    for LOCALE in $(cap_locales); do
        echo "  — locale $LOCALE"
        set_sim_language "$udid" "$LOCALE"
        [ "$reboot" = "1" ] && reboot_sim "$udid"
        export CAP_EXTRA_LAUNCH_ARGS="$(cap_locale_args "$LOCALE")"
        capture_set "$udid" "$out/$LOCALE"
        unset CAP_EXTRA_LAUNCH_ARGS
    done
    set_sim_language "$udid" en-US
    [ "$reboot" = "1" ] && reboot_sim "$udid"
    xcrun simctl ui "$udid" appearance light
    cap_teardown "$udid" "$BUNDLE_ID"
    echo "  Raw $name screenshots: $out"
}

mute_on
[ "$ONLY" = "ipad" ] || capture_device "$IPHONE_NAME" "$IPHONE_UDID" "$IPHONE_OUT"
if [ "$ONLY" != "iphone" ]; then
    capture_device "$IPAD_NAME" "$IPAD_UDID" "$IPAD_OUT" 1
    # 12.9" set = the same raws re-framed on a 2048x2732 canvas.
    IPAD129_OUT="$PROJECT_ROOT/screenshots/ipad-pro-129"
    rm -rf "$IPAD129_OUT"; mkdir -p "$IPAD129_OUT"
    ( cd "$IPAD_OUT" && find . -name '*.png' -not -path '*/framed/*' | while read -r f; do
        mkdir -p "$IPAD129_OUT/$(dirname "$f")"; cp "$f" "$IPAD129_OUT/$f"; done )
fi
mute_off

echo ""
echo "==> Done."
echo "    iPhone: $IPHONE_OUT"
echo "    iPad:   $IPAD_OUT (+ ipad-pro-129)"
