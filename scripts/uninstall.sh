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
EMULATORS=/userdata/roms/emulators
LEGACY_TOOLS=/userdata/roms/tools
NAME="PPSSPP 2.0"
OLD_NAME="PPSSPP 2.0 (prueba)"
TS=$(date +%Y%m%d-%H%M%S)

if [ -d "$BASE" ]; then
  mkdir -p /userdata/saves
  tar -C "$BASE" -cf "/userdata/saves/ppsspp2-backup-$TS.tar" saves states 2>/dev/null || true
  rm -rf "$BASE"
  echo "removed $BASE (saves/states backup: /userdata/saves/ppsspp2-backup-$TS.tar)"
fi

rm -f "$EMULATORS/$NAME.sh" "$EMULATORS/$OLD_NAME.sh"
rm -f "$EMULATORS/images/$NAME"-*.png "$EMULATORS/images/$OLD_NAME"-*.png
rm -f "$LEGACY_TOOLS/$NAME.sh" "$LEGACY_TOOLS/$OLD_NAME.sh"
rm -f "$LEGACY_TOOLS/images/$NAME"-*.png "$LEGACY_TOOLS/images/$OLD_NAME"-*.png

python3 - "$EMULATORS/gamelist.xml" "$LEGACY_TOOLS/gamelist.xml" "$NAME" "$OLD_NAME" <<'PY'
import os
import sys
import xml.etree.ElementTree as ET

emu_path, legacy_path, name, old_name = sys.argv[1:5]
paths = {f"./{name}.sh", f"./{old_name}.sh"}

def clean(path):
    if not os.path.exists(path):
        return
    tree = ET.parse(path)
    root = tree.getroot()
    for game in list(root.findall("game")):
        if (game.findtext("path") or "") in paths:
            root.remove(game)
    if root.findall("game"):
        tree.write(path, encoding="utf-8", xml_declaration=True)
    else:
        os.remove(path)

clean(emu_path)
clean(legacy_path)
PY

echo "uninstalled. Old PPSSPP and global RetroArch config untouched."
REMOTE
