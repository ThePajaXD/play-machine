# Play Machine — Especificación Completa del Producto (ES)

**Autor / Creador:** `@ThePajaXD`  
**Licencia:** MIT (marca, ícono, UI, scripts y documentación propios)  
**Base objetivo:** PlayStation 5 FW `13.60` · CachyOS / SteamOS PS5 · Kernel `linux-ps5 7.3.3-1`

---

## 1. Visión e idea del proyecto

**Play Machine** convierte una PS5 con Linux en una consola SteamOS limpia, **con una sola identidad visual, cero relleno y máxima estabilidad**. Cada módulo y ajuste nace de pruebas reales en hardware.

## 2. Principios de diseño

1. **Estabilidad ante todo** — ajustes conservadores, `IgnorePkg = linux-ps5`, verificación SHA-256 del kernel, respaldo automático de `/boot/efi` y rollback en un comando.
2. **Idempotente y reversible** — cada módulo de `linux-kit/` soporta `--dry-run`, respalda archivos en `/var/lib/play-machine/backups/<run-id>/` y se puede re-ejecutar sin romper nada.
3. **Proyecto limpio y legal** — sin logos de Sony/Valve, sin firmware propietario, sin exploits ni binarios precompilados subidos al repo. Todo lo upstream se descarga en local con créditos explícitos.
4. **Experiencia consola** — interfaz oscura minimalista estilo Big Picture, un solo botón principal, barra de estado, selector EN/ES y soporte teclado/mando.

## 3. Arquitectura

```text
play-machine/
├── assets/                   # Ícono oficial Play Machine (SVG oscuro/claro + PNG)
├── web-launcher/             # UI oscura de 1 botón + script para obtener loaders upstream
├── ps5-app/                  # Scaffold de app nativa PS5 (PPSA99100), icon0/pic0/pic1 y empaquetado FTP
├── linux-kit/                # Scripts modulares idempotentes (--dry-run, backup, rollback)
│   ├── install.sh
│   ├── lib/common.sh
│   └── modules/
│       ├── 01-network.sh         # MT7921 Wi-Fi powersave=2, MAC fija, DNS, prioridad IPv4
│       ├── 02-system.sh          # fstrim.timer, zram0 zstd, governor performance, IgnorePkg
│       ├── 03-dualsense.sh       # bluetoothctl auto-trust + 70-ps5-dualsense.rules
│       ├── 04-gaming.sh          # Decky v4.0.0, Panel de Control, GE-Proton11
│       └── 05-kernel-manager.sh  # Releases GitHub + SHA-256 + mkinitcpio + rollback
├── tools/fast-transfer/      # Transferencia Gigabit PC -> PS5 con reanudación por byte
├── docs/                     # Guías, SPEC (EN/ES), créditos y licencias upstream
└── .github/workflows/        # Validación automática (bash -n, py_compile, JSON, dry-run)
```

## 4. Todas las opciones y módulos

| Componente | Opciones principales |
| --- | --- |
| `web-launcher/setup-upstream.sh` | `--dry-run`, `--clean`, `LITEJB_REPO`, `LOADER_REPO` |
| `ps5-app/pack-ftp.sh` | Genera `dist/play-machine-ftp/PPSA99100/` + `.zip` listo para subir por FTP |
| `linux-kit/install.sh` | `--dry-run`, `--all`, `--module <nombre>`, `--rollback <backup-id>`, `--list` |
| `01-network.sh` | `--profile "<SSID>"`, `--dns 1.1.1.1,8.8.8.8` |
| `02-system.sh` | `fstrim.timer`, `zram0 zstd` (50% RAM), governor `performance`, `sysctl`, `IgnorePkg = linux-ps5`, `SystemMaxUse=100M` |
| `03-dualsense.sh` | `--mac AA:BB:CC:DD:EE:FF`, instala `70-ps5-dualsense.rules` |
| `04-gaming.sh` | `--user <usuario>`, `--decky-version v4.0.0`, `--skip-decky`, `--skip-pdc`, `--skip-proton` |
| `05-kernel-manager.sh` | `--tag <release>`, `--sha256 <hash>`, `--rollback <ver>`, `--list-backups` |
| `tools/fast-transfer/fast-transfer.sh` | `serve --port 9191 --dest <dir>` · `send --host <ip> --port 9191 --file <ruta> --retries 0` |

## 5. Hoja de ruta (Roadmap)

- **v0.1 (Actual):** Arquitectura completa, ícono propio, `web-launcher/`, `linux-kit/` (`01`–`05`), `fast-transfer`, assets `ps5-app/` + paquete FTP, CI y documentación bilingüe.
- **v0.2 (Siguiente — App Nativa PS5):** Integrar toolchain open-source (`ps5-payload-dev/sdk` o `drakmor/ps5-native-app-boilerplate`) en un job Linux de GitHub Actions para compilar `eboot.bin` y un `.pkg` de prueba para FW `13.60`.
- **v1.0:** Flujo completo validado en PS5 real (FW `13.60` → Linux `7.3.3+` → Steam Gaming Mode) + artefactos de release `.pkg` / `.pkg.tar.zst`.

## 6. Créditos

- **Creador y autor principal:** **`@ThePajaXD`** — idea, arquitectura, marca, ícono y pruebas reales en PS5 FW `13.60`.
- **Comunidad upstream:** ver [CREDITS.md](CREDITS.md) (`Edigax/PS5-LiteJB`, `ps5-linux/ps5-linux-loader`, `ps5-linux/ps5-linux-patches`, `Decky Loader`, `Panel de Control` y `GE-Proton`).
