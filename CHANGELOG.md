# Changelog — PS Machine (Beta)

All notable changes to **PS Machine** are documented here. The project remains in **Beta** until `v1.0.0` stable.

## `v0.5.2 (Beta)` — 2026-12-25
### Added
- **Validated on `kernel-7.3.3-ec8fd5c` + `Panel de Control v0.119.0`:** verified real hardware boot (`9.6s` Linux, `27.6s` Gamescope `1440p@120Hz`, `33.0s` Steam menu `Logged On`, `0` failed units, `0` ordering cycles), upstream PR `#101` (PS5 GPU Mode-2 reset/recovery), `#102` (zero S3 suspend IRQ warnings), and `#103` (PS5 Pro USB-C hotplug).

### Fixed
- **Permanent fix for Steam `0.0.0.0:0` offline boot race & `-6s` boot-to-menu (`01-network.sh`):** links `/etc/resolv.conf` to `/run/systemd/resolve/stub-resolv.conf` (`127.0.0.53`) when `systemd-resolved` is active and sets `connection.autoconnect-retries 0` on configured Wi-Fi profiles, eliminating the need to block `tty1`/Gamescope waiting on DHCP.
- **Zero `kexec` fallback to Orbis (`02-system.sh`, `04-gaming.sh`, `05-kernel-manager.sh`):** replaced the 45s deferred `ps5-kexec-load.timer` with non-blocking parallel `ps5-kexec-load.service` (`Type=simple`) plus `ps5-kexec-ensure.service` in `reboot.target`, hardened `0644 root:root` permissions on `kexec.conf`, and automatically refreshed preloaded `kexec` after kernel upgrades/rollbacks or `cmdline.txt` edits (`05-kernel-manager.sh`, `02-system.sh`, `04-gaming.sh`).
- **Reclaim ~1.1–1.5 GiB GPU-usable RAM (`02-system.sh --fast-boot`):** adds `kho=off` to `/boot/efi/cmdline.txt` (upstream `ps5-linux-patches#91`), freeing KHO scratch CMA for `amdgpu`/TTM buffers.
- **Steam BIOS update prompt & journald cap (`02-system.sh`, `04-gaming.sh`):** `jupiter-biosupdate` stub now returns `exit 0` (eliminating false BIOS update notices in Steam), journald cap moved to `zz-ps-machine.conf` (wins over distro `size.conf`), `dp-link-lock` polls every `0.1s` (`seq 300`), and legacy PipeWire config migrates cleanly.
- **Docs & snapshot sync:** renamed snapshot rule to `65-ps5-storage.rules` and updated `webkit-installer/README.md` artifact names to `v1.1.1`.

## `v0.5.1 (Beta)` — 2026-12-23
### Changed
- **Minimal Console Boot UI (`WebKit v1.1.1`, `PMCH00001` `:18183`):** flat `#0b0e14` boot screen with centered `184×184` PS Machine SVG logo, `PS MACHINE` wordmark, and `340×6px` progress slider (diagnostics/guard appear only on warning or error).

## `v0.5.0 (Beta)` — 2026-12-23
### Changed
- **Project rebrand → `PS Machine` (`ThePajaXD/ps-machine`):** renamed repository, documentation, `linux-kit/` paths, splash/startup generators (`P S   M A C H I N E`), and WebKit installer (`v1.1.0`: `PSMachine_WebKit_v1.1.0.elf`, `ps-machine-webkit-host_v1.1.0.py`, `titleName: "PS Machine"`).
- **Preserved PS5 isolation:** kept Title ID `PMCH00001` and local port `:18183` unchanged for zero collision with `WKAL00001` (`:18181`) or `/data/ps5_autoloader/autoload.txt`.

## `v0.4.1 (Beta)` — 2026-12-23
### Added
- **Boot Splash & Steam Startup Screen (`linux-kit/modules/04-gaming.sh --boot-splash`):** validated on real PS5 (`kernel 2.37s`, `11.39s` total, `0` failed units):
  - Plymouth `ps-machine` theme with all required `two-step` PNG assets (avoiding silent `bgrt` fallback), supersampled `520×340` logo+wordmark (`linux-kit/tools/gen-plymouth-watermark.py`), and `UseFirmwareBackground=false`.
  - Silent `tty1` (`~/.hushlogin`, `--noissue`, `After=dp-link-lock.service`), `plymouth quit --retain-splash` handoff to Gamescope, and silent `cmdline.txt` (`plymouth.ignore-serial-consoles`, no `console=tty0`).
  - Native 60 FPS `1080p` VP9+Opus Steam startup movie generator (`linux-kit/tools/gen-startup-movie.py`) creating `deck_startup.webm` + `steam_os_startup.webm` symlink (`sessionPlayed=true`).
- **Seamless Gaming Mode ↔ Desktop Steam sync (`04-gaming.sh --steamos-ui`):** adds user `~/.local/share/applications/steam.desktop` `-steamos3` override (avoids Steam re-updating on mode switch) and MIT `steamos-update` / `jupiter-biosupdate` stubs (`exit 7`) silencing Gaming Mode update errors on rolling-release CachyOS.
- **Cold-boot speedup (`linux-kit/modules/02-system.sh --fast-boot`):** validated on real PS5 (`kernel 11.14s → 2.37s`, `multi-user.target 23.32s → 10.22s`, Gamescope 1440p@120Hz `42.96s → 30.04s`, `0` failed units):
  - Slim `autodetect` initrd (`53M → 12.1M`, dropping `603` unused GPU firmwares and `125` unneeded modules) with automatic `/boot/efi/backup-<kver>-full-initrd/` backup and `>2 MB` safety guard.
  - Non-blocking `Type=simple` overrides for `ps5-bt-quiet.service`, `bt-connectable.service`, and `ps5-auto-restore.service` (unblocks `getty@tty1.service` and `multi-user.target`).
  - Deferred `ps5-kexec-load.timer` (`OnBootSec=45s`) to eliminate USB SSD boot I/O contention.

### Fixed
- **USB SSD udev rule priority (`02-system.sh`):** moved storage tuning to `/etc/udev/rules.d/65-ps5-storage.rules` (after `60-persistent-storage.rules`, matching `SUBSYSTEMS=="usb"`) so `rotational=0`, `mq-deadline`, and `read_ahead_kb=256` persist reliably across cold boots even on USB-SATA bridges reporting `ID_BUS=ata`.
- **Non-blocking `bt-connectable.service` (`03-dualsense.sh`):** switched from `Type=oneshot` to `Type=simple` by default so Bluetooth polling never delays `multi-user.target`.

## `v0.4.0 (Beta)` — 2026-12-23
### Added
- **S3 Rest Mode (`linux-kit/modules/04-gaming.sh --enable-s3`):** opt-in S3 configuration validated on `kernel-7.3.3-770c0a6` (upstream PR `#98` USB-C VBUS post-S3 + PR `#99` S3 wake for FW `3.00–13.60`), including `S3_RESUME_ENABLED=1 mem_sleep_default=deep`, `AllowSuspend=yes`, `HandleSuspendKey=suspend`, and post-resume hooks (`98-ps5-dp-link-lock-resume.sh` and `99-ps5-mt7921-resume.sh`).
- **Anti-OOM shader compilation hardening (`02-system.sh`, `04-gaming.sh`):**
  - Optional SSD fallback swapfile (`--swapfile 8G`, `pri=-10` behind `zram0` `pri=100`) to eliminate OOM freezes when Steam spawns parallel `fossilize_replay` workers on heavy DX12/Vulkan titles (e.g., RDR2).
  - `ananicy-cpp` rule (`99-ps5-fossilize-oom.rules`) assigning `oom_score_adj: 500` to `fossilize_replay` so Steam/Gamescope stay protected.
  - Background shader thread cap (`unShaderBackgroundProcessingThreads 4` in `steam_dev.cfg`, customizable via `--shader-threads`).
- **Upstream sRGB DRM guard (`04-gaming.sh`):** installs `ps5-display.lua` (`ps5_srgb_override` from `ps5-linux/ps5-linux-image`) into `~/.config/gamescope/scripts/` to prevent `BT2020_RGB` black screens on the PS5 DP→HDMI bridge.
- **Network startup & regdom (`01-network.sh`):** non-blocking `NetworkManager-wait-online` cap (`6s` default via `--wait-online-cap`, `--skip-wait-online`) preventing Steam `0.0.0.0:80` offline races without blocking offline boots, plus optional `--regdom <CC>`.

### Fixed
- **Fresh CachyOS OOBE protection (`04-gaming.sh`):** made `-steamos3 -steampal` opt-in (`--steamos-ui`, post-OOBE only) following upstream `ps5-linux-image` guidance that `-steamos3` stalls initial OOBE on `atomupd`.
- **Panel de Control extraction without `unzip` (`04-gaming.sh`):** switched zip extraction to built-in Python `zipfile` preserving Unix permission bits (tested with `Panel de Control v0.118.1`).
- **USB SSD udev rule ordering (`02-system.sh`, `snapshot/etc/60-ps5-storage.rules`):** fixed rule ordering (`59-ssd-rotational.rules` before `60-ps5-storage.rules` + `ENV{ID_BUS}=="usb"` match) so `read_ahead_kb=256` and `mq-deadline` actually apply.
- **Zero failed systemd units in Gaming Mode (`02-system.sh`):** added `ConditionEnvironment=DISPLAY` drop-in for `xdg-desktop-portal-gtk.service` (eliminates boot crash-loop while keeping Desktop Mode intact).
- **Avoid conflicting `zram-generator.conf` (`02-system.sh`):** skips generating `zram-generator.conf` when `ps5-zram.service` is already present.
- **Avoid duplicate `mkinitcpio` (`05-kernel-manager.sh`):** skips redundant initrd rebuild when the `linux-ps5` package `post_install` already deployed matching `/boot/efi/bzImage` and `/boot/efi/initrd.img`.

## `v0.3.0 (Beta)` — 2026-12-23
- Initial public **Beta** release with standalone offline WebKit app (`PMCH00001`, `:18183`, `ps5-linux-loader@14276a7`), modular `linux-kit/` (`01-network` .. `05-kernel-manager`), `tools/fast-transfer/`, `ps5-app/` scaffold, and CI workflows (`Validate PS Machine`, `Build PS Machine WebKit Installer`).
