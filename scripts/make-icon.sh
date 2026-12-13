#!/bin/bash
# Build the 320x200 Emulators icon from the PPSSPP logo already on the console.
set -euo pipefail

EMULATORS="${EMULATORS:-/userdata/roms/emulators}"
NAME="${NAME:-PPSSPP 2.0}"
OUT="$EMULATORS/images"
SRC="/userdata/roms/emulators/images/ppsspp-logo.png"
[ -f "$SRC" ] || SRC="/usr/share/ppsspp/PPSSPP/logo.png"
[ -f "$SRC" ] || SRC="/usr/share/ppsspp/PPSSPP/icon_regular_72.png"

mkdir -p "$OUT"

if [ ! -f "$SRC" ]; then
  echo "icon: logo not found, skipping (optional)"
  exit 0
fi

if command -v ffmpeg >/dev/null 2>&1; then
  ffmpeg -y -loglevel error \
    -f lavfi -i color=c=0x14283c:s=320x200 \
    -i "$SRC" \
    -filter_complex "[1:v]scale=280:-1[logo];[0:v][logo]overlay=(W-w)/2:(H-h)/2" \
    -frames:v 1 "$OUT/$NAME-image.png"
else
  cp -f "$SRC" "$OUT/$NAME-image.png"
fi

cp -f "$OUT/$NAME-image.png" "$OUT/$NAME-thumb.png"
cp -f "$SRC" "$OUT/$NAME-marquee.png"
echo "icon: $OUT/$NAME-image.png"
