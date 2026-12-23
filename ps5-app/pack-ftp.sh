#!/usr/bin/env bash
# Play Machine — Build FTP-ready staging bundle (MIT)
# Creates dist/play-machine-ftp/PPSA99100/ + dist/play-machine-ftp.zip
# including PS5 FW 13.60-compatible param.json, icon0.png, and DX10 DDS splashes.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
OUT_DIR="${DIST_DIR}/play-machine-ftp/PPSA99100"
ZIP_PATH="${DIST_DIR}/play-machine-ftp.zip"

mkdir -p "${OUT_DIR}/sce_sys" "${OUT_DIR}/web-launcher" "${OUT_DIR}/assets"

cp -f "${SCRIPT_DIR}/sce_sys/param.json" \
      "${SCRIPT_DIR}/sce_sys/icon0.png" \
      "${OUT_DIR}/sce_sys/"

if python3 -c "import PIL" >/dev/null 2>&1; then
  python3 "${SCRIPT_DIR}/generate-assets.py" "${SCRIPT_DIR}/sce_sys" "${OUT_DIR}/sce_sys"
else
  echo "[warn] Pillow not installed; copying PNG splashes instead of DDS."
  cp -f "${SCRIPT_DIR}/sce_sys/pic0.png" "${SCRIPT_DIR}/sce_sys/pic1.png" "${OUT_DIR}/sce_sys/"
fi

cp -f "${ROOT_DIR}/web-launcher/index.html" \
      "${ROOT_DIR}/web-launcher/style.css" \
      "${ROOT_DIR}/web-launcher/app.js" \
      "${ROOT_DIR}/web-launcher/setup-upstream.sh" \
      "${OUT_DIR}/web-launcher/"

cp -f "${ROOT_DIR}/assets/icon.svg" \
      "${ROOT_DIR}/assets/icon-dark.svg" \
      "${ROOT_DIR}/assets/icon.png" \
      "${OUT_DIR}/assets/"

cat > "${OUT_DIR}/FTP_INSTALL.txt" <<'EOF'
Play Machine (Beta) — FTP Test Bundle (by @ThePajaXD)
================================================================

Target: PS5 FW 13.60 (ftpsrv.elf + kstuff.elf + onionhen.elf + shadowmountplus.elf)

1. Uploaded to `/data/play-machine/PPSA99100/` for safe staging/verification.
2. Includes FW 13.60-compatible `sce_sys/param.json`, `icon0.png` (512x512),
   `pic0.dds` & `pic1.dds` (1920x1080 DX10 RGBA, 8,294,548 bytes), and the
   dark Big Picture `web-launcher/`.
3. A signed/linked `eboot.bin` is produced via GitHub Actions workflow
   `.github/workflows/build-ps5-elf.yml` (ps5-payload-dev/sdk).
4. Once `eboot.bin` + `sce_module/` are placed inside `PPSA99100/`, move it to
   `/data/homebrew/PPSA99100/` so `shadowmountplus.elf` mounts it directly.
EOF

if command -v zip >/dev/null 2>&1; then
  (cd "${DIST_DIR}/play-machine-ftp" && zip -qr "${ZIP_PATH}" "PPSA99100")
  echo "[ok] Created ${ZIP_PATH}"
fi

echo "[ok] FTP staging folder ready: ${OUT_DIR}"
