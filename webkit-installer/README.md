# Play Machine WebKit App (`PMCH00001`) — Beta

Aplicación WebKit 100% offline en fase **Beta** para PS5 (FW 3.00–13.60) dedicada exclusivamente al arranque de **Play Machine** (CachyOS / SteamOS Linux), aislada en el puerto `18183` y Title ID `PMCH00001`.

<p align="center">
  <img src="../assets/ps5-homescreen-pmch00001.jpg" width="840" alt="Play Machine (PMCH00001) en la pantalla principal de PS5">
</p>

## Aislamiento y Coexistencia (Verificado en PS5 FW `13.60`)
- **Title ID:** `PMCH00001` (`Play Machine` en `en-US`, `es-419`, `es-ES`).
- **Puerto AppCache / HTTP:** `18183` (`http://127.0.0.1:18183/app/index.html`).
- **Sin colisión** con `WKAL00001` (`:18181`) ni `LITE00001` (`:18182`).
- **Nunca lee ni modifica** `/data/ps5_autoloader/autoload.txt`.
- **Protección de caché compartida:** `/clear-webkit-data` exige confirmación explícita (`?confirm=all-webkit-apps`) para evitar borrar accidentalmente el AppCache de otras apps WebKit.

## Payload Embebido y Guardia Anti-Kernel-Panic
- Embebe **`ps5-linux-loader`** compilado desde el commit fijado `14276a7` (exportación automática de emparejamientos Bluetooth Orbis → Linux, soporte Rest Mode S3 y fix de archivos USB/FAT de tamaño 0).
- Si al abrir `Play Machine` detecta `127.0.0.1:9021` activo o `uid == 0`, detiene el arranque automáticamente con aviso claro para reiniciar la PS5 en frío y evitar conflictos con `kstuff`.

## Artefactos Generados en CI (`.github/workflows/build-webkit-installer.yml`)
1. `PlayMachine_WebKit_v1.0.0.elf` — instalador nativo 1-clic (Payload Manager / `elfldr`).
2. `play-machine-webkit-host_v1.0.0.py` — host local DNS + HTTP para PC/Mac (Ajustes → Guía del usuario).
3. `SHA256SUMS.txt` — sumas SHA-256 de todos los binarios generados.

## Créditos y Licencias
- UI, integraciones y scripts de Play Machine: licencia MIT.
- Arquitectura base del instalador WebKit y runtime: [Edigax/PS5-LiteJB](https://github.com/Edigax/PS5-LiteJB), [itsPLK/ps5-webkit-autoloader](https://github.com/itsPLK/ps5-webkit-autoloader), `ps5-webkit-remote-loader` y `ufm42`.
- Loader Linux y SDK: [ps5-linux/ps5-linux-loader](https://github.com/ps5-linux/ps5-linux-loader) y [ps5-payload-dev/sdk](https://github.com/ps5-payload-dev/sdk).
