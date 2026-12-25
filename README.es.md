<p align="center">
  <img src="assets/icon-dark.svg" width="96" height="96" alt="Ícono de PS Machine">
</p>

<h1 align="center">PS Machine <sup>Beta</sup></h1>

<p align="center">
  <strong>Beta</strong> — Kit modular enfocado en estabilidad real para <strong>CachyOS / SteamOS</strong> en PS5 (FW <code>13.60</code> · kernel <code>7.3.3-ec8fd5c</code> · Modo Reposo S3 · GPU Mode-2 Reset).<br>
  <a href="README.md">English</a> · <strong>Español</strong> · <a href="CHANGELOG.md">Cambios</a> · <a href="docs/LITEJB_FLOW.es.md">Flujo LiteJB</a> · <a href="docs/VISION_AIO.es.md">Visión USB</a> · <a href="docs/SPEC.es.md">Especificación</a> · <a href="docs/GUIDE.es.md">Guía</a> · <a href="CONTRIBUTING.md">Contribuir</a> · <a href="docs/CREDITS.md">Créditos</a>
</p>

---

<p align="center">
  <img src="assets/ps5-homescreen-pmch00001.jpg" width="840" alt="PS Machine (PMCH00001) en la pantalla principal de PS5">
</p>

## Qué incluye

| Ruta | Propósito |
| --- | --- |
| `webkit-installer/` | App WebKit 100% offline dedicada para PS5 (`PMCH00001`, puerto `:18183`, FW `3.00–13.60`) con `ps5-linux-loader@14276a7` embebido, guardia anti-kernel-panic y cero colisión con `WKAL00001` (`:18181`) ni `/data/ps5_autoloader/autoload.txt`. |
| `web-launcher/` | UI oscura minimalista estilo Big Picture (1 botón de arranque + barra de estado) + `setup-upstream.sh` que descarga loaders upstream en local (sin subir binarios ni exploits). |
| `ps5-app/` | Scaffold limpio de app PS5 (`PPSA99100`), `icon0.png` (`512×512`), `pic0.png`/`pic1.png` (`1920×1080`), stub en C, `Makefile` y `pack-ftp.sh` para subir por FTP. |
| `linux-kit/` | Módulos idempotentes con `--dry-run`, respaldo automático y `--rollback`: red MT7921/IPv4 (`nm-online 6s`, `--regdom`), sistema (`fstrim`, `zram0 zstd`, `--swapfile 8G` opcional + `ananicy` anti-OOM para `fossilize_replay`, fix udev SSD `256 KB`, `IgnorePkg`), DualSense auto-trust, stack gaming (`Decky v4.0.0`, `Panel de Control v0.118.1+`, `GE-Proton11`, `ps5-display.lua` sRGB, `--enable-s3` y `--steamos-ui` opt-in) y gestor seguro de kernel desde GitHub con SHA-256. |
| `tools/fast-transfer/` | Transferencia Gigabit directa `PC → PS5` con auto-reanudación por byte ante parpadeos `link down/up` del driver `mts`. |
| `docs/` | Documentación bilingüe (`README.md`, `README.es.md`, guías paso a paso y créditos). |

## Inicio rápido

```bash
# 1. Descargar loaders upstream en local (nunca se suben al repo)
./web-launcher/setup-upstream.sh --dry-run
./web-launcher/setup-upstream.sh

# 2. Previsualizar cambios en la PS5 sin modificar nada
sudo ./linux-kit/install.sh --dry-run --all

# 3. Aplicar la configuración probada en producción
sudo ./linux-kit/install.sh --all

# 4. Actualizar kernel de forma segura desde GitHub (SHA-256 + backup /boot/efi)
sudo ./linux-kit/install.sh --dry-run --module kernel-manager
sudo ./linux-kit/install.sh --module kernel-manager

# 5. Extras opcionales de estabilidad v0.5.x (swapfile de respaldo, arranque rápido, Modo Reposo S3, boot splash)
sudo ./linux-kit/modules/02-system.sh --swapfile 8G --fast-boot
sudo ./linux-kit/modules/04-gaming.sh --rgb-8bit --enable-vrr --enable-s3 --boot-splash
```

## Rollback

```bash
sudo ./linux-kit/install.sh --rollback <backup-id>
sudo ./linux-kit/modules/05-kernel-manager.sh --rollback <version-kernel-anterior>
```

## Base real verificada

> **Nota:** Toda esta configuración (`webkit-installer/` + `linux-kit/`, incluyendo Decky Loader, Panel de Control, Gamescope `--rt`, audio PipeWire `256` baja latencia y `4 GiB` VRAM) fue probada en una **PS5 Base `CFI-1215A 01X` (FW `13.60`, MediaTek `MT7921`)**. Todos los módulos quedan abiertos y libres de ajustar mediante flags `--skip-*` o variables de entorno para adaptarlos a otras revisiones de PS5 (Fat `IW620`, Slim, Pro `MT7925`) o preferencias personales.

- **Modelo / FW PS5:** `CFI-1215A 01X` · `13.60` · **App WebKit:** `PMCH00001` (`:18183`, `ps5-linux-loader@14276a7`, exportación automática de emparejamientos BT Orbis → Linux)
- **SO / Kernel:** CachyOS/SteamOS PS5 · `7.3.3-ec8fd5c` (`ps5-linux/ps5-linux-patches`, PR `#98` USB-C post-S3, `#99` wake S3 FW `3.00–13.60`, `#101` GPU reset/recovery Mode-2, `#102` S3 limpio sin warnings IRQ, `#103` USB-C Pro) · **`9.6s`** Linux (`2.7s` kernel), **`27.6s`** Gamescope `1440p@120Hz`, **`33.0s`** menú Steam online
- **Memoria / Swap:** `4 GiB` VRAM (`/boot/efi/vram.txt = 0x100000000`), `kho=off` (`CmaTotal=0`), `~10.5 GiB` RAM, `7 GiB` `zram0` (`zstd`, `pri=100`) + `/swapfile` respaldo `8 GiB` en SSD (`pri=-10`) + `ananicy-cpp` `fossilize_replay` (`oom_score_adj=500`)
- **GPU / Vulkan:** `RADV GFX1013`, `Mesa 26.2.7`, `Vulkan 1.4.354`, `ps5-display.lua` (`ps5_srgb_override`)
- **Red / Audio:** `MEDIATEK MT7921` (`wlp64s0f7`, stub `systemd-resolved` `127.0.0.53`, `autoconnect-retries=0`), `PipeWire 1.6.11` (`48 kHz / 256` = `5.3 ms`, `SCHED_FIFO`)
- **Gaming:** `Decky Loader v4.0.0`, `PS5 Hardware Control v2.1.0`, `Panel de Control v0.119.0`, `GE-Proton11`, Gamescope `1440p @ 120 Hz` 8-bit RGB SDR (`--rt`, `hdmi.vrr=1` FreeSync `40–144 Hz`)

## Licencia y aviso

Creado por **`@ThePajaXD`**. La interfaz, marca, ícono, scripts y documentación propios se distribuyen bajo licencia **MIT** ([LICENSE](LICENSE)).
Este repositorio no incluye firmware propietario, exploits ni binarios de terceros. **PS Machine** es un proyecto independiente sin afiliación con Valve ni Sony.
