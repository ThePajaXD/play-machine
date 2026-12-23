# Changelog — Play Machine (Beta)

All notable changes to **Play Machine** are documented here. The project remains in **Beta** until `v1.0.0` stable.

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
- Initial public **Beta** release with standalone offline WebKit app (`PMCH00001`, `:18183`, `ps5-linux-loader@14276a7`), modular `linux-kit/` (`01-network` .. `05-kernel-manager`), `tools/fast-transfer/`, `ps5-app/` scaffold, and CI workflows (`Validate Play Machine`, `Build Play Machine WebKit Installer`).
