# Play Machine — Step-by-Step Guide (EN)

Tested on **PS5 FW `13.60`** running **CachyOS / SteamOS PS5** (`linux-ps5 7.3.3-1`).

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
Disables MT7921 Wi-Fi power saving, disables random MAC scanning, sets IPv4 preference in `/etc/gai.conf`, and optionally hardens a NetworkManager profile:

```bash
sudo ./linux-kit/install.sh --dry-run --module network -- --profile "YourHotspot"
sudo ./linux-kit/install.sh --module network -- --profile "YourHotspot" --dns 1.1.1.1,8.8.8.8
```

> **Known Gaming Mode fix:** If Steam starts before your hotspot connects and gets stuck on `0.0.0.0:80` / `0.0.0.0:0` in `~/.local/share/Steam/logs/connection_log.txt`, restart the `steam` process in Gaming Mode.

### System (`02-system.sh`)
Enables `fstrim.timer`, configures `zram0` (`zstd`, 50% RAM), sets CPU scaling governor to `performance`, applies stable `sysctl` limits, caps journal size, and adds `IgnorePkg = linux-ps5` in `/etc/pacman.conf`.

### DualSense (`03-dualsense.sh`)
Installs `/etc/udev/rules.d/70-ps5-dualsense.rules` and runs `bluetoothctl trust` on paired DualSense controllers (or pass `--mac AA:BB:CC:DD:EE:FF`).

### Gaming Stack (`04-gaming.sh`)
Installs pinned `Decky Loader v4.0.0` (backing up any existing `PluginLoader`), latest `Panel de Control` (`root:root`), and latest `GE-Proton11` from GitHub API with SHA-512 verification when available.

### Safe Kernel Manager (`05-kernel-manager.sh`)
`repo.etawen.dev` can experience HTTP `525` outages. This module downloads `linux-ps5-*.pkg.tar.zst` directly from GitHub releases (`ps5-linux/ps5-linux-patches`), verifies **SHA-256**, backs up `/boot/efi/{bzImage,initrd.img,cmdline.txt}`, runs `pacman -U --ask 4`, rebuilds `initrd` via `mkinitcpio`, copies `bzImage` + `initrd.img` to `/boot/efi/`, and calls `sync`.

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
