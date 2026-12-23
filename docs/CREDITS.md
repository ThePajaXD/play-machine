# Credits & Upstream Licenses

**Creator & Project Lead:** **`@ThePajaXD`** — original concept, architecture, branding, Play Machine icon, documentation, and real-hardware validation on PS5 FW `13.60`.

All original code, UI, design, icon, and documentation in **Play Machine** are licensed under the [MIT License](../LICENSE).

**Play Machine** does **not** copy, clone, or redistribute third-party exploits, firmware, or binaries. Every external project referenced or used alongside this kit remains owned by its respective authors and license:

| Project | Role | Source |
| --- | --- | --- |
| **PS5-LiteJB** (`Edigax`) | Offline WebKit homescreen installer & modular runtime architecture (FW `3.00–13.60`, fetched at CI build time by `webkit-installer/tools/download_deps.sh`) | https://github.com/Edigax/PS5-LiteJB |
| **ps5-webkit-remote-loader** (`itsPLK` / `ufm42`) | Shared native installer helpers (`installer/common`) and WebKit runtime fetched at CI build time | https://github.com/itsPLK/ps5-webkit-remote-loader |
| **ps5-linux-loader** | Linux kernel boot payload chained after exploit | https://github.com/ps5-linux/ps5-linux-loader |
| **ps5-linux-patches** | Kernel packages (`linux-ps5`) verified via SHA-256 by `05-kernel-manager.sh` | https://github.com/ps5-linux/ps5-linux-patches |
| **ps5-payload-dev/sdk** | Open-source SDK used by GitHub Actions to build `play-machine.elf` | https://github.com/ps5-payload-dev/sdk |
| **ps5-native-app-boilerplate** | Referenced clean-room native PS5 app layout (`sce_sys/` conventions) | https://github.com/drakmor/ps5-native-app-boilerplate |
| **ftpsrv** (`ps5-payload-dev`) | FTP server used during development & safe backup/deploy on PS5 | https://github.com/ps5-payload-dev/ftpsrv |
| **Decky Loader** | Steam Gaming Mode plugin loader (pinned to `v4.0.0` in `04-gaming.sh`) | https://github.com/SteamDeckHomebrew/decky-loader |
| **Panel de Control** (`Hooandee`) | Decky plugin fetched by `04-gaming.sh` | https://github.com/Hooandee/panel-de-control |
| **GE-Proton** (`GloriousEggroll`) | Proton compatibility tool fetched from GitHub releases by `04-gaming.sh` | https://github.com/GloriousEggroll/proton-ge-custom |

### Additional Ecosystem Credits (Tested Alongside Play Machine on FW `13.60`)

- **WebKit Autoloader** (`itsPLK`) — alternative offline WebKit autoloader ecosystem.
- **kstuff / OnionHEN / ShadowMount+ / Payload Manager (`pldmgr`)** — PS5 homebrew runtime, folder mounting, and payload management tools used by the community.
- **Y2JB** — legacy YouTube-based entry point (supported only as an optional theme script in `ps5-app/theme-y2jb.py`).

## Trademarks

**Play Machine** is an independent open-source project and uses its own original branding and icon. It is not affiliated with, endorsed by, or sponsored by Sony Interactive Entertainment or Valve Corporation. PlayStation, PS5, DualSense, Steam, and SteamOS are trademarks of their respective owners.
