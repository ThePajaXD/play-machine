# Play Machine — Guía paso a paso (ES)

Probado en **PS5 FW `13.60`** con **CachyOS / SteamOS PS5** (`kernel-7.3.3-770c0a6`).

## 1. Launcher web (`web-launcher/`)

Play Machine aporta su propia interfaz oscura minimalista (`index.html`, `style.css`, `app.js`) sin subir exploits ni binarios de terceros.

```bash
# Previsualizar qué se va a clonar
./web-launcher/setup-upstream.sh --dry-run

# Clonar repositorios upstream en web-launcher/upstream/ (ignorado por git)
./web-launcher/setup-upstream.sh
```

Para conectar tu build local al botón **Iniciar Linux**, crea `web-launcher/upstream/adapter.js` exponiendo:

```js
window.PlayMachineAdapter = {
  async boot({ onProgress }) {
    onProgress("Ejecutando loader upstream...", 85);
    // invoca aquí tu entrypoint local upstream
  },
};
```

## 2. Linux Kit (`linux-kit/`)

Usa siempre `--dry-run` antes de aplicar cambios reales.

### Red (`01-network.sh`)
Desactiva el ahorro de energía del Wi-Fi MT7921, desactiva MAC aleatoria en escaneo, prioriza IPv4 en `/etc/gai.conf`, activa un tope no-bloqueante en `NetworkManager-wait-online` (`6s` por defecto para evitar que Steam arranque antes del Wi-Fi y quede en `0.0.0.0:80`, sin frenar el arranque offline) y opcionalmente fija el país regulatorio (`--regdom`) y endurece un perfil de NetworkManager:

```bash
sudo ./linux-kit/install.sh --dry-run --module network -- --profile "TuHotspot" --regdom CL
sudo ./linux-kit/install.sh --module network -- --profile "TuHotspot" --dns 1.1.1.1,8.8.8.8 --wait-online-cap 6
```

### Sistema (`02-system.sh`)
Activa `fstrim.timer`, corrige el ciclo systemd en `ps5-zram.service` (o crea `zram-generator.conf` si no existe `ps5-zram.service`), fija el governor de CPU en `performance`, aplica `sysctl` estables, limita el journal (`100M`), añade `IgnorePkg = linux-ps5`, corrige el orden udev de SSD USB para aplicar realmente `read_ahead_kb=256` + `mq-deadline`, elimina el crash-loop de `xdg-desktop-portal-gtk` en Gaming Mode (`ConditionEnvironment=DISPLAY`) e instala la regla `ananicy-cpp` que da `oom_score_adj=500` a `fossilize_replay`.

Usa `--swapfile 8G` para crear un `/swapfile` de respaldo en SSD (`pri=-10`, detrás de `zram0` `pri=100`): muy recomendado en PS5 con `10.5 GiB` de RAM para evitar congelamientos OOM durante la pre-compilación de sombreadores Vulkan de Steam (ej. RDR2).

### DualSense (`03-dualsense.sh`)
Instala `/etc/udev/rules.d/70-ps5-dualsense.rules`, bloquea interfaces BT fantasma (`99-ps5-bt-no-phantom.rules`), activa `UserspaceHID=true` y ejecuta `bluetoothctl trust` sobre los DualSense emparejados (o usando `--mac AA:BB:CC:DD:EE:FF`).

### Stack gaming (`04-gaming.sh`)
Instala `Decky Loader v4.0.0` (respaldando el `PluginLoader` previo), la última release de `Panel de Control` (`root:root`, extraído con `zipfile` nativo de Python sin requerir `unzip`), el último `GE-Proton11` con verificación SHA-512, Gamescope `--rt`, `ps5-display.lua` upstream (`ps5_srgb_override` contra pantallas negras `BT2020_RGB`), audio PipeWire `48 kHz / 256` y fija `unShaderBackgroundProcessingThreads 4`.

Flags opcionales:
- `--steamos-ui` — añade `-steamos3 -steampal` (**solo post-OOBE**; upstream `ps5-linux-image` advierte que `-steamos3` bloquea el OOBE inicial en instalaciones nuevas de CachyOS por ausencia de `atomupd`).
- `--rgb-8bit` / `--enable-vrr` / `--vram-hex 0x100000000` — 8-bit RGB SDR (`max_bpc=8`), FreeSync VRR (`hdmi.vrr=1`) y `4 GiB` de VRAM.
- `--enable-s3` — activa **Modo Reposo S3** en `kernel-7.3.3-770c0a6+` (`S3_RESUME_ENABLED=1 mem_sleep_default=deep`, `AllowSuspend=yes`, `HandleSuspendKey=suspend` y hooks post-resume para `dp-link-lock` y `mt7921e`). *(Nota para PS5 Fat con Wi-Fi `IW620`: requiere `ps5-linux-mwifiex` con el parche S3 `moal.ps5_rest_fw_delay_ms=10000`.)*

### Gestor seguro de kernel (`05-kernel-manager.sh`)
Ante caídas HTTP `525` de `repo.etawen.dev`, este módulo descarga `linux-ps5-*.pkg.tar.zst` desde las releases de GitHub (`ps5-linux/ps5-linux-patches`), verifica **SHA-256**, respalda `/boot/efi/{bzImage,initrd.img,cmdline.txt}`, ejecuta `pacman -U --ask 4`, evita duplicar `mkinitcpio` si el `post_install` del paquete ya desplegó kernel e `initrd` coincidentes (o los reconstruye y copia de forma atómica) y ejecuta `sync`.

```bash
sudo ./linux-kit/modules/05-kernel-manager.sh --dry-run
sudo ./linux-kit/modules/05-kernel-manager.sh
# Rollback de arranque si algo falla:
sudo ./linux-kit/modules/05-kernel-manager.sh --rollback <version-anterior>
```

## 3. Transferencia rápida (`tools/fast-transfer/`)

Tolera parpadeos `link down/up` del driver `mts` en Gigabit Ethernet reanudando desde el byte exacto del archivo `.part`.

```bash
# En la PS5 (receptor)
./tools/fast-transfer/fast-transfer.sh serve --port 9191 --dest /home/steam/Downloads

# En el PC (emisor)
./tools/fast-transfer/fast-transfer.sh send --host 192.168.1.100 --port 9191 --file /ruta/archivo.tar.zst
```
