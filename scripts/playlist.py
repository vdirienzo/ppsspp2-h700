#!/usr/bin/env python3
"""Generate a RetroArch playlist for the PSP ROM directory."""

import json
import os
import sys

BASE = sys.argv[1] if len(sys.argv) > 1 else "/userdata/system/tools/ppsspp2"
ROMDIR = sys.argv[2] if len(sys.argv) > 2 else "/userdata/roms/psp"
CORE = os.path.join(BASE, "cores", "ppsspp_libretro.so")
EXTENSIONS = (".iso", ".cso", ".pbp", ".chd")

items = []
for root, _dirs, files in os.walk(ROMDIR):
    for name in files:
        if not name.lower().endswith(EXTENSIONS):
            continue
        path = os.path.join(root, name)
        label = os.path.splitext(name)[0]
        items.append(
            {
                "path": path,
                "label": label,
                "core_path": CORE,
                "core_name": "PPSSPP",
                "db_name": "",
                "crc32": "00000000|crc",
            }
        )

items.sort(key=lambda item: item["label"].lower())

playlist = {
    "version": "1.0",
    "default_core_path": CORE,
    "default_core_name": "PPSSPP",
    "right_thumbnail_mode": 4,  # boxarts
    "left_thumbnail_mode": 0,
    "sort_mode": 2,
    "items": items,
}

os.makedirs(os.path.join(BASE, "playlists"), exist_ok=True)
out = os.path.join(BASE, "playlists", "psp.lpl")
with open(out, "w", encoding="utf-8") as fh:
    json.dump(playlist, fh, indent=2, ensure_ascii=False)
    fh.write("\n")

print(f"playlist: {len(items)} items -> {out}")
