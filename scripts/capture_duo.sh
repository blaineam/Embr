#!/usr/bin/env bash
#
# Captures Embr on the iPhone Duo: the COVER panel (1398x2034) and the INNER panel
# (2853x2007 landscape when unfolded) — App Store slot APP_IPHONE_DUO.
#
# Mirrors the iPhone leg of scripts/capture_ios_screenshots.sh (same three scenes, same gated
# PII-free demo mode: -EmbrScreenshotScene <scene>, per-scene dark/light appearance). Each scene
# is shot ONCE, on the panel DUO_PLAN in .local-screenshots.conf assigns it (opened = inner,
# folded = cover).
#
# PRECONDITION: two booted iPhone Duo simulators, one folded (cover live) and one unfolded
# (inner live). A fresh boot always comes up folded and the fold cannot be scripted, so unfold
# one in Xcode's device hub once; this script never boots, reboots or shuts a Duo sim down
# (that would drop the posture). See _shared/screenshots/capture-lib.sh (cap_duo_*).
#
# Differences from the iPhone rig: no system-language switch (set_sim_language needs a reboot,
# which would drop the unfolded posture) — localized sets use launch arguments only.
#
# Output: screenshots/iphone-duo-cover/ and screenshots/iphone-duo-inner/
#         (+ <locale>/ subdirs when CAP_LOCALES is set).
# Env:    CAP_SKIP_CLEAN=1   keep existing frames (e.g. to add one locale without wiping others)
# Usage:  ./scripts/capture_duo.sh
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT"

# Walk up to the Apps root (the fixed depth breaks inside a git worktree).
_d="$PROJECT_ROOT"
while [ "$_d" != "/" ]; do
    [ -d "$_d/_shared/screenshots" ] && break
    _d="$(dirname "$_d")"
done
# shellcheck disable=SC1091
source "$_d/_shared/screenshots/capture-lib.sh"

BUNDLE_ID="com.blaineam.Embr"
ROUTE_FLAG="EmbrScreenshotScene"
export CAP_APP_NAME="Embr"
export CAP_STATUSBAR_STRIP=0.03   # same narrow OCR leak band as the iPhone rig (dashboard stats)
OUT_DIR="$PROJECT_ROOT/screenshots"

# scene|file|appearance|settle — identical to capture_set in capture_ios_screenshots.sh
SCENES=(
  "dashboard|01-hero-dark.png|dark|6"
  "payoff|02-payoff.png|light|6"
  "addpayment|03-addpayment.png|light|5"
)

# The plan (DUO_PLAN=(01:inner 02:cover ...)) lives in .local-screenshots.conf.
# shellcheck disable=SC1091
source "$PROJECT_ROOT/.local-screenshots.conf"
plan_posture() { local e; for e in "${DUO_PLAN[@]}"; do [ "${e%%:*}" = "$1" ] && { echo "${e##*:}"; return; }; done; }

# Silence the Mac for the capture window only, restore on exit (as the iPhone rig does).
SAVED_MUTED=""
mute_off() {
    [ -z "$SAVED_MUTED" ] && return 0
    osascript -e "set volume output muted $SAVED_MUTED" || true
    SAVED_MUTED=""
}
trap mute_off EXIT
SAVED_MUTED="$(osascript -e 'output muted of (get volume settings)')"
osascript -e 'set volume output muted true'

# Scheme "Embr" embeds a watch app: a forced -sdk iphonesimulator collides, so pass none.
cap_duo_prepare "Embr.xcodeproj" "Embr" "$BUNDLE_ID" \
    "$HOME/Library/Developer/Xcode/DerivedData/embr-shots-duo" none

if [ -z "${CAP_SKIP_CLEAN:-}" ]; then
    for POSTURE in cover inner; do rm -rf "${OUT_DIR:?}/iphone-duo-$POSTURE"; done
fi
for POSTURE in cover inner; do mkdir -p "$OUT_DIR/iphone-duo-$POSTURE"; done

# Warm-up launch in demo mode on each panel so the app never loads the user's real (iCloud KVS) data.
for POSTURE in cover inner; do
    U="$(cap_duo_udid "$POSTURE")"
    xcrun simctl terminate "$U" "$BUNDLE_ID" >/dev/null 2>&1 || true
    xcrun simctl launch "$U" "$BUNDLE_ID" "-$ROUTE_FLAG" dashboard >/dev/null 2>&1 || true
    sleep 8
    xcrun simctl terminate "$U" "$BUNDLE_ID" >/dev/null 2>&1 || true
done

capture_locale() {  # capture_locale <locale or "" for the English base>
    local locale="$1" entry sc rest file appr settle nn posture udid dir
    local largs=()
    # shellcheck disable=SC2207
    [ -n "$locale" ] && largs=($(cap_locale_args "$locale"))
    echo "  — ${locale:-en-US}"
    for entry in "${SCENES[@]}"; do
        sc="${entry%%|*}"; rest="${entry#*|}"; file="${rest%%|*}"; rest="${rest#*|}"
        appr="${rest%%|*}"; settle="${rest#*|}"
        nn="${file%%-*}"; posture="$(plan_posture "$nn")"
        [ -n "$posture" ] || { echo "  ✗ $file is not in DUO_PLAN" >&2; return 1; }
        udid="$(cap_duo_udid "$posture")"
        dir="$OUT_DIR/iphone-duo-$posture"; [ -n "$locale" ] && dir="$dir/$locale"; mkdir -p "$dir"
        xcrun simctl ui "$udid" appearance "$appr" >/dev/null 2>&1 || true
        cap_terminate_foreign "$udid" "$BUNDLE_ID"
        xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
        sleep 0.6
        xcrun simctl launch "$udid" "$BUNDLE_ID" "-$ROUTE_FLAG" "$sc" ${largs[@]+"${largs[@]}"} >/dev/null
        cap_duo_shot "$posture" "$dir/$file" "$settle"
        echo "  iphone-duo-$posture/${locale:+$locale/}$file ($appr)"
    done
}

capture_locale ""
# Localized sets (CAP_LOCALES=big8 or a space list): launch arguments only — a system-language
# change needs a reboot, which would drop the unfolded posture.
for LOCALE in $(cap_locales); do capture_locale "$LOCALE"; done

for POSTURE in cover inner; do
    U="$(cap_duo_udid "$POSTURE")"
    xcrun simctl ui "$U" appearance light >/dev/null 2>&1 || true
    xcrun simctl terminate "$U" "$BUNDLE_ID" >/dev/null 2>&1 || true
done
echo "✓ Duo captures: $OUT_DIR/iphone-duo-{cover,inner}"
