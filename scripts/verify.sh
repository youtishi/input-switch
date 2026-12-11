#!/bin/zsh
set -euo pipefail
ROOT="${0:A:h:h}"
APP="${1:-$ROOT/dist/Input Switch.app}"
BIN="$APP/Contents/MacOS/InputSwitch"
codesign --verify --deep --strict --verbose=2 "$APP"
plutil -lint "$APP/Contents/Info.plist"
ARCHS="$(lipo -archs "$BIN")"
[[ "$ARCHS" == *arm64* && "$ARCHS" == *x86_64* ]]
for arch in arm64 x86_64; do xcrun vtool -arch "$arch" -show-build "$BIN" | grep -q 'minos 13.0'; done
cmp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE"
cmp "$ROOT/NOTICE" "$APP/Contents/Resources/NOTICE"
! otool -L "$BIN" | grep -E 'Sparkle.framework|Network.framework|Carbon.framework'
! test -f "$APP/Contents/Resources/KeyboardBinding.json"
ICON_CHECK="$(mktemp -d "${TMPDIR:-/tmp}/input-switch-icon-check.XXXXXX")"
trap 'rm -rf "$ICON_CHECK"' EXIT
/usr/bin/iconutil -c iconset "$APP/Contents/Resources/AppIcon.icns" -o "$ICON_CHECK/AppIcon.iconset"
test -f "$ICON_CHECK/AppIcon.iconset/icon_16x16.png"
test -f "$ICON_CHECK/AppIcon.iconset/icon_512x512@2x.png"
/usr/bin/python3 - "$APP/Contents/Info.plist" "$ROOT/Resources/Info.plist" <<'PY'
import plistlib, sys
with open(sys.argv[1], 'rb') as f: p = plistlib.load(f)
assert p['CFBundleIdentifier'] == 'top.nibbin.InputSwitch'
with open(sys.argv[2], 'rb') as f: source = plistlib.load(f)
for key in ['CFBundleShortVersionString', 'CFBundleVersion']:
    assert p[key] == source[key]
assert p['LSUIElement'] is True
assert p['CFBundleIconFile'] == 'AppIcon'
for key in ['NSBonjourServices', 'NSLocalNetworkUsageDescription', 'NSInputMonitoringUsageDescription', 'NSAppleEventsUsageDescription', 'SUFeedURL']:
    assert key not in p
PY
echo "Static verification passed (app not launched)."
