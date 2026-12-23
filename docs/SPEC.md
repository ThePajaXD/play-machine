# Play Machine — Full Product Specification (EN)

**Author / Maintainer:** `@ThePajaXD`  
**License:** MIT (original branding, icon, UI, scripts, and docs)  
**Target Baseline:** PlayStation 5 FW `13.60` · CachyOS / SteamOS PS5 · Kernel `linux-ps5 7.3.3-1`

---

## 1. Vision & Goal

**Play Machine** turns a PS5 running Linux into a clean, console-first SteamOS machine with **one single brand, zero clutter, and stability first**. Every script and setting in this repo reflects real hardware testing instead of unverified tweaks.

## 2. Core Design Principles

1. **Stability over gimmicks** — conservative defaults, `IgnorePkg = linux-ps5`, SHA-256 kernel verification, automatic `/boot/efi` backups, and one-command rollback.
2. **Idempotent & reversible** — every `linux-kit/` module supports `--dry-run`, backs up touched files under `/var/lib/play-machine/backups/<run-id>/`, and never breaks on re-runs.
3. **Clean-room & legal** — no Sony/Valve logos, no proprietary firmware, no exploits, no prebuilt binaries committed to git. Upstream tools are fetched locally with explicit credits.
4. **Console-first UX** — dark minimal UI inspired by Big Picture, single primary launch button, live status bar, bilingual EN/ES toggle, keyboard/D-pad ready.

## 3. Architecture

```text
play-machine/
├── assets/                   # Official Play Machine icon (SVG dark/light + PNG)
├── web-launcher/             # Dark 1-button boot UI + upstream fetcher (no exploits bundled)
├── ps5-app/                  # Native PS5 app scaffold (PPSA99100), icon0/pic0/pic1, FTP packager
├── linux-kit/                # Modular idempotent setup scripts (--dry-run, backup, rollback)
│   ├── install.sh
│   ├── lib/common.sh
│   └── modules/
│       ├── 01-network.sh         # MT7921 Wi-Fi powersave=2, MAC lock, DNS, IPv4 preference
│       ├── 02-system.sh          # fstrim.timer, zram0 zstd, governor performance, IgnorePkg
│       ├── 03-dualsense.sh       # bluetoothctl auto-trust + 70-ps5-dualsense.rules
│       ├── 04-gaming.sh          # Decky v4.0.0, Panel de Control, GE-Proton11
│       └── 05-kernel-manager.sh  # GitHub release fallback + SHA-256 + mkinitcpio + rollback
├── tools/fast-transfer/      # Direct Gigabit PC -> PS5 TCP transfer w/ byte-offset resume
├── docs/                     # Guides, SPEC (EN/ES), credits & upstream licenses
└── .github/workflows/        # Automated validation (bash -n, py_compile, JSON, dry-run)
```

## 4. All Modules & Options

| Component | Key Options |
| --- | --- |
| `web-launcher/setup-upstream.sh` | `--dry-run`, `--clean`, `LITEJB_REPO`, `LOADER_REPO` |
| `ps5-app/pack-ftp.sh` | Generates `dist/play-machine-ftp/PPSA99100/` + `.zip` for FTP upload |
| `linux-kit/install.sh` | `--dry-run`, `--all`, `--module <name>`, `--rollback <backup-id>`, `--list` |
| `01-network.sh` | `--profile "<SSID>"`, `--dns 1.1.1.1,8.8.8.8` |
| `02-system.sh` | `fstrim.timer`, `zram0 zstd` (50% RAM), `performance` governor, `sysctl`, `IgnorePkg = linux-ps5`, `SystemMaxUse=100M` |
| `03-dualsense.sh` | `--mac AA:BB:CC:DD:EE:FF`, installs `70-ps5-dualsense.rules` |
| `04-gaming.sh` | `--user <name>`, `--decky-version v4.0.0`, `--skip-decky`, `--skip-pdc`, `--skip-proton` |
| `05-kernel-manager.sh` | `--tag <release>`, `--sha256 <hash>`, `--rollback <ver>`, `--list-backups` |
| `tools/fast-transfer/fast-transfer.sh` | `serve --port 9191 --dest <dir>` · `send --host <ip> --port 9191 --file <path> --retries 0` |

## 5. Roadmap

- **v0.1 (Now):** Complete repo scaffold, brand icon, `web-launcher/`, `linux-kit/` (`01`–`05`), `fast-transfer`, `ps5-app/` assets + FTP bundle, CI validation, bilingual docs.
- **v0.2 (Next — Native PS5 App):** Wire an open-source PS5 SDK toolchain (`ps5-payload-dev/sdk` or `drakmor/ps5-native-app-boilerplate`) in a Linux build job to emit `eboot.bin` and a testable `.pkg` over FTP for FW `13.60`.
- **v1.0:** End-to-end verified launch loop on real PS5 hardware (FW `13.60` → Linux `7.3.3+` → Steam Gaming Mode) + release `.pkg` / `.pkg.tar.zst` artifacts.

## 6. Credits

- **Creator & Lead:** **`@ThePajaXD`** — concept, architecture, branding, icon, hardware testing on PS5 FW `13.60`.
- **Upstream Community Credits:** see [CREDITS.md](CREDITS.md) for `Edigax/PS5-LiteJB`, `ps5-linux/ps5-linux-loader`, `ps5-linux/ps5-linux-patches`, `Decky Loader`, `Panel de Control`, and `GE-Proton`.
