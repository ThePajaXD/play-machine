<p align="center">
  <img src="assets/icon-dark.svg" width="96" height="96" alt="Ícono de Play Machine">
</p>

<h1 align="center">Play Machine <sup>Beta</sup></h1>

<p align="center">
  <strong>Beta</strong> — Kit modular enfocado en estabilidad real para <strong>CachyOS / SteamOS</strong> en PS5 (FW <code>13.60</code> · kernel <code>7.3.3-361baee</code>).<br>
  <a href="README.md">English</a> · <strong>Español</strong> · <a href="docs/LITEJB_FLOW.es.md">Flujo LiteJB</a> · <a href="docs/VISION_AIO.es.md">Visión USB</a> · <a href="docs/SPEC.es.md">Especificación</a> · <a href="docs/GUIDE.es.md">Guía</a> · <a href="CONTRIBUTING.md">Contribuir</a> · <a href="docs/CREDITS.md">Créditos</a>
</p>

---

<p align="center">
  <img src="assets/ps5-homescreen-pmch00001.jpg" width="840" alt="Play Machine (PMCH00001) en la pantalla principal de PS5">
</p>

## Qué incluye

| Ruta | Propósito |
| --- | --- |
| `webkit-installer/` | App WebKit 100% offline dedicada para PS5 (`PMCH00001`, puerto `:18183`, FW `3.00–13.60`) con `ps5-linux-loader@14276a7` embebido, guardia anti-kernel-panic y cero colisión con `WKAL00001` (`:18181`) ni `/data/ps5_autoloader/autoload.txt`. |
| `web-launcher/` | UI oscura minimalista estilo Big Picture (1 botón de arranque + barra de estado) + `setup-upstream.sh` que descarga loaders upstream en local (sin subir binarios ni exploits). |
| `ps5-app/` | Scaffold limpio de app PS5 (`PPSA99100`), `icon0.png` (`512×512`), `pic0.png`/`pic1.png` (`1920×1080`), stub en C, `Makefile` y `pack-ftp.sh` para subir por FTP. |
| `linux-kit/` | Módulos idempotentes con `--dry-run`, respaldo automático y `--rollback`: red MT7921/IPv4, sistema (`fstrim`, `zram0 zstd`, `performance`, `IgnorePkg`), DualSense auto-trust, stack gaming (`Decky v4.0.0`, `Panel de Control`, `GE-Proton11`) y gestor seguro de kernel desde GitHub con SHA-256. |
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
```

## Rollback

```bash
sudo ./linux-kit/install.sh --rollback <backup-id>
sudo ./linux-kit/modules/05-kernel-manager.sh --rollback <version-kernel-anterior>
```

## Base real verificada

> **Nota:** Toda esta configuración (`webkit-installer/` + `linux-kit/`, incluyendo Decky Loader, Panel de Control, Gamescope `--rt`, audio PipeWire `256` baja latencia y `4 GiB` VRAM) fue probada en una **PS5 Base `CFI-1215A 01X` (FW `13.60`, MediaTek `MT7921`)**. Todos los módulos quedan abiertos y libres de ajustar mediante flags `--skip-*` o variables de entorno para adaptarlos a otras revisiones de PS5 (Fat `IW620`, Slim, Pro `MT7925`) o preferencias personales.

- **Modelo / FW PS5:** `CFI-1215A 01X` · `13.60` · **App WebKit:** `PMCH00001` (`:18183`, `ps5-linux-loader@14276a7`, exportación automática de emparejamientos BT Orbis → Linux)
- **SO / Kernel:** CachyOS/SteamOS PS5 · `7.3.3-361baee` (`ps5-linux/ps5-linux-patches`)
- **GPU / Vulkan / VRAM:** `RADV GFX1013`, `Mesa 26.2.7`, `Vulkan 1.4.354`, `4 GiB` VRAM (`/boot/efi/vram.txt = 0x100000000`, recomendado para AAA como RDR2)
- **Red / Audio:** `MEDIATEK MT7921` (`wlp64s0f7`), `PipeWire 1.6.11` (`48 kHz / 256` = `5.3 ms`)
- **Gaming:** `Decky Loader v4.0.0`, `Panel de Control`, `GE-Proton11`, Gamescope `1440p @ 120 Hz` 8-bit RGB SDR (`--rt`, `-steamos3 -steampal`, `hdmi.vrr=1` FreeSync `40–144 Hz`)

## Licencia y aviso

Creado por **`@ThePajaXD`**. La interfaz, marca, ícono, scripts y documentación propios se distribuyen bajo licencia **MIT** ([LICENSE](LICENSE)).
Este repositorio no incluye firmware propietario, exploits ni binarios de terceros. **Play Machine** es un proyecto independiente sin afiliación con Valve ni Sony.
