# Play Machine — PS5 App Scaffold (`ps5-app/`)

Clean-room PS5 application package layout (`PPSA99100`) for **Play Machine** (Beta), authored by **`@ThePajaXD`**.

## Contents

| File | Description |
| --- | --- |
| `sce_sys/param.json` | PS5 app metadata (`titleId: PPSA99100`, `en-US` / `es-419` / `es-ES`). |
| `sce_sys/icon0.png` | `512×512` home-screen icon rendered from the official Play Machine mark. |
| `sce_sys/pic0.png`, `pic1.png` | `1920×1080` dark Big Picture splash screen assets. |
| `src/main.c` | Minimal native C entry point scaffold (no Sony SDK headers). |
| `Makefile` | Build template expecting `PS5_PAYLOAD_SDK` (Linux / Docker toolchain). |
| `pack-ftp.sh` | Builds `dist/play-machine-ftp/PPSA99100/` + `.zip` for instant FTP upload/testing. |

## Important Note on `.pkg` Generation

This repository does **not** ship prebuilt Sony SDK binaries, private keys, or exploits. Generating a real installable PS5 `.pkg` (`eboot.bin` + fake-pkg container) requires:
1. A Linux toolchain with an open-source PS5 SDK (`ps5-payload-dev/sdk` or `drakmor/ps5-native-app-boilerplate`).
2. Your own console-side FW `13.60` FPKG enabler (`kstuff` or equivalent) for testing over FTP / Package Installer.

## Quick FTP Bundle

```bash
chmod +x ps5-app/pack-ftp.sh
./ps5-app/pack-ftp.sh
```
