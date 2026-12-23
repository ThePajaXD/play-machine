# Play Machine — Guía paso a paso (ES)

Probado en **PS5 FW `13.60`** con **CachyOS / SteamOS PS5** (`linux-ps5 7.3.3-1`).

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
Desactiva el ahorro de energía del Wi-Fi MT7921, desactiva MAC aleatoria en escaneo, prioriza IPv4 en `/etc/gai.conf` y opcionalmente ajusta un perfil de NetworkManager:

```bash
sudo ./linux-kit/install.sh --dry-run --module network -- --profile "TuHotspot"
sudo ./linux-kit/install.sh --module network -- --profile "TuHotspot" --dns 1.1.1.1,8.8.8.8
```

> **Fix conocido en Gaming Mode:** si Steam arranca antes de conectar el hotspot y queda atascado en `0.0.0.0:80` / `0.0.0.0:0` en `~/.local/share/Steam/logs/connection_log.txt`, reiniciar el proceso `steam` en Gaming Mode lo corrige al instante.

### Sistema (`02-system.sh`)
Activa `fstrim.timer`, configura `zram0` (`zstd`, 50% de RAM), fija el governor de CPU en `performance`, aplica `sysctl` estables, limita el tamaño del journal y añade `IgnorePkg = linux-ps5` en `/etc/pacman.conf`.

### DualSense (`03-dualsense.sh`)
Instala `/etc/udev/rules.d/70-ps5-dualsense.rules` y ejecuta `bluetoothctl trust` sobre los DualSense emparejados (o usando `--mac AA:BB:CC:DD:EE:FF`).

### Stack gaming (`04-gaming.sh`)
Instala `Decky Loader v4.0.0` (respaldando el `PluginLoader` previo), la última release de `Panel de Control` (`root:root`) y el último `GE-Proton11` desde la API de GitHub con verificación SHA-512 cuando está disponible.

### Gestor seguro de kernel (`05-kernel-manager.sh`)
Ante caídas HTTP `525` de `repo.etawen.dev`, este módulo descarga `linux-ps5-*.pkg.tar.zst` desde las releases de GitHub (`ps5-linux/ps5-linux-patches`), verifica **SHA-256**, respalda `/boot/efi/{bzImage,initrd.img,cmdline.txt}`, ejecuta `pacman -U --ask 4`, regenera `initrd` con `mkinitcpio`, copia `bzImage` + `initrd.img` a `/boot/efi/` y ejecuta `sync`.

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
