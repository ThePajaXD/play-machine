# Play Machine — Primary YouTube-Free Flow (`PS5-LiteJB` → Linux)

**Play Machine** prioritizes a **YouTube-independent** boot path built around the offline homescreen pattern of [`Edigax/PS5-LiteJB`](https://github.com/Edigax/PS5-LiteJB) (no exploits or third-party binaries are bundled in this repo).

## Why `PS5-LiteJB` over YouTube (`Y2JB`)

- **No YouTube (`PPSA01650`) dependency**: avoids relying on third-party `app.pkg` bundles or `asa.sign` signatures.
- **100% offline homescreen launcher**: runs locally (`PS5-LiteJB` uses port `18182`; Play Machine's own server uses `18282` so they never conflict).
- **Direct Linux hand-off**: chains straight into `ps5-linux-loader.elf` without extra menus.

## Fast-Boot Checklist

1. **Fetch upstream loaders locally (never committed to git):**
   ```bash
   ./web-launcher/setup-upstream.sh --dry-run
   ./web-launcher/setup-upstream.sh
   ```
2. **On PS5 (FW `13.60`):**
   - Install `PS5-LiteJB` from its official releases and point its autoload sequence straight to `ps5-linux-loader.elf`.
   - Optionally overlay the minimal dark **Play Machine** UI (`web-launcher/`).
3. **On Linux (cut time to Steam Gaming Mode):**
   - `linux-kit/modules/03-dualsense.sh` backgrounds `timeout 3 bluetoothctl connect ... &` with `TimeoutStartSec=5` so boot is **never blocked (~7 s saved)**.
   - Measure real boot time with `systemd-analyze blame` and disable `NetworkManager-wait-online.service` if it stalls boot.
   - Use **`kexec`** for warm Linux reboots without returning to Orbis OS, and **M.2 NVMe** over USB for maximum boot speed.

> *Note:* The `Y2JB` theme helper (`ps5-app/theme-y2jb.py`) remains in the repo as an optional legacy path.
