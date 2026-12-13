#!/bin/bash
# Runs ON THE CONSOLE (KNULLI / Batocera 42).
# Installs the PPSSPP 2.0 libretro core and its isolated RetroArch setup.
# It never modifies the existing PPSSPP 1.x or the global RetroArch config.
set -euo pipefail

BASE=/userdata/system/tools/ppsspp2
TOOLS=/userdata/roms/tools
STAGE=/tmp/ppsspp2-install
NAME="PPSSPP 2.0"
OLD_NAME="PPSSPP 2.0 (prueba)"
CORE="$BASE/cores/ppsspp_libretro.so"
CONF="$BASE/retroarch.cfg"
RA_CUSTOM=/userdata/system/configs/retroarch/retroarchcustom.cfg

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }
md5of() { md5sum "$1" 2>/dev/null | awk '{print $1}' || true; }

log "Preflight"
[ -f "$STAGE/ppsspp_libretro.so" ] || die "missing staged core"
[ -d "$STAGE/assets" ] || die "missing staged assets"
[ -f "$STAGE/core-options.cfg" ] || die "missing core-options.cfg"
[ -f "$STAGE/tools-entry.sh" ] || die "missing tools-entry.sh"
[ -f "$RA_CUSTOM" ] || die "missing $RA_CUSTOM"
AVAIL=$(df -k /userdata | awk 'NR==2 {print $4}')
[ "${AVAIL:-0}" -ge 153600 ] || die "need ~150 MB free on /userdata (have ${AVAIL:-0} KB)"

OLD_EMU=$(md5of /usr/bin/PPSSPP)
OLD_INI=$(md5of /userdata/system/configs/ppsspp/PSP/SYSTEM/ppsspp.ini)
OLD_RA=$(md5of "$RA_CUSTOM")

log "Installing core and assets"
mkdir -p "$BASE"/{cores/info,system/PPSSPP,saves,states,logs,screenshots,playlists,config,thumbnails}
cp -f "$STAGE/ppsspp_libretro.so" "$CORE"
cp -R "$STAGE/assets/." "$BASE/system/PPSSPP/"
cp -f "$STAGE/core-options.cfg" "$BASE/config/core-options.cfg"
if [ -f /usr/share/libretro/info/ppsspp_libretro.info ]; then
  cp -f /usr/share/libretro/info/ppsspp_libretro.info "$BASE/cores/info/ppsspp_libretro.info"
fi

log "Generating isolated retroarch.cfg"
python3 - "$BASE" "$RA_CUSTOM" <<'PY'
import re
import sys

base, src = sys.argv[1:3]
dst = base + "/retroarch.cfg"
overrides = {
    "system_directory": base + "/system",
    "savefile_directory": base + "/saves",
    "savestate_directory": base + "/states",
    "playlist_directory": base + "/playlists",
    "screenshot_directory": base + "/screenshots",
    "log_dir": base + "/logs",
    "core_options_path": base + "/config/core-options.cfg",
    "libretro_directory": base + "/cores",
    "libretro_info_path": base + "/cores/info",
    "thumbnails_directory": base + "/thumbnails",
    "playlist_right_thumbnail_mode": "4",
    "playlist_left_thumbnail_mode": "0",
    "menu_thumbnails": "3",
    "menu_left_thumbnails": "0",
    "menu_driver": "ozone",
    "menu_startup_page": "5",
    "menu_remember_selection": "1",
    "config_save_on_exit": "false",
    "fps_show": "false",
    "video_threaded": "true",
    "video_vsync": "true",
    "video_smooth": "false",
}

with open(src, "r", encoding="utf-8-sig") as fh:
    lines = fh.read().splitlines()

out = []
for line in lines:
    match = re.match(r"\s*([A-Za-z0-9_]+)\s*=", line)
    if match and match.group(1) in overrides:
        continue
    out.append(line)

out += [f'{key} = "{value}"' for key, value in overrides.items()]
with open(dst, "w", encoding="utf-8") as fh:
    fh.write("\n".join(out) + "\n")
print("retroarch.cfg:", dst)
PY
grep -q '^config_save_on_exit = "false"' "$CONF" || die "config_save_on_exit was not set to false"

log "Generating PSP playlist"
python3 "$STAGE/playlist.py" "$BASE" /userdata/roms/psp

log "Copying covers (EmulationStation images)"
python3 "$STAGE/covers.py" "$BASE" /userdata/roms/psp/images || true

log "Installing Tools icon"
NAME="$NAME" TOOLS="$TOOLS" bash "$STAGE/make-icon.sh" || true

log "Installing Tools entry"
# Remove the legacy entry/icon names from earlier builds.
rm -f "$TOOLS/$OLD_NAME.sh"
rm -f "$TOOLS/images/$OLD_NAME"-*.png
cp -f "$STAGE/tools-entry.sh" "$TOOLS/$NAME.sh"
chmod 755 "$TOOLS/$NAME.sh"

log "Updating EmulationStation gamelist"
if [ ! -f "$TOOLS/gamelist.xml" ]; then
  cp -f "$STAGE/gamelist.xml" "$TOOLS/gamelist.xml"
else
  python3 - "$TOOLS/gamelist.xml" "$NAME" "$OLD_NAME" <<'PY'
import sys
import xml.etree.ElementTree as ET

path, name, old_name = sys.argv[1:4]
tree = ET.parse(path)
root = tree.getroot()
for game in list(root.findall("game")):
    if (game.findtext("path") or "") in (f"./{name}.sh", f"./{old_name}.sh"):
        root.remove(game)

game = ET.SubElement(root, "game")
ET.SubElement(game, "path").text = f"./{name}.sh"
ET.SubElement(game, "name").text = name
ET.SubElement(game, "desc").text = "PPSSPP 2.0 as a libretro core, in an isolated folder."
ET.SubElement(game, "image").text = f"./images/{name}-image.png"
ET.SubElement(game, "thumbnail").text = f"./images/{name}-thumb.png"
ET.SubElement(game, "marquee").text = f"./images/{name}-marquee.png"
tree.write(path, encoding="utf-8", xml_declaration=True)
print("gamelist:", path)
PY
fi

log "Verifying"
EXPECTED=$(cat "$STAGE/CORE_MD5")
ACTUAL=$(md5of "$CORE")
[ "$EXPECTED" = "$ACTUAL" ] || die "core md5 mismatch: $ACTUAL != $EXPECTED"
[ -f "$BASE/system/PPSSPP/compat.ini" ] || die "assets incomplete (compat.ini missing)"
ASSETS=$(find "$BASE/system/PPSSPP" -type f | wc -l)
[ "$ASSETS" -ge 180 ] || die "unexpected asset count: $ASSETS"
ITEMS=$(python3 - "$BASE/playlists/psp.lpl" <<'PY'
import json, sys
print(len(json.load(open(sys.argv[1], encoding="utf-8"))["items"]))
PY
)
THUMBS=$(find "$BASE/thumbnails/psp/Named_Boxarts" -type f 2>/dev/null | wc -l)

NEW_EMU=$(md5of /usr/bin/PPSSPP)
NEW_INI=$(md5of /userdata/system/configs/ppsspp/PSP/SYSTEM/ppsspp.ini)
NEW_RA=$(md5of "$RA_CUSTOM")
if [ -n "$OLD_EMU" ] && [ "$OLD_EMU" != "$NEW_EMU" ]; then die "old PPSSPP binary changed"; fi
if [ -n "$OLD_INI" ] && [ "$OLD_INI" != "$NEW_INI" ]; then die "old ppsspp.ini changed"; fi
if [ -n "$OLD_RA" ] && [ "$OLD_RA" != "$NEW_RA" ]; then die "global retroarchcustom.cfg changed"; fi

echo
echo "OK"
echo "  core:       $CORE ($(stat -c '%s' "$CORE") bytes, md5 $ACTUAL)"
echo "  assets:     $ASSETS files"
echo "  playlist:   $ITEMS items"
echo "  covers:     $THUMBS files"
echo "  tools:      $TOOLS/$NAME.sh"
echo "  old PPSSPP: unchanged"
