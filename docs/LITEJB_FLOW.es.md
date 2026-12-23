# Play Machine — Flujo principal sin YouTube (`PS5-LiteJB` → Linux)

**Play Machine** prioriza una experiencia **independiente de YouTube** basada en el patrón offline de [`Edigax/PS5-LiteJB`](https://github.com/Edigax/PS5-LiteJB) (sin subir exploits ni binarios de terceros a este repo).

## Por qué `PS5-LiteJB` en lugar de depender de YouTube (`Y2JB`)

- **Cero dependencia de YouTube (`PPSA01650`)**: no depende de `app.pkg` de terceros ni de firmas `asa.sign`.
- **100% offline en la pantalla de inicio**: abre el acceso directo local (puerto `18182` en `PS5-LiteJB`; `18282` en el host propio de **Play Machine**).
- **Cadena directa a Linux**: una vez activo el exploit, encadena `ps5-linux-loader.elf` sin pasar por menus intermedios.

## Arquitectura del arranque rápido

1. **Obtener fuentes upstream en local (solo en tu PC/PS5, nunca en git):**
   ```bash
   ./web-launcher/setup-upstream.sh --dry-run
   ./web-launcher/setup-upstream.sh
   ```
2. **En PS5 (FW `13.60`):**
   - Instala `PS5-LiteJB` desde sus releases oficiales y configura su autoload para ejecutar `ps5-linux-loader.elf` (sin retrasos innecesarios).
   - Opcional: personaliza la UI oscura minimalista con `web-launcher/` (tu marca e ícono Play Machine).
3. **En Linux (reducir tiempo hasta Steam Gaming Mode):**
   - `linux-kit/modules/03-dualsense.sh` ya desacopla `bluetoothctl connect` con `timeout 3 ... &` y `TimeoutStartSec=5` para **no bloquear `multi-user.target` (~7 s ahorrados)**.
   - Mide cuellos de botella reales con `systemd-analyze blame` y deshabilita `NetworkManager-wait-online.service` si frena el arranque.
   - Usa **`kexec`** para reiniciar Linux en caliente sin volver a Orbis, y **NVMe M.2** (en lugar de USB) cuando quieras el arranque más rápido posible.

> *Nota:* El tema para `Y2JB` (`ps5-app/theme-y2jb.py`) sigue disponible en el repo solo como alternativa heredada opcional.
