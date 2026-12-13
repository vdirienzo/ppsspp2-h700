# PPSSPP 2.0 (libretro) for Anbernic H700 / KNULLI

![PPSSPP 2.0 icon](screenshots/ppsspp-2.0-icon.png)

A reproducible package to run **PPSSPP v2.0** as a **libretro core** inside RetroArch
on Anbernic consoles with the **H700** SoC and **KNULLI / Batocera 42** (for example the
RG40XX-H). Everything is installed in an isolated folder, an Emulators entry with an icon is
added, and the system's existing PPSSPP 1.x **is not modified**.

Tested on an **RG40XX-H** with KNULLI (Batocera 42, kernel 4.9.170, glibc 2.40,
RetroArch 1.22.2).

The screenshots below are captured on the RG40XX-H and upscaled 2× with a slight
brightness boost so the text and covers are readable.

| | |
|---|---|
| Core | PPSSPP **v2.0** libretro (`ppsspp_libretro.so`, aarch64) |
| Performance | Daxter **59.70 FPS**, Burnout Legends **59.75 FPS** |
| Covers | **100/100** games with artwork in Ozone |
| Isolation | `/userdata/system/tools/ppsspp2/`; dedicated saves/states |
| Entry | **Emulators → PPSSPP 2.0**, with icon |
| Old PPSSPP | **untouched** (md5 checked before/after) |

---

## Why a libretro core instead of the standalone build

PPSSPP 2.0 moved the Linux frontend from **SDL2 to SDL3**. KNULLI's SDL2 includes a
patched **Mali fbdev** driver (the console has no `/dev/dri`), but SDL3 has no fbdev
driver. As a result, the standalone 2.0 build compiles but cannot open a window on this
console. The **libretro core** does not use SDL: RetroArch provides the GL context, so it
works.

The new PPSSPP UI is not available this way, but all the 2.0 emulation work is: the
ARM64 IR JIT, rendering fixes, PSP firmware support, and so on.

Technical details of the original build: [`docs/TECHNICAL.md`](docs/TECHNICAL.md).

---

## Requirements

### Console

- Anbernic device with the **Allwinner H700** SoC (RG40XX-H, RG35XX-H, RG28XX, etc.).
- **KNULLI / Batocera 42** (kernel 4.9, `libmali`, `/dev/fb0` + `/dev/mali0`).
- RetroArch 1.22.x at `/usr/bin/retroarch`.
- Root SSH access and at least ~150 MB free on `/userdata`.
- The PPSSPP 1.x standalone build installed (the project does not modify it; it is used
  as a reference to verify that it stays intact).

### Build host

- Linux x86_64, **no sudo required**.
- `git`, `make`, `tar`, `xz`, `curl`, `file`, `readelf`, `strings`, `python3`.
- ~2 GB free for the toolchain (400 MB), source (814 MB) and object files.
- SSH access to the console (key or password).

### Network / SSH

The repository does **not** contain credentials. Set up a key:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/ppsspp2-h700
ssh-copy-id -i ~/.ssh/ppsspp2-h700.pub root@<CONSOLE_IP>
export DEVICE=root@<CONSOLE_IP>
```

---

## Install without compiling (release)

If you do not want to set up the toolchain or build the core, download the `v2.0-h700`
release tarball (prebuilt core + assets + scripts):

```bash
gh release download v2.0-h700 --repo vdirienzo/ppsspp2-h700
tar xzf ppsspp2-h700-v2.0.tar.gz
cd ppsspp2-h700-v2.0

export DEVICE=root@<CONSOLE_IP>
./scripts/install.sh
```

You can also download it from the repository's **Releases** tab. The tarball contains no
ROMs, BIOS files, covers or credentials; the installer copies the core/assets and
configures the console.

---

## Quick start (build from source)

```bash
git clone https://github.com/vdirienzo/ppsspp2-h700.git
cd ppsspp2-h700
export DEVICE=root@<CONSOLE_IP>

./scripts/build.sh      # toolchain + source + core (~15-25 min the first time)
./scripts/install.sh    # copy and configure the console (~1 min)
```

When it finishes: **Emulators → PPSSPP 2.0 → Playlists → `psp` → A**.

If you already have a compiled core, you can skip `build.sh`:

```bash
CORE=/path/to/ppsspp_libretro.so ASSETS=/path/to/ppsspp/assets ./scripts/install.sh
```

---

## Step-by-step guide (for an AI or a human)

> Rule: do not improvise paths or values. If a command does not produce the expected
> output, stop and read [Troubleshooting](#troubleshooting).

### 0. Check the console

```bash
export DEVICE=root@<CONSOLE_IP>
ssh "$DEVICE" 'uname -m; ldd --version | head -1; test -e /dev/fb0 && echo fb0; test -e /dev/mali0 && echo mali0; df -h /userdata | tail -1'
```

Expected: `aarch64`, `2.40`, `fb0`, `mali0`, and enough free space.

### 1. Clone the repository

```bash
git clone https://github.com/vdirienzo/ppsspp2-h700.git
cd ppsspp2-h700
```

### 2. Build the core

```bash
DEVICE="$DEVICE" ./scripts/build.sh
```

Expected output at the end:

```
==> Verifying artifact
==> Core:   .../dist/ppsspp_libretro.so
==> Assets: .../.src/ppsspp-2.0/assets
<md5>  .../dist/ppsspp_libretro.so
```

The script downloads the Bootlin toolchain, clones PPSSPP `v2.0` with submodules, copies
the console's Mali libraries, applies the X11/Vulkan workaround and builds with
`TARGET_ARCH=arm64`.

### 3. Install on the console

```bash
DEVICE="$DEVICE" ./scripts/install.sh
```

Expected output at the end:

```
OK
  core:       /userdata/system/tools/ppsspp2/cores/ppsspp_libretro.so (... bytes, md5 ...)
  assets:     182 files
  playlist:   100 items
  covers:     100 files
  emulators:  /userdata/roms/emulators/PPSSPP 2.0.sh
  old PPSSPP: unchanged
```

### 4. Verify

```bash
ssh "$DEVICE" 'md5sum /userdata/system/tools/ppsspp2/cores/ppsspp_libretro.so'
ssh "$DEVICE" 'grep -E "^(config_save_on_exit|menu_driver|menu_thumbnails|playlist_right_thumbnail_mode|thumbnails_directory)" /userdata/system/tools/ppsspp2/retroarch.cfg'
ssh "$DEVICE" 'grep -E "^ppsspp_(auto_frameskip|frameskip|texture_anisotropic_filtering|internal_resolution|cpu_core) " /userdata/system/tools/ppsspp2/config/core-options.cfg'
```

Expected:

- `config_save_on_exit = "false"` (leaving RetroArch does not rewrite the config; a manual
  "Save Current Configuration" persists to this file).
- `menu_driver = "ozone"`, `menu_thumbnails = "3"`, `playlist_right_thumbnail_mode = "4"`.
- `ppsspp_auto_frameskip = "disabled"`, `ppsspp_frameskip = "disabled"`,
  `ppsspp_texture_anisotropic_filtering = "disabled"`,
  `ppsspp_internal_resolution = "480x272"`, `ppsspp_cpu_core = "JIT"`.

### 5. Try it

1. Main menu → **Emulators** → **PPSSPP 2.0**.
2. Ozone opens on **Playlists**. Press **Down 3 times** to `psp`, then **A**.
3. Pick a game: the cover appears on the right; press **A** to play.
4. Exit with **hotkey + Start** (KNULLI mapping; see `/usr/share/evmapy/psp.ppsspp.keys`).

The launcher applies a temporary GPU boost (240 → 696 MHz) and restores it on exit.

### 6. Uninstall (optional)

```bash
DEVICE="$DEVICE" ./scripts/uninstall.sh
```

Back up `saves/` and `states/` first; the script also creates a tarball in
`/userdata/saves/ppsspp2-backup-<date>.tar`. The old PPSSPP is not touched.

---

## What the installer does

It creates and populates:

```
/userdata/system/tools/ppsspp2/
├── cores/ppsspp_libretro.so
├── cores/info/ppsspp_libretro.info
├── system/PPSSPP/            # v2.0 assets (182 files)
├── config/core-options.cfg   # performance profile
├── config/  saves/  states/  logs/  screenshots/  playlists/
├── thumbnails/psp/Named_Boxarts/   # 100 covers
└── retroarch.cfg             # isolated copy of retroarchcustom.cfg
```

It also creates:

- `/userdata/roms/emulators/PPSSPP 2.0.sh` — launcher with the GPU boost.
- `/userdata/roms/emulators/images/PPSSPP 2.0-{image,thumb,marquee}.png` — icon.
- `/userdata/roms/emulators/gamelist.xml` — associates the entry with the icon (idempotent
  merge; removes old `PPSSPP 2.0 (prueba)` entries).

If an older version installed the entry under Tools, the installer removes that copy
(script, icon and `gamelist.xml` entry) so only the Emulators entry remains.

The `retroarch.cfg` is generated from the global `retroarchcustom.cfg`, changing only the
system/saves/states/playlists/logs/thumbnails paths and the performance settings. The
launcher loads that file directly. `config_save_on_exit` stays `false`, so leaving
RetroArch does not rewrite it; **Configuration → Save Current Configuration** writes your
changes to `/userdata/system/tools/ppsspp2/retroarch.cfg`, so they persist across reboots.
Core options are saved separately to `config/core-options.cfg`.

**It does not modify** `/usr/bin/PPSSPP`, `/usr/share/ppsspp`, the old PPSSPP config or
the global `retroarchcustom.cfg`. The installer compares their md5 before/after and aborts
if anything changes.

---

## Usage

1. **Emulators → PPSSPP 2.0**.
2. **Playlists → `psp`** (Down 3 times, A).
3. Pick a game; the cover is shown in Ozone's right panel.
4. **A** to play; **hotkey + Start** to exit.


---

## Performance

The bottleneck was not PPSSPP: the **Mali GPU** stayed at **240 MHz** (minimum) during
gameplay because `simple_ondemand` did not ramp up. With `min_freq=696000000` the GPU runs
at full speed and performance changes completely:

| Test | GPU 240 MHz | GPU 696 MHz |
|---|---|---|
| Daxter, title screen | 15.07 FPS | **59.5–59.8 FPS** |
| Burnout Legends, title | — | **59.75 FPS** |

Revalidated on 2026-12-13 with the launcher boost: Daxter title at **59.51 / 59.83 / 59.73 FPS**
(samples at 15/20/25 s), GPU at 696 MHz during the run and restored to 0 after exit.



- The Emulators launcher applies the boost (`696 MHz`) and restores it on exit
  (`trap` + `wait`). If the process is killed with SIGKILL, revert with
  `echo 0 > /sys/class/devfreq/gpu/min_freq`.
- CPU: the kernel boots with **1512 MHz** (`scaling_max_freq`) although the SoC exposes
  1704; raising it triggers the passive thermal trips (60/70 °C), which cap the CPU to 1600
  and **the GPU to 600** via `thermal-devfreq`. That is slower in GPU-bound games; keep 1512
  with `schedutil`.
- Core options (`config/core-options.cfg`): **1x (480x272)** resolution, anisotropic
  filtering **off**, `lower_resolution_for_effects=Safe`, JIT, fast memory, fast IO.
- **Auto-frameskip and frameskip are disabled**: they bring the game clock closer to real
  time (0.66–0.93× on Ducati Challenge) but the judder is severe. For heavy titles use the
  stock 1.19.3 standalone instead (below).
- `video_threaded=true`, `video_vsync=true`, `video_smooth=false`.

The boost increases power draw and heat. It is applied only during the PPSSPP session. To
remove it, edit `config/entry.sh` and delete the
`echo 696000000 > "$GPU/min_freq"` line (and the `restore_gpu` call if desired).

### When the stock PPSSPP 1.19.3 standalone is better

Some heavy PSP titles run closer to real time on the **stock PPSSPP 1.19.3 standalone**
(the `psp` system, not this Emulators entry). Measured on Ducati Challenge with the stable
profile (CPU 1512, GPU 696):

| Emulator | Game clock |
|---|---|
| PPSSPP 2.0 core | ~0.55× |
| PPSSPP 2.0 core + Auto Frameskip | 0.66–0.93×, heavy judder |
| **PPSSPP 1.19.3 standalone** | **0.85–0.92×, smooth** |

The standalone needs the GPU boost too. Enable KNULLI's persistent `gpu_boost` service:

```bash
knulli-services enable gpu_boost   # adds it to system.services
knulli-services start gpu_boost    # starts it now
knulli-services status gpu_boost
# revert: knulli-services disable gpu_boost
```

Keep this 2.0 entry for titles where its JIT wins (Daxter and Burnout Legends at ~60 FPS).
If you need more speed on the 1.19.3 standalone, try its own **Graphics → Frame skipping**
(Auto or 1) instead of the 2.0 core's Auto Frameskip.

### CPU and thermal limits

The SoC exposes 1704 MHz, but raising `scaling_max_freq` triggers the passive thermal trips
(60/70 °C): the kernel caps the CPU to 1600 and **the GPU to 600** via `thermal-devfreq`,
which is slower in GPU-bound games. The stable profile is **stock 1512 MHz CPU + 696 MHz
GPU**.

---

## Covers

The project uses the images already downloaded by **EmulationStation**:

```
/userdata/roms/psp/images/<game>-image.png
```

and copies them (with `-mix`, `-thumb`, `-marquee` fallbacks) to the layout RetroArch
expects:

```
/userdata/system/tools/ppsspp2/thumbnails/psp/Named_Boxarts/<game>.png
```

- **100/100** games have an image in the test library.
- RetroArch sanitizes `&*/:`"<>?\|` to `_`; the script does the same.
- In RetroArch's playlist enum, **boxarts = 4** (3 means "titles"), hence
  `playlist_right_thumbnail_mode = "4"` and `menu_thumbnails = "3"`.
- If you add ROMs, run `./scripts/install.sh` again (it regenerates the playlist and
  covers idempotently), or on the console run `python3 scripts/playlist.py` +
  `python3 scripts/covers.py`.

The covers are ES's `-image` files (480×272 screenshots). If you prefer the `-mix`
composite (box art + console + logo), change the order of `SUFFIXES` in
`scripts/covers.py`.

---

## Verification checklist

| Check | How | Expected |
|---|---|---|
| aarch64 core | `file dist/ppsspp_libretro.so` (host) | ELF aarch64 |
| Version | `strings -a dist/ppsspp_libretro.so \| grep -x 'v2\.0'` | `v2.0` |
| GPU dependency | `readelf -d dist/ppsspp_libretro.so \| grep NEEDED` | `libmali.so.0` |
| Core on console | `md5sum .../cores/ppsspp_libretro.so` | matches the host |
| Assets | `find .../system/PPSSPP -type f \| wc -l` | 182 |
| Playlist | `python3 -c '...'` | 100 items |
| Covers | `find .../thumbnails -type f \| wc -l` | 100 |
| Isolation | `grep config_save_on_exit .../retroarch.cfg` | `"false"` |
| GPU boost | `cat /sys/class/devfreq/gpu/min_freq` during/after | 696000000 / 0 |
| Old PPSSPP | `md5sum /usr/bin/PPSSPP` before/after | identical |
| Icon | Emulators in ES | PPSSPP logo visible |

---

## Troubleshooting

**`ALSA ... Host is down` / no audio**
The launcher exports `XDG_RUNTIME_DIR=/var/run` (ALSA → PipeWire). Export it too if you
start RetroArch manually.

**GPU stays at 240 MHz / low FPS**
Check `cat /sys/class/devfreq/gpu/min_freq`. The launcher sets it to 696000000. If the
process died with SIGKILL, run `echo 0 > /sys/class/devfreq/gpu/min_freq` and open the
entry again.

**Covers show the placeholder**
Verify `playlist_right_thumbnail_mode = "4"`, `menu_thumbnails = "3"`,
`thumbnails_directory`, and that the file exists in `thumbnails/psp/Named_Boxarts/`.
Remember: **boxarts = 4**, not 3.

**Settings are lost after closing RetroArch**
Older versions ran RetroArch with a temporary copy of `retroarch.cfg` in `/tmp`, so
"Save Current Configuration" was deleted on exit. Update the launcher; the current one
loads the canonical config, and **Configuration → Save Current Configuration** writes to
`/userdata/system/tools/ppsspp2/retroarch.cfg`. Core options are saved automatically to
`config/core-options.cfg`.

**A game segfaults when it starts**
`ppsspp_skip_buffer_effects = enabled` crashes this core on the RG40XX-H (exit 139).
Leave it disabled.

**The core does not load**
On the console, `ldconfig -p | grep libmali` must show `/usr/lib64/libmali.so.0`. The core
is linked against `libmali.so.0` (KNULLI's `libEGL.so.1`/`libGLESv2.so.2` are empty stubs).

**Build error `X11/Xlib.h`**
The Makefile defines `VK_USE_PLATFORM_XLIB_KHR`; the wrappers in `scripts/build.sh` add
`-UVK_USE_PLATFORM_XLIB_KHR`. Do not build manually without them.

**The x86-64 JIT got compiled**
`TARGET_ARCH=arm64` is missing from the `make` command line. The script passes it.

**The icon does not appear in Emulators**
Restart EmulationStation or the console; the new `gamelist.xml` is read when the system
loads. Check that `emulators/images/PPSSPP 2.0-image.png` exists.

**ES boots directly into a system**
This project does not configure that. If you did it manually, remove `StartupSystem` from
`/userdata/system/configs/emulationstation/es_settings.cfg` and restart ES.

---

## Repository layout

```
.
├── README.md
├── LICENSE                 # GPL-2.0-or-later (PPSSPP license text)
├── NOTICE.md               # credits and scope
├── Makefile                # build / install / uninstall
├── config/
│   ├── core-options.cfg    # core performance profile
│   ├── entry.sh            # launcher with GPU boost + temporary config
│   └── gamelist.xml        # ES icon association
├── scripts/
│   ├── build.sh            # toolchain + source + core
│   ├── install.sh          # host → console
│   ├── install-remote.sh   # configuration on the console
│   ├── uninstall.sh
│   ├── playlist.py         # /userdata/roms/psp → psp.lpl
│   ├── covers.py           # ES images → Named_Boxarts
│   └── make-icon.sh        # 320×200 Emulators icon
├── docs/
│   └── TECHNICAL.md        # original build notes
└── screenshots/
    ├── ppsspp-2.0-icon.png
    ├── covers-2.0.png
    ├── fps-daxter-2.0.png
    └── fps-burnout-2.0.png
```

---

## Credits, license and scope

- **PPSSPP v2.0**: © Henrik Rydgård and contributors, GPL-2.0-or-later.
  Source: <https://github.com/hrydgard/ppsspp/tree/v2.0>.
  Reference commit: `30ac244e064748164c2ea4a135a597761aa1ab63`.
- Toolchain: [Bootlin](https://toolchains.bootlin.com/)
  `aarch64--glibc--stable-2024.05-1` (GCC 13.3, glibc 2.39).
- This repository contains **scripts, configuration and documentation**. It does not
  include PSP ROMs, BIOS files, downloaded covers or credentials.
- `libmali.so.0` is a proprietary firmware blob; it is not redistributed. The build script
  copies it from the console.
- The scripts and documentation are distributed under **GPL-2.0-or-later**, the same as
  PPSSPP. See [`LICENSE`](LICENSE) and [`NOTICE.md`](NOTICE.md).
