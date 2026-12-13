# PPSSPP 2.0 (core libretro) en RG40XX-H — prueba aislada

> **Estado:** funcionando (2026-12-13). PPSSPP **v2.0** como core libretro dentro de
> RetroArch, en una carpeta propia y accesible desde **Emulators**. **No** sustituye ni
> modifica el PPSSPP 1.19.3 standalone.
>
> **Documento técnico.** La guía reproducible y los scripts están en el
> [`README.md`](../README.md) y `scripts/`. Las rutas `work/...` de este documento
> corresponden al entorno original de desarrollo; el repo usa `.toolchain/`, `.src/`,
> `.sysroot/`.

## Por qué no el standalone

PPSSPP 2.0 cambió el frontend Linux de **SDL2 a SDL3**. La SDL2 de KNULLI lleva un
driver **Mali fbdev** parcheado (sin `/dev/dri`, la GPU se usa sobre `/dev/fb0`), pero
SDL3 no tiene driver fbdev. Por eso el standalone 2.0 compila pero no puede abrir
ventana en esta consola. Batocera master lo resuelve con kernel 7.3 + DRM; KNULLI 42
(kernel 4.9 + `libmali`) todavía no.

La alternativa que sí funciona aquí es el **core libretro**, que no usa SDL: recibe
ventana/contexto GL de RetroArch. Se pierde la UI nueva de PPSSPP, pero se gana toda la
emulación 2.0 (JIT IR ARM64, fixes de render, firmware/XMB, etc.).

## Instalado

| | |
|---|---|
| Core | `/userdata/system/tools/ppsspp2/cores/ppsspp_libretro.so` · 19 MB · md5 `18731818f57912e24b389064b2d949dd` |
| Versión | **v2.0** (`strings -a` → `v2.0`; `library_version` del core) |
| Assets | `/userdata/system/tools/ppsspp2/system/PPSSPP/` · 182 ficheros de v2.0 |
| Config | `/userdata/system/tools/ppsspp2/retroarch.cfg` · copia con rutas aisladas |
| Playlist | `/userdata/system/tools/ppsspp2/playlists/psp.lpl` · 100 juegos (incluye `minis/`) |
| Entrada Emulators | `/userdata/roms/emulators/PPSSPP 2.0.sh` |
| Icono Emulators | `/userdata/roms/emulators/images/PPSSPP 2.0-image.png` (320×200) + `gamelist.xml` |
| Saves/estados | `/userdata/system/tools/ppsspp2/{saves,states}/` (aislados) |

La entrada de Emulators:

```bash
#!/bin/bash
# PPSSPP 2.0 (libretro) launcher for KNULLI / Anbernic H700.
# - Loads the isolated retroarch.cfg directly. config_save_on_exit is false, so
#   exiting does not rewrite it, but "Save Current Configuration" in the
#   RetroArch menu persists changes to the canonical file on /userdata.
# - The Mali GPU often stays at 240 MHz with simple_ondemand; force it to
#   696 MHz for the session and restore the original min_freq on exit.

CORE=/userdata/system/tools/ppsspp2/cores/ppsspp_libretro.so
CONF=/userdata/system/tools/ppsspp2/retroarch.cfg
GPU=/sys/class/devfreq/gpu

if [ ! -f "$CORE" ]; then
  echo "PPSSPP 2.0 core not installed yet"
  sleep 3
  exit 1
fi

ORIG_GPU_MIN="$(cat "$GPU/min_freq" 2>/dev/null)"

restore_all() {
  [ -n "$ORIG_GPU_MIN" ] && echo "$ORIG_GPU_MIN" > "$GPU/min_freq" 2>/dev/null
}

export HOME=/userdata/system
export XDG_CONFIG_HOME=/userdata/system/configs
export XDG_RUNTIME_DIR=/var/run

[ -w "$GPU/min_freq" ] && echo 696000000 > "$GPU/min_freq" 2>/dev/null

/usr/bin/retroarch -L "$CORE" --config "$CONF" --menu &
RA_PID=$!

trap 'kill "$RA_PID" 2>/dev/null; restore_all; exit 143' INT TERM
wait "$RA_PID"
RC=$?

restore_all
exit $RC
```

## Rendimiento (H700)

El cuello de botella real **no era PPSSPP**: la GPU Mali se quedaba a **240 MHz** (mínimo)
durante el juego porque `simple_ondemand` no subía. Con `min_freq=696000000` la GPU va al
máximo y el rendimiento cambia por completo:

| Prueba | GPU 240 MHz | GPU 696 MHz |
|---|---|---|
| Daxter, pantalla de título | 15.07 FPS | **59.70 FPS** |
| Burnout Legends, título | — | **59.75 FPS** |

- La entrada de Emulators aplica el boost (`696 MHz`) al arrancar y lo **restaura** al salir
  (`trap` + `wait`). Si el proceso se mata con SIGKILL, puede quedarse a 696 hasta reiniciar;
  para revertir a mano: `echo 0 > /sys/class/devfreq/gpu/min_freq`.
- CPU: el kernel arranca con **1512 MHz** (`scaling_max_freq`) aunque el SoC expone 1704;
  subirlo dispara los trips térmicos pasivos (60/70 °C), que capan el CPU a 1600 y **el GPU
  a 600** vía `thermal-devfreq`. Eso es más lento en juegos GPU-bound; se deja 1512 con
  `schedutil`.
- Opciones del core ajustadas: resolución **1x (480x272)**, filtro anisotrópico **off**,
  `lower_resolution_for_effects=Safe`, JIT/fast memory/IO fast, y **auto-frameskip y
  frameskip desactivados**. El auto-frameskip acerca el reloj a tiempo real (0.66–0.93× en
  Ducati Challenge) pero el judder es severo; para juegos pesados conviene el 1.19.3
  standalone.
- `video_threaded=true`, `video_vsync=true`, `video_smooth=false`.

## Cuándo usar el PPSSPP 1.19.3 standalone

Algunos juegos PSP pesados corren más cerca de tiempo real en el **PPSSPP 1.19.3 standalone**
del sistema `psp` (no en esta entrada de Emulators). Medido en Ducati Challenge con el perfil
estable (CPU 1512, GPU 696):

| Emulador | Reloj del juego |
|---|---|
| Core PPSSPP 2.0 | ~0.55× |
| Core 2.0 + Auto Frameskip | 0.66–0.93×, judder severo |
| **PPSSPP 1.19.3 standalone** | **0.85–0.92×, suave** |

El standalone también necesita el boost de GPU. Activar el servicio persistente de KNULLI:

```bash
knulli-services enable gpu_boost   # lo agrega a system.services
knulli-services start gpu_boost    # lo arranca ahora
knulli-services status gpu_boost
# revertir: knulli-services disable gpu_boost
```

Esta entrada 2.0 queda para los juegos donde gana su JIT (Daxter y Burnout Legends a ~60 FPS).
Si hace falta más velocidad en el 1.19.3, probar su propio **Graphics → Frame skipping**
(Auto o 1) en vez del Auto Frameskip del core 2.0.

## Portadas

Se usan las imágenes ya descargadas por EmulationStation en
`/userdata/roms/psp/images/<juego>-image.png` (480×272; fallback `-mix`, `-thumb`, `-marquee`)
y se copian a la estructura que espera RetroArch:

```
/userdata/system/tools/ppsspp2/thumbnails/psp/Named_Boxarts/<juego>.png
```

100/100 juegos con imagen. Los caracteres que RetroArch sanea (`&*/:`"<>?\|`) se sustituyen
por `_` (2 títulos: `Arcade Air Hockey & Bowling`, `Ys I & II Chronicles (USA)`).

Config relevante en `retroarch.cfg`:

```
thumbnails_directory = "/userdata/system/tools/ppsspp2/thumbnails"
menu_thumbnails = "3"                     # boxarts global
playlist_right_thumbnail_mode = "4"       # OJO: el enum de playlist es boxarts=4
```

y en `psp.lpl`: `"right_thumbnail_mode": 4`. En el enum de playlist, **3 = títulos** y
**4 = boxarts**; con 3 el panel mostraba el placeholder. El panel derecho de Ozone muestra
la portada del juego seleccionado.

## Icono en Emulators

La entrada tiene icono propio en EmulationStation:

- `/userdata/roms/emulators/gamelist.xml` asocia `./PPSSPP 2.0.sh` con
  `./images/PPSSPP 2.0-image.png`, `-thumb.png` y `-marquee.png`.
- El icono `-image` es un PNG **320×200** con el logo oficial (estrella + PPSSPP) sobre
  fondo azul, generado con `ffmpeg` a partir de
  `/userdata/roms/emulators/images/ppsspp-logo.png`.
- Verificado en ES: en **Emulators** aparece el logo a la derecha, la entrada resaltada y la
  descripción. ES puede necesitar recargar/ reiniciar para leer el `gamelist.xml` nuevo.

## Compilación (reproducible)

- **Toolchain:** Bootlin `aarch64--glibc--stable-2024.05-1` (GCC 13.3, glibc 2.39);
  encaja con la runtime de la consola (glibc 2.40 / libstdc++ GCC 13.3).
- **Fuente:** `hrydgard/ppsspp` tag `v2.0`, submódulos completos (22/22).
- **Sysroot GPU parcial:** headers Khronos (`EGL`, `GLES2`, `KHR`) y libs de la consola.
  Ojo: en esta consola `libEGL.so.1`/`libGLESv2.so.2` son stubs vacíos; los 757 símbolos
  `egl*`/`gl*` están en `libmali.so.0`. Por eso el enlace usa un symlink a `libmali.so.0`
  (mismo `NEEDED` que los binarios de KNULLI).
- **Build:**

```bash
TC=work/toolchains/aarch64--glibc--stable-2024.05-1
TC_SYSROOT=$TC/aarch64-buildroot-linux-gnu/sysroot
GPU=work/sysroot

export CC=$TC/bin/aarch64-linux-gnu-gcc
export CXX=$TC/bin/aarch64-linux-gnu-g++
export AR=$TC/bin/aarch64-linux-gnu-ar
export CFLAGS="--sysroot=$TC_SYSROOT -I$GPU/usr/include -mcpu=cortex-a53"
export CXXFLAGS="$CFLAGS"
export LDFLAGS="--sysroot=$TC_SYSROOT -L$GPU/usr/lib -Wl,-rpath-link,$GPU/usr/lib"

cd work/ppsspp-2.0/libretro
make -f Makefile platform=unix-arm64-gles TARGET_ARCH=arm64 -j8
```

Detalles que importan:

- `TARGET_ARCH=arm64` **debe ir en la línea de comandos**. `platform=unix-arm64-gles`
  cae en la rama genérica `unix`, que no fija `TARGET_ARCH` y por defecto compilaría el
  JIT de x86-64.
- `CFLAGS`/`CXXFLAGS`/`LDFLAGS` **solo por entorno**; pasarlas como argumento de `make`
  destruye los `+=` del Makefile.
- El Makefile define `VK_USE_PLATFORM_XLIB_KHR` para Linux y el sysroot no tiene X11.
  Se resuelve con wrappers que añaden `-UVK_USE_PLATFORM_XLIB_KHR` al final (Vulkan/X11
  es código muerto aquí: no hay Vulkan y el contexto GL lo da RetroArch).

Verificación del artefacto:

```
ELF 64-bit LSB shared object, ARM aarch64
NEEDED: libmali.so.0, libstdc++.so.6, libm.so.6, libgcc_s.so.1, libc.so.6
GLIBC máx: 2.38   GLIBCXX máx: 3.4.30
strings -a ppsspp_libretro.so | grep -x 'v2\.0'  ->  v2.0
```

## Pruebas realizadas

| Prueba | Resultado |
|---|---|
| Daxter (900 frames, captura) | **OK** — título 3D real, `EXIT=0` |
| Jeanne d'Arc (600 frames) | **OK** — logo de arranque, `EXIT=0` |
| Menú de RetroArch | **OK** — captura de framebuffer con Ozone, playlist `psp` y `PPSSPP (v2.0)` |
| Rendimiento Daxter | **OK** — 15.07 → **59.51 / 59.83 / 59.73 FPS** (15/20/25 s) con GPU a 696 MHz |
| Rendimiento Burnout Legends | **OK** — **59.75 FPS** |
| Ducati Challenge, 1.19.3 standalone | **OK** — **0.85–0.92×** de velocidad, suave, con GPU 696 |
| Persistencia de config | **OK** — el lanzador carga `retroarch.cfg` de `/userdata`; el guardado escribe ahí (probado con auto-save en una copia; ya no se usa `/tmp`) |
| Portadas | **OK** — 100/100 visibles en Ozone (`Named_Boxarts`) |
| Icono en Emulators | **OK** — logo PPSSPP visible en ES Emulators (captura fb) |
| Audio | **OK** con `XDG_RUNTIME_DIR=/var/run` (ALSA → PipeWire). Sin esa variable: `Host is down` |
| PPSSPP 1.19.3 y su config | **intactos** (md5 antes/después idénticos) |
| RetroArch global | **intacto** (md5 idéntico) |

Evidencia en `screenshots/` y en
`/userdata/system/tools/ppsspp2/{screenshots,logs}/`.

## Uso

1. Menú principal → **Emulators** → **PPSSPP 2.0**.
2. Se abre RetroArch (Ozone) en **Playlists**. Bajar **3 veces** hasta `psp` y pulsar **A**.
3. En la lista, el panel derecho muestra la portada del juego seleccionado. **A** para jugar.
4. Salir con el hotkey de RetroArch + Start (el mapeo de KNULLI usa
   `hotkey`+`start`; ver `/usr/share/evmapy/psp.ppsspp.keys`).

## Limitaciones

- La interfaz es la de **RetroArch**, no la nueva UI de PPSSPP.
- El boost de GPU a 696 MHz sube consumo y temperatura; se aplica solo durante la sesión y
  se restaura al salir. Si se fuerza SIGKILL, revertir con `echo 0 > /sys/class/devfreq/gpu/min_freq`.
- Las portadas usan las imágenes `-image` de EmulationStation (capturas 480×272). Si se
  prefiere el compuesto `-mix` (portada + consola + logo), basta cambiar el origen al
  regenerar `thumbnails/psp/Named_Boxarts/`.
- **Auto-frameskip y frameskip van desactivados**: acercan el reloj a tiempo real
  (0.66–0.93× en Ducati) pero el judder es severo; para juegos pesados usar el 1.19.3.
- **`ppsspp_skip_buffer_effects = enabled` hace segfault** en este core (exit 139); dejarlo
  desactivado.
- El audio necesita `XDG_RUNTIME_DIR=/var/run` (la entrada ya lo exporta; ES lo hereda).
- Core **sin strip** (19 MB). Se puede reducir con
  `aarch64-linux-gnu-strip --strip-unneeded` (~12–14 MB).
- Sin Vulkan. GLES 3.2 vía `libmali`.
- Saves y estados **aislados**: no continúan las partidas del PPSSPP 1.19.3.
- La entrada carga `retroarch.cfg` directamente. `config_save_on_exit` está en `false`,
  así que salir no lo reescribe; **Configuration → Save Current Configuration** guarda los
  cambios en `/userdata/system/tools/ppsspp2/retroarch.cfg` y persisten tras reiniciar.
  Las opciones del core se guardan aparte en `config/core-options.cfg`.

## Desinstalar

```bash
DEVICE=root@<IP> ./scripts/uninstall.sh
```

El script guarda un backup de saves/estados en `/userdata/saves/` y elimina la carpeta,
la entrada, el icono y la entrada del `gamelist.xml`. También se puede hacer a mano:

```bash
rm -rf /userdata/system/tools/ppsspp2
rm -f "/userdata/roms/emulators/PPSSPP 2.0.sh"
rm -f "/userdata/roms/emulators/images/PPSSPP 2.0"-*.png
```

No afecta a `/usr/bin/PPSSPP`, `/usr/share/ppsspp` ni a la config del emulador viejo.

## Pendiente / siguiente paso

Si se quiere la **UI propia de PPSSPP 2.0** en esta consola, hace falta el camino B:
compilar SDL3 y portar el driver Mali fbdev de SDL2 a SDL3 (o esperar a un KNULLI con
kernel DRM). El core libretro de este documento sirve como referencia de que el JIT
ARM64 y el render GLES de 2.0 funcionan en el H700.
