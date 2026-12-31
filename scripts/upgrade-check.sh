#!/usr/bin/env bash
# The last release writes three debts; this checkout, installed over it, must show all three.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OLD_REF=4a2c36184f03c52d241401a25199e4d344bf57bd   # 1.5.2 (14). Move this up after each release.

cd "$ROOT"
git cat-file -e "$OLD_REF^{commit}" 2>/dev/null || git fetch -q --depth 1 origin "$OLD_REF"
TMP="$(mktemp -d)"; SIM=""
trap '[ -n "$SIM" ] && { xcrun simctl shutdown "$SIM" 2>/dev/null || true; xcrun simctl delete "$SIM" || true; }; rm -rf "$TMP"' EXIT
mkdir "$TMP/old" "$TMP/new"
git archive "$OLD_REF" | tar -x -C "$TMP/old"
git archive HEAD | tar -x -C "$TMP/new"

cat > "$TMP/check.swift" <<'SWIFT'

/// Added for the upgrade check only (scripts/upgrade-check.sh).
final class UpgradeCheckTests: XCTestCase {
    private let names = ["Upgrade One", "Upgrade Two", "Upgrade Three"]
    func testWrite() {
        continueAfterFailure = false
        let app = XCUIApplication(); app.launch()
        let dashboard = DashboardPage(app), form = DebtFormPage(app)
        for name in names {
            XCTAssertTrue(dashboard.addButton.waitForExistence(timeout: 60))
            dashboard.addButton.tap()
            XCTAssertTrue(form.waitUntilShown())
            form.fill(name: name, balance: "20000", starting: "20000", payment: "300")
            form.save()
            XCTAssertTrue(find(dashboard.card(named: name), in: app), name)
            for _ in 0..<6 where !dashboard.addButton.isHittable { app.swipeDown() }
        }
        sleep(5)
    }
    /// A card can be below or above what's on screen.
    private func find(_ card: XCUIElement, in app: XCUIApplication) -> Bool {
        if card.waitForExistence(timeout: 10) { return true }
        for _ in 0..<4 { app.swipeUp(); if card.waitForExistence(timeout: 4) { return true } }
        for _ in 0..<8 { app.swipeDown(); if card.waitForExistence(timeout: 4) { return true } }
        return false
    }
    func testRead() {
        continueAfterFailure = false
        let app = XCUIApplication(); app.launch()
        let dashboard = DashboardPage(app)
        for name in names {
            let card = dashboard.card(named: name)
            XCTAssertTrue(find(card, in: app), name)
            XCTAssertEqual(dashboard.balance(of: card).label, "Balance $20,000.00")
        }
    }
}
SWIFT
for side in old new; do cat "$TMP/check.swift" >> "$TMP/$side/EmbrUITests/Flows/AddDebtFlowTests.swift"; done

# The first of these that the newest iOS runs. A runtime made for one model only is in the list too, and simctl
# may explain its choice before the new id, so take a runtime that names the model, and only the id.
for type in iPhone-17-Pro iPhone-18-Pro; do
    type="com.apple.CoreSimulator.SimDeviceType.$type"
    RUNTIME="$(xcrun simctl list runtimes available -j | python3 -I -c 'import json,sys
r=[x for x in json.load(sys.stdin)["runtimes"] if x["platform"]=="iOS" and any(d["identifier"]==sys.argv[1] for d in x.get("supportedDeviceTypes",[]))]
print(max(r,key=lambda x:[int(n) for n in x["version"].split(".")])["identifier"] if r else "")' "$type")"
    [ -n "$RUNTIME" ] || continue
    SIM="$(xcrun simctl create 'Embr Upgrade iPhone' "$type" "$RUNTIME" | grep -Eo '[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}' | tail -1)" && break
done
[ -n "$SIM" ] || { echo "no iPhone simulator could be created"; exit 1; }
xcrun simctl bootstatus "$SIM" -b >/dev/null   # a new simulator settles while Xcode builds; before that, launching the app timed out

if [ "${SOREN_ADHOC_SIGN:-0}" = 1 ]; then
    SIGN=(CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=YES)
else
    SIGN=(DEVELOPMENT_TEAM=8ZVSPZYSVF CODE_SIGN_STYLE=Automatic)
fi
run() { # side, test
    (cd "$TMP/$1" && xcodebuild test -project Embr.xcodeproj -scheme Embr -destination "platform=iOS Simulator,id=$SIM" \
        -only-testing:"EmbrUITests/UpgradeCheckTests/$2" -parallel-testing-enabled NO -derivedDataPath "$TMP/dd-$1" "${SIGN[@]}" > "$TMP/$1.log" 2>&1) \
        || { grep -E 'error:|failed' "$TMP/$1.log" | head -30; tail -5 "$TMP/$1.log"; return 1; }
}
run old testWrite
echo "the last release saved its debts"
run new testRead
echo "this build shows all of them"
