#!/usr/bin/env bash
# Cross-build the PPSSPP v2.0 libretro core for Anbernic H700 (aarch64, KNULLI).
#
# Host: x86_64 Linux, no sudo needed. Requires: git make tar xz curl file
#       readelf strings python3. A reachable console is needed once to copy the
#       Mali GPU libs (they are proprietary and are not redistributed).
#
# Usage:
#   export DEVICE=<CONSOLE_IP>   # or root@knulli.local
#   ./scripts/build.sh
#   JOBS=8 ./scripts/build.sh --clean
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEVICE="${DEVICE:-}"
JOBS="${JOBS:-8}"
CLEAN=0
[ "${1:-}" = "--clean" ] && CLEAN=1

TC_VERSION="aarch64--glibc--stable-2024.05-1"
TC_URL="https://toolchains.bootlin.com/downloads/releases/toolchains/aarch64/tarballs/${TC_VERSION}.tar.xz"
TC_DIR="$ROOT/.toolchain/$TC_VERSION"
TC_CC="$TC_DIR/bin/aarch64-buildroot-linux-gnu-gcc"
TC_CXX="$TC_DIR/bin/aarch64-buildroot-linux-gnu-g++"
TC_AR="$TC_DIR/bin/aarch64-buildroot-linux-gnu-ar"
TC_SYSROOT="$TC_DIR/aarch64-buildroot-linux-gnu/sysroot"

SRC="$ROOT/.src/ppsspp-2.0"
SYSROOT="$ROOT/.sysroot"
DIST="$ROOT/dist"
CORE="$SRC/libretro/ppsspp_libretro.so"

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "missing host tool: $1"; }

for t in git make tar xz curl file readelf strings python3; do need "$t"; done
mkdir -p "$ROOT/.toolchain" "$ROOT/.bin" "$SYSROOT/usr/include" "$SYSROOT/usr/lib" "$DIST"

log "Toolchain: $TC_VERSION"
if [ ! -x "$TC_CC" ]; then
  log "Downloading Bootlin toolchain (~400 MB)..."
  curl -fL "$TC_URL" -o "$ROOT/.toolchain/$TC_VERSION.tar.xz"
  tar -C "$ROOT/.toolchain" -xf "$ROOT/.toolchain/$TC_VERSION.tar.xz"
fi
[ -x "$TC_CC" ] || die "toolchain compiler not found: $TC_CC"
[ -d "$TC_SYSROOT" ] || die "toolchain sysroot not found: $TC_SYSROOT"

log "PPSSPP v2.0 source"
if [ ! -d "$SRC/.git" ]; then
  git clone --branch v2.0 --depth 1 https://github.com/hrydgard/ppsspp.git "$SRC"
fi
git -C "$SRC" submodule update --init --depth 1 --recursive
[ -f "$SRC/libretro/Makefile" ] || die "libretro/Makefile missing"
[ -f "$SRC/assets/compat.ini" ] || die "PPSSPP assets missing"

log "Khronos EGL/GLES headers"
fetch() { curl -fsSL "$1" -o "$2"; }
mkdir -p "$SYSROOT/usr/include/EGL" "$SYSROOT/usr/include/GLES2" "$SYSROOT/usr/include/KHR"
EGL_API="https://raw.githubusercontent.com/KhronosGroup/EGL-Registry/main/api"
GLES_API="https://raw.githubusercontent.com/KhronosGroup/OpenGL-Registry/main/api"
fetch "$EGL_API/EGL/egl.h"        "$SYSROOT/usr/include/EGL/egl.h"
fetch "$EGL_API/EGL/eglext.h"     "$SYSROOT/usr/include/EGL/eglext.h"
fetch "$EGL_API/EGL/eglplatform.h" "$SYSROOT/usr/include/EGL/eglplatform.h"
fetch "$EGL_API/KHR/khrplatform.h" "$SYSROOT/usr/include/KHR/khrplatform.h"
fetch "$GLES_API/GLES2/gl2.h"     "$SYSROOT/usr/include/GLES2/gl2.h"
fetch "$GLES_API/GLES2/gl2ext.h"  "$SYSROOT/usr/include/GLES2/gl2ext.h"
fetch "$GLES_API/GLES2/gl2platform.h" "$SYSROOT/usr/include/GLES2/gl2platform.h"

log "Mali GPU libs"
if [ ! -f "$SYSROOT/usr/lib/libmali.so.0" ]; then
  [ -n "$DEVICE" ] || die "export DEVICE=root@<console-ip> so the Mali libs can be copied"
  log "Copying EGL/GLES/Mali from $DEVICE (read-only)"
  ssh "$DEVICE" 'tar -C /usr/lib64 -cf - libEGL.so.1 libGLESv2.so.2 libmali.so.0' \
    | tar -C "$SYSROOT/usr/lib" -xf -
  [ -f "$SYSROOT/usr/lib/libmali.so.0" ] || die "could not copy libmali.so.0"
  ln -sf libmali.so.0 "$SYSROOT/usr/lib/libEGL.so"
  ln -sf libmali.so.0 "$SYSROOT/usr/lib/libGLESv2.so"
fi
[ -f "$SYSROOT/usr/lib/libEGL.so" ] || ln -sf libmali.so.0 "$SYSROOT/usr/lib/libEGL.so"
[ -f "$SYSROOT/usr/lib/libGLESv2.so" ] || ln -sf libmali.so.0 "$SYSROOT/usr/lib/libGLESv2.so"

log "Compiler wrappers (disable X11 Vulkan surface code)"
cat > "$ROOT/.bin/a64-cc" <<EOF
#!/bin/sh
exec "$TC_CC" --sysroot="$TC_SYSROOT" -I"$SYSROOT/usr/include" -mcpu=cortex-a53 "\$@" -UVK_USE_PLATFORM_XLIB_KHR
EOF
cat > "$ROOT/.bin/a64-cxx" <<EOF
#!/bin/sh
exec "$TC_CXX" --sysroot="$TC_SYSROOT" -I"$SYSROOT/usr/include" -mcpu=cortex-a53 "\$@" -UVK_USE_PLATFORM_XLIB_KHR
EOF
chmod +x "$ROOT/.bin/a64-cc" "$ROOT/.bin/a64-cxx"

cd "$SRC/libretro"
if [ "$CLEAN" = 1 ]; then
  log "Cleaning previous objects"
  make -f Makefile clean || true
fi

log "Building (platform=unix-arm64-gles TARGET_ARCH=arm64, -j$JOBS)"
export LDFLAGS="-L$SYSROOT/usr/lib -Wl,-rpath-link,$SYSROOT/usr/lib"
make -f Makefile platform=unix-arm64-gles TARGET_ARCH=arm64 -j"$JOBS" \
  CC="$ROOT/.bin/a64-cc" CXX="$ROOT/.bin/a64-cxx" AR="$TC_AR"

log "Verifying artifact"
[ -f "$CORE" ] || die "build did not produce $CORE"
file "$CORE" | grep 'ARM aarch64' >/dev/null || die "not an aarch64 ELF: $(file "$CORE")"
readelf -d "$CORE" | grep 'libmali.so.0' >/dev/null || die "libmali.so.0 is not in NEEDED"
strings -a "$CORE" | grep -x 'v2\.0' >/dev/null || die "core does not report v2.0"
cp -f "$CORE" "$DIST/ppsspp_libretro.so"
log "Core:   $DIST/ppsspp_libretro.so"
log "Assets: $SRC/assets"
md5sum "$DIST/ppsspp_libretro.so"
