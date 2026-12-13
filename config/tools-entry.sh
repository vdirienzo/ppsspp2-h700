#!/bin/bash
# PPSSPP 2.0 (libretro) launcher for KNULLI / Anbernic H700.
# - Uses a temporary copy of retroarch.cfg so RetroArch cannot rewrite the
#   canonical isolated config.
# - The Mali GPU often stays at 240 MHz with simple_ondemand; force it to
#   696 MHz for the session and restore the original min_freq on exit.

CORE=/userdata/system/tools/ppsspp2/cores/ppsspp_libretro.so
CONF=/userdata/system/tools/ppsspp2/retroarch.cfg
GPU=/sys/class/devfreq/gpu
CONF_TMP="/tmp/ppsspp2-retroarch.$$.cfg"

if [ ! -f "$CORE" ]; then
  echo "PPSSPP 2.0 core not installed yet"
  sleep 3
  exit 1
fi

ORIG_GPU_MIN="$(cat "$GPU/min_freq" 2>/dev/null)"

restore_all() {
  [ -n "$ORIG_GPU_MIN" ] && echo "$ORIG_GPU_MIN" > "$GPU/min_freq" 2>/dev/null
  rm -f "$CONF_TMP" 2>/dev/null
}

cp -f "$CONF" "$CONF_TMP"
export HOME=/userdata/system
export XDG_CONFIG_HOME=/userdata/system/configs
export XDG_RUNTIME_DIR=/var/run

[ -w "$GPU/min_freq" ] && echo 696000000 > "$GPU/min_freq" 2>/dev/null

/usr/bin/retroarch -L "$CORE" --config "$CONF_TMP" --menu &
RA_PID=$!

trap 'kill "$RA_PID" 2>/dev/null; restore_all; exit 143' INT TERM
wait "$RA_PID"
RC=$?

restore_all
exit $RC
