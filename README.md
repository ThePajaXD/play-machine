<p align="center">
  <img src="assets/icon-dark.svg" width="96" height="96" alt="PS Machine icon">
</p>

<h1 align="center">PS Machine <sup>Beta</sup></h1>

<p align="center">
  <strong>Beta</strong> — Modular, stability-first kit for running <strong>CachyOS / SteamOS</strong> on PS5 (FW <code>13.60</code> · kernel <code>7.3.3-ec8fd5c</code> · S3 Rest Mode · GPU Mode-2 Reset).<br>
  <strong>English</strong> · <a href="README.es.md">Español</a> · <a href="CHANGELOG.md">Changelog</a> · <a href="docs/LITEJB_FLOW.md">LiteJB Flow</a> · <a href="docs/SPEC.md">Spec</a> · <a href="docs/GUIDE.md">Guide</a> · <a href="CONTRIBUTING.md">Contributing</a> · <a href="docs/CREDITS.md">Credits</a>
</p>

---

<p align="center">
  <img src="assets/ps5-homescreen-pmch00001.jpg" width="840" alt="PS Machine (PMCH00001) on the PS5 Home Screen">
</p>

## What is included

| Path | Purpose |
| --- | --- |
| `webkit-installer/` | Standalone 100% offline PS5 WebKit app (`PMCH00001`, port `:18183`, FW `3.00–13.60`) with bundled `ps5-linux-loader@14276a7`, anti-kernel-panic guard, and zero collision with `WKAL00001` (`:18181`) or `/data/ps5_autoloader/autoload.txt`. |
| `web-launcher/` | Minimal dark Big Picture boot UI (1 launch button + status bar) + `setup-upstream.sh` to fetch upstream loaders locally (no binaries or exploits committed). |
| `ps5-app/` | Clean-room PS5 app layout (`PPSA99100`), `icon0.png` (`512×512`), `pic0.png`/`pic1.png` (`1920×1080`), C stub, `Makefile`, and `pack-ftp.sh` FTP bundle generator. |
| `linux-kit/` | Idempotent shell modules with `--dry-run`, automatic backup, and `--rollback`: MT7921/IPv4 network (`nm-online 6s` cap, `--regdom`), system tuning (`fstrim`, `zram0 zstd`, optional `--swapfile 8G` + `ananicy` anti-OOM for `fossilize_replay`, USB SSD `256 KB` udev fix, `IgnorePkg`), DualSense auto-trust, gaming stack (`Decky v4.0.0`, `Panel de Control v0.118.1+`, `GE-Proton11`, `ps5-display.lua` sRGB guard, opt-in `--enable-s3` & `--steamos-ui`), and SHA-256 verified GitHub kernel manager. |
| `tools/fast-transfer/` | Direct Gigabit `PC → PS5` TCP transfer with byte-offset auto-resume for `mts` link flaps. |
| `docs/` | Bilingual documentation (`README.md`, `README.es.md`, step-by-step guides, and credits). |

## Quick Start

```bash
# 1. Fetch upstream boot loaders locally (never committed to this repo)
./web-launcher/setup-upstream.sh --dry-run
./web-launcher/setup-upstream.sh

# 2. Preview linux-kit changes safely on PS5
sudo ./linux-kit/install.sh --dry-run --all

# 3. Apply the production-tested stack
sudo ./linux-kit/install.sh --all

# 4. Upgrade kernel safely from GitHub releases (SHA-256 verified + /boot/efi backup)
sudo ./linux-kit/install.sh --dry-run --module kernel-manager
sudo ./linux-kit/install.sh --module kernel-manager

# 5. Optional v0.5.x stability add-ons (SSD fallback swapfile, fast cold boot, S3 Rest Mode, boot splash)
sudo ./linux-kit/modules/02-system.sh --swapfile 8G --fast-boot
sudo ./linux-kit/modules/04-gaming.sh --rgb-8bit --enable-vrr --enable-s3 --boot-splash
```

## Rollback

```bash
sudo ./linux-kit/install.sh --rollback <backup-id>
sudo ./linux-kit/modules/05-kernel-manager.sh --rollback <old-kernel-version>
```

## Verified Hardware Baseline

> **Note:** This entire configuration (`webkit-installer/` + `linux-kit/`, including Decky Loader, Panel de Control, Gamescope `--rt`, PipeWire `256` low-latency audio, and `4 GiB` VRAM) was validated on a **PS5 Base `CFI-1215A 01X` (FW `13.60`, MediaTek `MT7921`)**. Every module is open and freely customizable via `--skip-*` flags and environment variables so anyone can adapt it to other PS5 revisions (Fat `IW620`, Slim, Pro `MT7925`) or personal preferences.

- **PS5 Model / FW:** `CFI-1215A 01X` · `13.60` · **WebKit App:** `PMCH00001` (`:18183`, `ps5-linux-loader@14276a7`, automatic Orbis → Linux BT pairing export)
- **OS / Kernel:** CachyOS/SteamOS PS5 · `7.3.3-ec8fd5c` (`ps5-linux/ps5-linux-patches`, PR `#98` USB-C post-S3, `#99` S3 wake FW `3.00–13.60`, `#101` GPU Mode-2 reset/recovery, `#102` clean S3 suspend without IRQ warnings, `#103` Pro USB-C hotplug) · **`9.6s`** Linux boot (`2.7s` kernel), **`27.6s`** Gamescope `1440p@120Hz`, **`33.0s`** Steam menu online
- **Memory / Swap:** `4 GiB` VRAM (`/boot/efi/vram.txt = 0x100000000`), `kho=off` (`CmaTotal=0`), `~10.5 GiB` RAM, `7 GiB` `zram0` (`zstd`, `pri=100`) + `8 GiB` SSD fallback `/swapfile` (`pri=-10`) + `ananicy-cpp` `fossilize_replay` (`oom_score_adj=500`)
- **GPU / Vulkan:** `RADV GFX1013`, `Mesa 26.2.7`, `Vulkan 1.4.354`, `ps5-display.lua` (`ps5_srgb_override`)
- **Wi-Fi / Audio:** `MEDIATEK MT7921` (`wlp64s0f7`, `systemd-resolved` stub `127.0.0.53`, `autoconnect-retries=0`), `PipeWire 1.6.11` (`48 kHz / 256` = `5.3 ms`, `SCHED_FIFO`)
- **Gaming:** `Decky Loader v4.0.0`, `PS5 Hardware Control v2.1.0`, `Panel de Control v0.119.0`, `GE-Proton11`, Gamescope `1440p @ 120 Hz` 8-bit RGB SDR (`--rt`, `hdmi.vrr=1` FreeSync `40–144 Hz`)

## License & Disclaimer

Created by **`@ThePajaXD`**. Original UI, branding, icon, scripts, and docs are released under the **MIT License** ([LICENSE](LICENSE)).
No proprietary firmware, exploits, or binaries are distributed here. **PS Machine** is an independent community project and is not affiliated with Valve or Sony.
