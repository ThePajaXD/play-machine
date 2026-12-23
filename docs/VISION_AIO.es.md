# Play Machine — Visión Todo-en-Uno USB/SSD (Comunidad)

La meta final de **Play Machine** es simple: que cualquier persona pueda preparar un **USB o SSD externo** con Linux + toda la configuración probada en PS5 real, conectar, arrancar y jugar en SteamOS/CachyOS — sin perder horas arreglando Wi-Fi, audio, mando o kernel.

## Estructura del Kit Todo-en-Uno (en un USB/SSD externo)

```text
USB_ROOT/
├── image/
│   ├── play-machine-ps5-base.img.zst   # Imagen Linux base (NO se sube a git; solo release/link + SHA-256)
│   └── SHA256SUMS                      # Verificación obligatoria antes de flashear
├── play-machine/                       # Copia de este repositorio (linux-kit + web-launcher + ps5-app + tools)
└── README_FIRST.txt                    # 3 pasos claros en EN/ES
```

## Flujo sencillo (v1.0 objetivo)

1. **En PC:** Verificar `SHA256SUMS` y grabar la imagen en el USB/SSD externo (con script guiado que se agregará en `tools/usb-pack/`).
2. **En PS5 (estética limpia):** Usar `Y2JB` (`PPSA01650`) con tu arranque a Linux intacto + tema sutil `ps5-app/theme-y2jb.py` (con respaldo y rollback automático).
3. **Al primer arranque en Linux:** Ejecutar `sudo ./play-machine/linux-kit/install.sh --all` para dejar listos: red `MT7921`/IPv4, `zram0 zstd`, governor `performance`, `IgnorePkg = linux-ps5`, DualSense auto-trust, `Decky v4.0.0`, `Panel de Control` y `GE-Proton11`.

## Cómo cooperar

Revisa [CONTRIBUTING.md](../CONTRIBUTING.md): buscamos pruebas en otros firmwares/monitores, automatizar el empaquetado de imagen reproducible y mejorar el instalador USB guiado.
