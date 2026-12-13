#!/usr/bin/env bash
# Remove the isolated PPSSPP 2.0 setup from the console.
# The existing PPSSPP 1.x, its config, and the global RetroArch config are untouched.
set -euo pipefail

DEVICE="${DEVICE:-}"
[ -n "$DEVICE" ] || { echo "ERROR: export DEVICE=root@<console-ip>" >&2; exit 1; }
command -v ssh >/dev/null || { echo "ERROR: missing ssh" >&2; exit 1; }

ssh -o ConnectTimeout=10 "$DEVICE" 'bash -s' <<'REMOTE'
set -euo pipefail
BASE=/userdata/system/tools/ppsspp2
TOOLS=/userdata/roms/tools
NAME="PPSSPP 2.0"
OLD_NAME="PPSSPP 2.0 (prueba)"
TS=$(date +%Y%m%d-%H%M%S)

if [ -d "$BASE" ]; then
  mkdir -p /userdata/saves
  tar -C "$BASE" -cf "/userdata/saves/ppsspp2-backup-$TS.tar" saves states 2>/dev/null || true
  rm -rf "$BASE"
  echo "removed $BASE (saves/states backup: /userdata/saves/ppsspp2-backup-$TS.tar)"
fi

rm -f "$TOOLS/$NAME.sh" "$TOOLS/$OLD_NAME.sh"
rm -f "$TOOLS/images/$NAME"-*.png
rm -f "$TOOLS/images/$OLD_NAME"-*.png

if [ -f "$TOOLS/gamelist.xml" ]; then
  python3 - "$TOOLS/gamelist.xml" "$NAME" "$OLD_NAME" <<'PY'
import os
import sys
import xml.etree.ElementTree as ET

path, name, old_name = sys.argv[1:4]
tree = ET.parse(path)
root = tree.getroot()
for game in list(root.findall("game")):
    if (game.findtext("path") or "") in (f"./{name}.sh", f"./{old_name}.sh"):
        root.remove(game)
if root.findall("game"):
    tree.write(path, encoding="utf-8", xml_declaration=True)
else:
    os.remove(path)
PY
fi

echo "uninstalled. Old PPSSPP and global RetroArch config untouched."
REMOTE
