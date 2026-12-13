# PPSSPP 2.0 (libretro) para Anbernic H700 / KNULLI

![PPSSPP 2.0 en Tools](screenshots/tools-icon.png)

Paquete reproducible para ejecutar **PPSSPP v2.0** como **core libretro** dentro de
RetroArch en consolas Anbernic con SoC **H700** y **KNULLI / Batocera 42** (por ejemplo
la RG40XX-H). Instala todo en una carpeta aislada, añade una entrada con icono en
**Tools** y **no toca** el PPSSPP 1.x que trae el sistema.

Probado en una **RG40XX-H** con KNULLI (Batocera 42, kernel 4.9.170, glibc 2.40,
RetroArch 1.22.2).

| | |
|---|---|
| Core | PPSSPP **v2.0** libretro (`ppsspp_libretro.so`, aarch64) |
| Rendimiento | Daxter **59.70 FPS**, Burnout Legends **59.75 FPS** |
| Portadas | **100/100** juegos con imagen en Ozone |
| Aislamiento | `/userdata/system/tools/ppsspp2/`; saves/estados propios |
| Entrada | **Tools → PPSSPP 2.0 (prueba)** con icono |
| PPSSPP viejo | **intacto** (md5 comprobado antes/después) |

---

## Por qué un core libretro y no el standalone

PPSSPP 2.0 cambió el frontend Linux de **SDL2 a SDL3**. La SDL2 de KNULLI lleva un
driver **Mali fbdev** parcheado (la consola no tiene `/dev/dri`), pero SDL3 no tiene
driver fbdev. Por eso el standalone 2.0 compila pero no puede abrir ventana en esta
consola. El **core libretro** no usa SDL: recibe el contexto GL de RetroArch y funciona.

Se pierde la UI nueva de PPSSPP, pero se gana toda la emulación 2.0 (JIT IR ARM64,
correcciones de render, soporte de firmware PSP, etc.).

Detalles técnicos del build original: [`docs/TECHNICAL.md`](docs/TECHNICAL.md).

---

## Requisitos

### Consola

- Anbernic con **Allwinner H700** (RG40XX-H, RG35XX-H, RG28XX, etc.).
- **KNULLI / Batocera 42** (kernel 4.9, `libmali`, `/dev/fb0` + `/dev/mali0`).
- RetroArch 1.22.x en `/usr/bin/retroarch`.
- SSH como `root` y ~150 MB libres en `/userdata`.
- PPSSPP 1.x standalone instalado (el proyecto no lo modifica; se usa como referencia
  para comprobar que sigue intacto).

### Host de compilación

- Linux x86_64, **sin sudo**.
- `git`, `make`, `tar`, `xz`, `curl`, `file`, `readelf`, `strings`, `python3`.
- ~2 GB libres para el toolchain (400 MB), fuente (814 MB) y objetos.
- Acceso SSH a la consola (clave o contraseña).

### Red / SSH

El repo **no incluye credenciales**. Configura una clave:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/ppsspp2-h700
ssh-copy-id -i ~/.ssh/ppsspp2-h700.pub root@<IP_DE_TU_CONSOLA>
export DEVICE=root@<IP_DE_TU_CONSOLA>
```

---

## Instalación sin compilar (release)

Si no quieres montar el toolchain ni compilar, descarga el tarball de la release
`v2.0-h700` (core ya compilado + assets + scripts):

```bash
gh release download v2.0-h700 --repo vdirienzo/ppsspp2-h700
tar xzf ppsspp2-h700-v2.0.tar.gz
cd ppsspp2-h700-v2.0

export DEVICE=root@<IP_DE_TU_CONSOLA>
./scripts/install.sh
```

También puedes descargarlo desde la pestaña **Releases** del repo. El tarball no incluye
ROMs, BIOS ni credenciales; el instalador copia el core/assets y configura la consola.

---

## Instalación rápida (compilando)

```bash
git clone https://github.com/vdirienzo/ppsspp2-h700.git
cd ppsspp2-h700
export DEVICE=root@<IP_DE_TU_CONSOLA>

./scripts/build.sh      # toolchain + fuente + core (~15-25 min la primera vez)
./scripts/install.sh    # copia y configura la consola (~1 min)
```

Al terminar: **Tools → PPSSPP 2.0 (prueba) → Playlists → `psp` → A**.

Si ya tienes el core compilado, puedes saltarte `build.sh` y hacer:

```bash
CORE=/ruta/a/ppsspp_libretro.so ASSETS=/ruta/a/ppsspp/assets ./scripts/install.sh
```

---

## Guía paso a paso (para una IA o un humano)

> Regla: no improvises rutas ni valores. Si un comando no devuelve lo esperado, para y
> consulta [Solución de problemas](#solución-de-problemas).

### 0. Comprobar la consola

```bash
export DEVICE=root@<IP_DE_TU_CONSOLA>
ssh "$DEVICE" 'uname -m; ldd --version | head -1; test -e /dev/fb0 && echo fb0; test -e /dev/mali0 && echo mali0; df -h /userdata | tail -1'
```

Esperado: `aarch64`, `2.40`, `fb0`, `mali0` y espacio libre suficiente.

### 1. Clonar el repo

```bash
git clone https://github.com/vdirienzo/ppsspp2-h700.git
cd ppsspp2-h700
```

### 2. Compilar el core

```bash
DEVICE="$DEVICE" ./scripts/build.sh
```

Esperado al final:

```
==> Verifying artifact
==> Core:   .../dist/ppsspp_libretro.so
==> Assets: .../.src/ppsspp-2.0/assets
<md5>  .../dist/ppsspp_libretro.so
```

El script descarga el toolchain Bootlin, clona PPSSPP `v2.0` con submódulos, copia las
libs Mali de la consola, aplica el workaround de X11/Vulkan y compila con
`TARGET_ARCH=arm64`.

### 3. Instalar en la consola

```bash
DEVICE="$DEVICE" ./scripts/install.sh
```

Esperado al final:

```
OK
  core:       /userdata/system/tools/ppsspp2/cores/ppsspp_libretro.so (... bytes, md5 ...)
  assets:     182 files
  playlist:   100 items
  covers:     100 files
  tools:      /userdata/roms/tools/PPSSPP 2.0 (prueba).sh
  old PPSSPP: unchanged
```

### 4. Verificar

```bash
ssh "$DEVICE" 'md5sum /userdata/system/tools/ppsspp2/cores/ppsspp_libretro.so'
ssh "$DEVICE" 'grep -E "^(config_save_on_exit|menu_driver|menu_thumbnails|playlist_right_thumbnail_mode|thumbnails_directory)" /userdata/system/tools/ppsspp2/retroarch.cfg'
ssh "$DEVICE" 'grep -E "^ppsspp_(auto_frameskip|frameskip|texture_anisotropic_filtering|internal_resolution|cpu_core) " /userdata/system/tools/ppsspp2/config/core-options.cfg'
```

Esperado:

- `config_save_on_exit = "false"` (la entrada usa una copia temporal, así que la canónica
  no se reescribe).
- `menu_driver = "ozone"`, `menu_thumbnails = "3"`, `playlist_right_thumbnail_mode = "4"`.
- `ppsspp_auto_frameskip = "disabled"`, `ppsspp_frameskip = "disabled"`,
  `ppsspp_texture_anisotropic_filtering = "disabled"`, `ppsspp_internal_resolution = "480x272"`,
  `ppsspp_cpu_core = "JIT"`.

### 5. Probar

1. Menú principal → **Tools** → **PPSSPP 2.0 (prueba)**.
2. Se abre Ozone en **Playlists**. Bajar **3 veces** hasta `psp` y pulsar **A**.
3. Elegir juego: la portada aparece a la derecha; **A** para jugar.
4. Salir con **hotkey + Start** (el mapeo de KNULLI; ver `/usr/share/evmapy/psp.ppsspp.keys`).

La entrada aplica un boost temporal de GPU (240 → 696 MHz) y lo restaura al salir.

### 6. Desinstalar (opcional)

```bash
DEVICE="$DEVICE" ./scripts/uninstall.sh
```

Guarda antes un backup de `saves/` y `states/`; el script también crea un tar en
`/userdata/saves/ppsspp2-backup-<fecha>.tar`. No toca el PPSSPP viejo.

---

## Qué hace el instalador

Crea y rellena:

```
/userdata/system/tools/ppsspp2/
├── cores/ppsspp_libretro.so
├── cores/info/ppsspp_libretro.info
├── system/PPSSPP/            # assets de v2.0 (182 ficheros)
├── config/core-options.cfg   # perfil de rendimiento
├── config/  saves/  states/  logs/  screenshots/  playlists/
├── thumbnails/psp/Named_Boxarts/   # 100 portadas
└── retroarch.cfg             # copia aislada de retroarchcustom.cfg
```

Y además:

- `/userdata/roms/tools/PPSSPP 2.0 (prueba).sh` — entrada con boost de GPU.
- `/userdata/roms/tools/images/PPSSPP 2.0 (prueba)-{image,thumb,marquee}.png` — icono.
- `/userdata/roms/tools/gamelist.xml` — asocia la entrada con el icono (merge idempotente).

El `retroarch.cfg` se genera a partir del `retroarchcustom.cfg` global, cambiando solo
las rutas de sistema/saves/estados/playlists/logs/thumbnails y los ajustes de rendimiento.
La entrada lanza RetroArch con una **copia temporal** de esa config para que RetroArch no
la reescriba.

**No modifica** `/usr/bin/PPSSPP`, `/usr/share/ppsspp`, la config del PPSSPP viejo ni
`retroarchcustom.cfg` global. El instalador compara sus md5 antes/después y aborta si algo
cambia.

---

## Uso

1. **Tools → PPSSPP 2.0 (prueba)**.
2. **Playlists → `psp`** (3 × abajo, A).
3. Elige juego; la portada se ve en el panel derecho de Ozone.
4. **A** para jugar; **hotkey + Start** para salir.

![Portadas en Ozone](screenshots/covers.png)

---

## Rendimiento

El cuello de botella no era PPSSPP: la **GPU Mali** se quedaba a **240 MHz** (mínimo)
durante el juego porque `simple_ondemand` no subía. Con `min_freq=696000000` la GPU va al
máximo y el rendimiento cambia por completo:

| Prueba | GPU 240 MHz | GPU 696 MHz |
|---|---|---|
| Daxter, pantalla de título | 15.07 FPS | **59.70 FPS** |
| Burnout Legends, título | — | **59.75 FPS** |

![Daxter a 59.70 FPS](screenshots/fps-daxter.png)

![Burnout Legends a 59.75 FPS](screenshots/fps-burnout.png)

- La entrada de Tools aplica el boost (`696 MHz`) y lo restaura al salir
  (`trap` + `wait`). Si se mata con SIGKILL, revertir con
  `echo 0 > /sys/class/devfreq/gpu/min_freq`.
- CPU: el kernel limita a **1512 MHz** (`scaling_max_freq`); `performance` no sube más.
  Se deja `schedutil`.
- Opciones del core (`config/core-options.cfg`): resolución **1x (480x272)**, filtro
  anisotrópico **off**, `lower_resolution_for_effects=Safe`, JIT, fast memory, IO fast.
- **Auto-frameskip y frameskip desactivados**: en este core libretro hacían caer la tasa
  presentada a ~15 FPS y partían la imagen.
- `video_threaded=true`, `video_vsync=true`, `video_smooth=false`.

El boost sube consumo y temperatura. Se aplica solo durante la sesión de PPSSPP. Para
quitar el boost, edita `config/tools-entry.sh` y elimina la línea
`echo 696000000 > "$GPU/min_freq"` (y el `restore_gpu` si quieres).

---

## Portadas

Se usan las imágenes que ya descargó **EmulationStation**:

```
/userdata/roms/psp/images/<juego>-image.png
```

y se copian (con fallback `-mix`, `-thumb`, `-marquee`) a lo que espera RetroArch:

```
/userdata/system/tools/ppsspp2/thumbnails/psp/Named_Boxarts/<juego>.png
```

- **100/100** juegos con imagen en la biblioteca de prueba.
- RetroArch sanea `&*/:`"<>?\|` a `_`; el script hace lo mismo.
- En el enum de playlist de RetroArch, **boxarts = 4** (3 es “títulos”), por eso
  `playlist_right_thumbnail_mode = "4"` y `menu_thumbnails = "3"`.
- Si añades ROMs, vuelve a ejecutar `./scripts/install.sh` (regenera playlist y portadas
  de forma idempotente) o, en la consola, `python3 scripts/playlist.py` +
  `python3 scripts/covers.py`.

Las portadas son las `-image` de ES (capturas 480×272). Si prefieres el compuesto `-mix`
(portada + consola + logo), cambia el orden de `SUFFIXES` en `scripts/covers.py`.

---

## Verificación (checklist)

| Comprobación | Cómo | Esperado |
|---|---|---|
| Core aarch64 | `file dist/ppsspp_libretro.so` (host) | ELF aarch64 |
| Versión | `strings -a dist/ppsspp_libretro.so \| grep -x 'v2\.0'` | `v2.0` |
| Dependencia GPU | `readelf -d dist/ppsspp_libretro.so \| grep NEEDED` | `libmali.so.0` |
| Core en consola | `md5sum .../cores/ppsspp_libretro.so` | igual que el host |
| Assets | `find .../system/PPSSPP -type f \| wc -l` | 182 |
| Playlist | `python3 -c '...'` | 100 items |
| Portadas | `find .../thumbnails -type f \| wc -l` | 100 |
| Aislamiento | `grep config_save_on_exit .../retroarch.cfg` | `"false"` |
| GPU boost | `cat /sys/class/devfreq/gpu/min_freq` durante/después | 696000000 / 0 |
| PPSSPP viejo | `md5sum /usr/bin/PPSSPP` antes/después | idéntico |
| Icono | Tools en ES | logo PPSSPP visible |

---

## Solución de problemas

**`ALSA ... Host is down` / sin audio**
La entrada exporta `XDG_RUNTIME_DIR=/var/run` (ALSA → PipeWire). Si lanzas RetroArch a
mano, expórtalo también.

**La GPU sigue a 240 MHz / FPS bajos**
Comprueba `cat /sys/class/devfreq/gpu/min_freq`. La entrada lo pone a 696000000. Si el
proceso murió con SIGKILL, ejecuta `echo 0 > /sys/class/devfreq/gpu/min_freq` y vuelve a
abrir la entrada.

**Las portadas muestran el placeholder**
Verifica `playlist_right_thumbnail_mode = "4"`, `menu_thumbnails = "3"`,
`thumbnails_directory` y que el fichero existe en `thumbnails/psp/Named_Boxarts/`.
Recuerda: **boxarts = 4**, no 3.

**El core no carga**
En la consola: `ldconfig -p | grep libmali` debe mostrar `/usr/lib64/libmali.so.0`.
El core está enlazado contra `libmali.so.0` (los `libEGL.so.1`/`libGLESv2.so.2` de KNULLI
son stubs vacíos).

**Error de build `X11/Xlib.h`**
El Makefile define `VK_USE_PLATFORM_XLIB_KHR`; los wrappers de `scripts/build.sh` añaden
`-UVK_USE_PLATFORM_XLIB_KHR`. No compiles a mano sin ellos.

**Se compiló el JIT de x86-64**
Falta `TARGET_ARCH=arm64` en la línea de comandos de `make`. El script ya lo pasa.

**El icono no aparece en Tools**
Reinicia EmulationStation o la consola; el `gamelist.xml` nuevo se lee al cargar el
sistema. Comprueba que existe `tools/images/PPSSPP 2.0 (prueba)-image.png`.

**ES arranca directamente en Tools**
No lo configura este proyecto. Si lo hiciste a mano, elimina `StartupSystem` de
`/userdata/system/configs/emulationstation/es_settings.cfg` y reinicia ES.

---

## Estructura del repositorio

```
.
├── README.md
├── LICENSE                 # GPL-2.0-or-later (texto de PPSSPP)
├── NOTICE.md               # créditos y alcance
├── Makefile                # build / install / uninstall
├── config/
│   ├── core-options.cfg    # perfil de rendimiento del core
│   ├── tools-entry.sh      # lanzador con boost de GPU + config temporal
│   └── gamelist.xml        # asociación del icono en ES
├── scripts/
│   ├── build.sh            # toolchain + fuente + core
│   ├── install.sh          # host → consola
│   ├── install-remote.sh   # configuración en la consola
│   ├── uninstall.sh
│   ├── playlist.py         # /userdata/roms/psp → psp.lpl
│   ├── covers.py           # imágenes ES → Named_Boxarts
│   └── make-icon.sh        # icono 320×200 de Tools
├── docs/
│   └── TECHNICAL.md        # notas del build original
└── screenshots/
    ├── tools-icon.png
    ├── covers.png
    ├── fps-daxter.png
    └── fps-burnout.png
```

---

## Créditos, licencia y alcance

- **PPSSPP v2.0**: © Henrik Rydgård y contribuidores, GPL-2.0-or-later.
  Fuente: <https://github.com/hrydgard/ppsspp/tree/v2.0>.
  Commit de referencia: `30ac244e064748164c2ea4a135a597761aa1ab63`.
- Toolchain: [Bootlin](https://toolchains.bootlin.com/) `aarch64--glibc--stable-2024.05-1`
  (GCC 13.3, glibc 2.39).
- Este repo contiene **scripts, configuración y documentación**; no incluye ROMs de PSP,
  BIOS, portadas descargadas ni credenciales.
- `libmali.so.0` es un blob propietario del firmware; no se redistribuye. El build lo copia
  de la propia consola.
- Los scripts y la documentación se distribuyen bajo **GPL-2.0-or-later**, igual que
  PPSSPP. Ver [`LICENSE`](LICENSE) y [`NOTICE.md`](NOTICE.md).
