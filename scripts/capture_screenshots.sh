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
# Localized sets: the watch app carries the shared string catalog, so each
# Big-8 locale gets the complete scene set in watch-46mm/<locale>/ (launch
# args + the simulator's system language). CAP_LOCALES defaults to big8;
# CAP_LOCALES=none captures English only. Watch sims can't pin the clock, so
# the time in each frame is live. A launch that never comes up captures a
# CLOCK FACE with exit 0 — every frame must be eyeballed before upload.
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
UDID="${EMBR_WATCH_UDID:-$(cap_resolve_udid "$WATCH")}"
echo "  UDID: $UDID"
[ "${CAP_LOCALES:-big8}" = "none" ] && CAP_LOCALES="" || CAP_LOCALES="${CAP_LOCALES:-big8}"
export CAP_LOCALES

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
LPROJS="$(find "$APP" -maxdepth 1 -name '*.lproj' | wc -l | tr -d ' ')"
echo "  watch bundle lproj dirs: $LPROJS"
[ "$LPROJS" -ge 8 ] || { echo "  watch bundle is not localized (catalog missing from the EmbrWatch target?)" >&2; exit 1; }

set_sim_language() {
    local loc="$1" lang region
    case "$loc" in
        en-US)   lang="en";      region="en_US" ;;
        zh-Hans) lang="zh-Hans"; region="zh_CN" ;;
        pt-BR)   lang="pt-BR";   region="pt_BR" ;;
        it)      lang="it";      region="it_IT" ;;
        ja)      lang="ja";      region="ja_JP" ;;
        ko)      lang="ko";      region="ko_KR" ;;
        *)       lang="${loc%%-*}"; region="${loc//-/_}" ;;
    esac
    xcrun simctl spawn "$UDID" defaults write -g AppleLanguages -array "$lang"
    xcrun simctl spawn "$UDID" defaults write -g AppleLocale -string "$region"
}

# Launch splash detector: watchOS shows the app icon on black (with a
# progress ring) until the first frame renders — on a loaded Mac for 10s+,
# long enough to look "stable". Real scenes light up far more pixels.
frame_is_splash() {
    python3 - "$1" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("L")
lit = sum(im.histogram()[41:]) / (im.width * im.height)
sys.exit(0 if lit < 0.03 else 1)   # splash ~0.01, dashboard ~0.09, payment ~0.38
PY
}

# Two consecutive identical, non-splash frames before keeping one (cold
# SwiftUI render, navigation push animation). Aborts rather than ship a
# splash or a clock face.
stable_shot() {
    local out="$1" settle="${2:-6}" prev="" cur="" i
    sleep "$settle"
    for i in $(seq 1 40); do
        local tmp="${TMPDIR:-/tmp}/.embr-wstable-$$-$i.png"
        xcrun simctl io "$UDID" screenshot "$tmp" >/dev/null 2>&1 || { sleep 1; continue; }
        if frame_is_splash "$tmp"; then rm -f "$tmp"; prev=""; sleep 2; continue; fi
        cur="$(md5 -q "$tmp")"; rm -f "$tmp"
        [ -n "$prev" ] && [ "$cur" = "$prev" ] && break
        prev="$cur"; sleep 1.5
    done
    if [ -z "$cur" ] || [ "$cur" != "$prev" ]; then
        echo "  ✗ $(basename "$out"): never reached a settled app frame" >&2
        return 1
    fi
    cap_screenshot "$UDID" "$out" 0
    if frame_is_splash "$out"; then echo "  ✗ $(basename "$out"): splash frame" >&2; return 1; fi
}

capture_set() {
    local out="$1"
    cap_launch "$UDID" "$WATCH_BUNDLE_ID" dashboard "$ROUTE_FLAG"; stable_shot "$out/01-dashboard.png" 8
    cap_launch "$UDID" "$WATCH_BUNDLE_ID" payment "$ROUTE_FLAG";   stable_shot "$out/02-payment.png" 6
}

rm -rf "$OUT_DIR"
mute_on
cap_boot "$UDID"
xcrun simctl terminate "$UDID" "$WATCH_BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl uninstall "$UDID" "$WATCH_BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl install "$UDID" "$APP"

# Warm-up WITH the screenshot flag so demo mode activates on the very first
# launch and the shared iCloud KVS never loads the user's real debt names.
xcrun simctl launch "$UDID" "$WATCH_BUNDLE_ID" "-$ROUTE_FLAG" "dashboard" >/dev/null 2>&1 || true
sleep 8

set_sim_language en-US
capture_set "$OUT_DIR"
for LOCALE in $(cap_locales); do
    echo "  — locale $LOCALE"
    set_sim_language "$LOCALE"
    export CAP_EXTRA_LAUNCH_ARGS="$(cap_locale_args "$LOCALE")"
    capture_set "$OUT_DIR/$LOCALE"
    unset CAP_EXTRA_LAUNCH_ARGS
done
set_sim_language en-US

cap_teardown "$UDID" "$WATCH_BUNDLE_ID"
mute_off

echo ""
echo "==> Done. Raw screenshots in: $OUT_DIR"
find "$OUT_DIR" -name '*.png' -not -path '*/framed/*' | sort
