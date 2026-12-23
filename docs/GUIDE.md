# Play Machine — Step-by-Step Guide (EN)

Tested on **PS5 FW `13.60`** running **CachyOS / SteamOS PS5** (`kernel-7.3.3-770c0a6`).

## 1. Web Launcher (`web-launcher/`)

Play Machine provides its own minimal dark UI (`index.html`, `style.css`, `app.js`) without bundling third-party exploits or binaries.

```bash
# Preview what will be fetched
./web-launcher/setup-upstream.sh --dry-run

# Clone upstream repositories into web-launcher/upstream/ (git-ignored)
./web-launcher/setup-upstream.sh
```

To wire your local loader build to the **Boot Linux** button, add `web-launcher/upstream/adapter.js` exposing:

```js
window.PlayMachineAdapter = {
  async boot({ onProgress }) {
    onProgress("Running upstream loader...", 85);
    // call your local upstream entrypoint here
  },
};
```

## 2. Linux Kit (`linux-kit/`)

Always preview with `--dry-run` before modifying the system.

### Network (`01-network.sh`)
Disables MT7921 Wi-Fi power saving, disables random MAC scanning, sets IPv4 preference in `/etc/gai.conf`, enables a non-blocking `NetworkManager-wait-online` cap (`6s` by default so Steam does not race ahead of Wi-Fi and stall on `0.0.0.0:80`, without blocking offline boot), and optionally sets wireless regulatory domain (`--regdom`) and hardens a NetworkManager profile:

```bash
sudo ./linux-kit/install.sh --dry-run --module network -- --profile "YourHotspot" --regdom CL
sudo ./linux-kit/install.sh --module network -- --profile "YourHotspot" --dns 1.1.1.1,8.8.8.8 --wait-online-cap 6
```

### System (`02-system.sh`)
Enables `fstrim.timer`, fixes the `ps5-zram.service` ordering cycle (or configures `zram-generator.conf` when `ps5-zram.service` is absent), sets CPU scaling governor to `performance`, applies stable `sysctl` limits, caps journal size (`100M`), adds `IgnorePkg = linux-ps5`, fixes USB SSD udev ordering so `read_ahead_kb=256` + `mq-deadline` actually apply, silences `xdg-desktop-portal-gtk` crash-loops in Gaming Mode (`ConditionEnvironment=DISPLAY`), and installs an `ananicy-cpp` rule giving `fossilize_replay` `oom_score_adj=500`.

Pass `--swapfile 8G` to create a low-priority (`pri=-10`) SSD fallback swapfile behind `zram0` (`pri=100`) — strongly recommended on `10.5 GiB` RAM setups to prevent OOM freezes during Steam Vulkan shader pre-caching (e.g., RDR2).

### DualSense (`03-dualsense.sh`)
Installs `/etc/udev/rules.d/70-ps5-dualsense.rules`, blocks phantom BT interfaces (`99-ps5-bt-no-phantom.rules`), enables `UserspaceHID=true`, and runs `bluetoothctl trust` on paired DualSense controllers (or pass `--mac AA:BB:CC:DD:EE:FF`).

### Gaming Stack (`04-gaming.sh`)
Installs pinned `Decky Loader v4.0.0` (backing up any existing `PluginLoader`), latest `Panel de Control` (`root:root`, extracted with built-in Python `zipfile` — no `unzip` required), latest `GE-Proton11` with SHA-512 verification, Gamescope `--rt`, upstream `ps5-display.lua` (`ps5_srgb_override` to prevent `BT2020_RGB` black screens), PipeWire `48 kHz / 256` low-latency audio, and caps `unShaderBackgroundProcessingThreads 4`.

Optional flags:
- `--steamos-ui` — enables `-steamos3 -steampal` (**post-OOBE only**; upstream `ps5-linux-image` warns `-steamos3` breaks initial OOBE on fresh CachyOS installs due to missing `atomupd`).
- `--rgb-8bit` / `--enable-vrr` / `--vram-hex 0x100000000` — 8-bit RGB SDR (`max_bpc=8`), FreeSync VRR (`hdmi.vrr=1`), and `4 GiB` VRAM sizing.
- `--enable-s3` — enables **S3 Rest Mode** on `kernel-7.3.3-770c0a6+` (`S3_RESUME_ENABLED=1 mem_sleep_default=deep`, `AllowSuspend=yes`, `HandleSuspendKey=suspend`, plus post-resume hooks for `dp-link-lock` and `mt7921e`). *(Note for PS5 Fat `IW620` Wi-Fi: ensure `ps5-linux-mwifiex` includes the S3 resume patch `moal.ps5_rest_fw_delay_ms=10000`.)*

### Safe Kernel Manager (`05-kernel-manager.sh`)
`repo.etawen.dev` can experience HTTP `525` outages. This module downloads `linux-ps5-*.pkg.tar.zst` directly from GitHub releases (`ps5-linux/ps5-linux-patches`), verifies **SHA-256**, backs up `/boot/efi/{bzImage,initrd.img,cmdline.txt}`, runs `pacman -U --ask 4`, skips redundant `mkinitcpio` if package `post_install` already deployed the matching kernel & initrd (otherwise rebuilds and copies atomically), and calls `sync`.

```bash
sudo ./linux-kit/modules/05-kernel-manager.sh --dry-run
sudo ./linux-kit/modules/05-kernel-manager.sh
# Rollback boot files if needed:
sudo ./linux-kit/modules/05-kernel-manager.sh --rollback <old-kernel-version>
```

## 3. Fast Transfer (`tools/fast-transfer/`)

Survives brief Gigabit Ethernet `link down/up` flaps on the PS5 `mts` driver by resuming from the exact `.part` byte offset.

```bash
# On PS5 (receiver)
./tools/fast-transfer/fast-transfer.sh serve --port 9191 --dest /home/steam/Downloads

# On PC (sender)
./tools/fast-transfer/fast-transfer.sh send --host 192.168.1.100 --port 9191 --file /path/to/archive.tar.zst
```
