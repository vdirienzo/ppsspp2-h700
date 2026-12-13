#!/usr/bin/env python3
"""Copy EmulationStation PSP images into RetroArch's Named_Boxarts layout."""

import json
import os
import shutil
import sys

BASE = sys.argv[1] if len(sys.argv) > 1 else "/userdata/system/tools/ppsspp2"
IMGDIR = sys.argv[2] if len(sys.argv) > 2 else "/userdata/roms/psp/images"
PLAYLIST = os.path.join(BASE, "playlists", "psp.lpl")
OUT = os.path.join(BASE, "thumbnails", "psp", "Named_Boxarts")
SUFFIXES = ("-image.png", "-mix.png", "-thumb.png", "-marquee.png")
SCRUB = '&*/:`"<>?\\|'


def scrub(value: str) -> str:
    for ch in SCRUB:
        value = value.replace(ch, "_")
    return value


def main() -> int:
    with open(PLAYLIST, "r", encoding="utf-8") as fh:
        playlist = json.load(fh)

    os.makedirs(OUT, exist_ok=True)
    copied = 0
    missing = []
    scrubbed = []

    for item in playlist["items"]:
        label = item["label"]
        src = None
        for suffix in SUFFIXES:
            candidate = os.path.join(IMGDIR, label + suffix)
            if os.path.isfile(candidate):
                src = candidate
                break
        if src is None:
            missing.append(label)
            continue

        name = scrub(label)
        if name != label:
            scrubbed.append(label)
        shutil.copyfile(src, os.path.join(OUT, name + ".png"))
        copied += 1

    print(f"covers: {copied}/{len(playlist['items'])} copied")
    for label in missing:
        print(f"MISSING: {label}")
    for label in scrubbed:
        print(f"SCRUB: {label} -> {scrub(label)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
