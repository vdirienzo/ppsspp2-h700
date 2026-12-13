# Notices and credits

**PPSSPP v2.0** — <https://github.com/hrydgard/ppsspp>  
Copyright (C) 2012-2026 Henrik Rydgård and contributors.  
Licensed under the GNU General Public License v2.0 or later. See `LICENSE`.

This repository contains build/install scripts, configuration and documentation
for running the PPSSPP v2.0 **libretro core** on Anbernic H700 consoles with
KNULLI / Batocera 42 (kernel 4.9, Mali fbdev, no DRM).

- Upstream tag: `v2.0`
- Upstream commit used for the reference build:
  `30ac244e064748164c2ea4a135a597761aa1ab63`
- The prebuilt core (if attached to a release) is built from that tag with
  `scripts/build.sh`. The corresponding source is available at the upstream
  URL above and at the tag/commit.
- The `assets/` tree in a release comes from the same PPSSPP v2.0 source.
- `libmali.so.0` is a proprietary GPU blob from the console firmware. It is
  **not** redistributed here; `scripts/build.sh` copies it from the user's own
  device.

This project does **not** include PSP ROMs, BIOS files, game covers, or console
credentials. Covers are generated locally from the user's own EmulationStation
images.

The scripts and documentation in this repository are distributed under the same
GPL-2.0-or-later terms, unless a file says otherwise.
