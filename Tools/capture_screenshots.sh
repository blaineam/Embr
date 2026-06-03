#!/usr/bin/env bash
#
# Captures App Store screenshots for Embr from iPhone 17 Pro Max and iPad
# Pro 13-inch simulators. Drives the app via its gated screenshot mode
# (`-EmbrScreenshotMode`) so it runs on in-memory demo debts — no real
# financial data, iCloud, or persisted state.
#
# Shared boilerplate lives in Apps/_shared/screenshots/capture-lib.sh.
#
# Usage: ./Tools/capture_screenshots.sh

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT"

# Locate Apps/_shared by ascending (robust to repo nesting depth).
SHARED=""
d="$PROJECT_ROOT"
while [ "$d" != "/" ]; do
    if [ -d "$d/_shared/screenshots" ]; then SHARED="$d/_shared"; break; fi
    d="$(dirname "$d")"
done
[ -n "$SHARED" ] || { echo "could not locate _shared" >&2; exit 1; }
# shellcheck disable=SC1091
source "$SHARED/screenshots/capture-lib.sh"

BUNDLE_ID="com.blaineam.Embr"
SCHEME="Embr"
PROJECT="Embr.xcodeproj"

DEVICES=(
    "iPhone 17 Pro Max:iphone-6.9"
    "iPad Pro 13-inch (M4):ipad-13"
)

OUT_DIR="$PROJECT_ROOT/screenshots"

# Scenes: "<output-name>:<EmbrScreenshotScene value>"
SCENES=(
    "01-plan:plan"
)

embr_launch() {
    local udid="$1" scene="$2"
    xcrun simctl terminate "$udid" "$BUNDLE_ID" >/dev/null 2>&1 || true
    sleep 0.4
    xcrun simctl launch "$udid" "$BUNDLE_ID" -EmbrScreenshotMode 1 -EmbrScreenshotScene "$scene" >/dev/null
}

for entry in "${DEVICES[@]}"; do
    DEVICE_NAME="${entry%%:*}"
    OUTPUT_KEY="${entry##*:}"
    DEVICE_OUT="$OUT_DIR/$OUTPUT_KEY"
    rm -rf "$DEVICE_OUT"

    echo ""
    echo "==> $DEVICE_NAME"
    UDID="$(cap_resolve_udid "$DEVICE_NAME")"
    echo "  UDID: $UDID"
    cap_boot "$UDID"
    cap_clean_statusbar "$UDID"

    echo "  Building…"
    cap_build_install "$UDID" "$PROJECT" "$SCHEME" "$BUNDLE_ID" \
        "$PROJECT_ROOT/.build-screenshots-$OUTPUT_KEY"

    for sc in "${SCENES[@]}"; do
        name="${sc%%:*}"; scene="${sc##*:}"
        embr_launch "$UDID" "$scene"
        cap_screenshot "$UDID" "$DEVICE_OUT/$name.png" 4.0
    done

    cap_teardown "$UDID" "$BUNDLE_ID"
done

echo ""
echo "==> Done. Raw screenshots in: $OUT_DIR"
ls -la "$OUT_DIR"/*/* 2>/dev/null || true
