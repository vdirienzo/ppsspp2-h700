#!/usr/bin/env bash
# Deploy the PPSSPP 2.0 libretro core to a KNULLI / Anbernic H700 console.
#
# Usage:
#   export DEVICE=<CONSOLE_IP>
#   ./scripts/install.sh
#
# Optional:
#   CORE=/path/to/ppsspp_libretro.so
#   ASSETS=/path/to/ppsspp/assets
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEVICE="${DEVICE:-}"
STAGE="$ROOT/.tmp/install"
SSH=(ssh -o ConnectTimeout=10)

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

[ -n "$DEVICE" ] || die "export DEVICE=root@<console-ip>"
command -v ssh >/dev/null || die "missing ssh"
command -v tar >/dev/null || die "missing tar"
command -v file >/dev/null || die "missing file"
command -v strings >/dev/null || die "missing strings"

CORE="${CORE:-$ROOT/dist/ppsspp_libretro.so}"
if [ ! -f "$CORE" ]; then
  CORE="$ROOT/.src/ppsspp-2.0/libretro/ppsspp_libretro.so"
fi
[ -f "$CORE" ] || die "core not found; run ./scripts/build.sh first"

if [ -z "${ASSETS:-}" ]; then
  if [ -d "$ROOT/assets" ]; then
    ASSETS="$ROOT/assets"
  elif [ -d "$ROOT/.src/ppsspp-2.0/assets" ]; then
    ASSETS="$ROOT/.src/ppsspp-2.0/assets"
  fi
fi
[ -n "${ASSETS:-}" ] || die "assets not found; run ./scripts/build.sh first"
[ -f "$ASSETS/compat.ini" ] || die "invalid assets dir (compat.ini missing): $ASSETS"

log "Checking artifact"
file "$CORE" | grep 'ARM aarch64' >/dev/null || die "not an aarch64 ELF: $(file "$CORE")"
strings -a "$CORE" | grep -x 'v2\.0' >/dev/null || die "core does not report v2.0"
CORE_MD5=$(md5sum "$CORE" | awk '{print $1}')
log "Core md5: $CORE_MD5"

log "Checking SSH to $DEVICE"
"${SSH[@]}" "$DEVICE" 'echo ok' >/dev/null || die "cannot SSH to $DEVICE"

log "Staging payload"
rm -rf "$STAGE"
mkdir -p "$STAGE/assets"
cp -f "$CORE" "$STAGE/ppsspp_libretro.so"
cp -R "$ASSETS/." "$STAGE/assets/"
cp -f "$ROOT/config/core-options.cfg" "$STAGE/core-options.cfg"
cp -f "$ROOT/config/tools-entry.sh" "$STAGE/tools-entry.sh"
cp -f "$ROOT/config/gamelist.xml" "$STAGE/gamelist.xml"
cp -f "$ROOT/scripts/install-remote.sh" "$STAGE/install-remote.sh"
cp -f "$ROOT/scripts/playlist.py" "$STAGE/playlist.py"
cp -f "$ROOT/scripts/covers.py" "$STAGE/covers.py"
cp -f "$ROOT/scripts/make-icon.sh" "$STAGE/make-icon.sh"
printf '%s\n' "$CORE_MD5" > "$STAGE/CORE_MD5"

log "Uploading to /tmp/ppsspp2-install"
"${SSH[@]}" "$DEVICE" 'rm -rf /tmp/ppsspp2-install && mkdir -p /tmp/ppsspp2-install'
tar -C "$STAGE" -cf - . | "${SSH[@]}" "$DEVICE" 'tar -C /tmp/ppsspp2-install -xf -'

log "Running installer on the console"
"${SSH[@]}" "$DEVICE" 'bash /tmp/ppsspp2-install/install-remote.sh'

log "Done. Open Tools -> PPSSPP 2.0 (prueba) on the console."
