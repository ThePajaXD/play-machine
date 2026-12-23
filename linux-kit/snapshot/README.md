# Sanitized PS5 Linux Configuration Snapshot

Reference snapshot (**3.5 KiB**, zero personal data) captured from a real **PS5 FW `13.60`** running **SteamOS / CachyOS PS5** (`linux-ps5 7.3.3-1`, `mesa 26.2.7-1`, `pipewire 1.6.11-1`).

- `etc/`: active non-sensitive system configs (`ps5-wifi-powersave.conf`, `gai-ipv4-line.conf`, `zram-generator.conf`, `65-ps5-storage.rules`, `70-ps5-dualsense.rules`, `pacman` repos & `IgnorePkg`).
- `manifests/`: reproducible lists (`pacman-explicit.txt`, `enabled-services.txt`, `decky-plugins.txt`, `compat-tools.txt`).
- **Excluded intentionally:** Wi-Fi profiles/PSKs, Bluetooth MACs, SSH keys, IP addresses, Steam account data, installed games, and large binaries (`~/homebrew`, `GE-Proton11`).
