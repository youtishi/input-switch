#!/bin/zsh
set -euo pipefail
ROOT="${0:A:h:h}"
OUTPUT="${1:?Usage: render-icon.sh output.icns [preview.png]}"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/input-switch-icon.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
/usr/bin/swift -module-cache-path "$WORK/cache" "$ROOT/Resources/AppIcon.swift" "$ROOT/Resources/AppIconArtwork.png" "$WORK/master.png"
for size in 16 32 128 256 512; do
  doubled=$((size * 2))
  /usr/bin/sips -z "$size" "$size" "$WORK/master.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  /usr/bin/sips -z "$doubled" "$doubled" "$WORK/master.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns "$ICONSET" -o "$OUTPUT"
if [[ $# -gt 1 ]]; then cp "$WORK/master.png" "$2"; fi
