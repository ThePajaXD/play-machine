#!/usr/bin/env bash
# Play Machine — Community All-in-One USB Staging Tool (MIT)
# Author: @ThePajaXD
#
# Prepares a clean folder structure ready to copy onto an external USB/SSD
# drive (repo + optional base Linux image + SHA256SUMS + README_FIRST.txt).
# Never formats disks or writes raw block devices.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/../.." && pwd)"
OUT_DIR="${ROOT_DIR}/dist/usb-aio"
IMAGE_PATH=""
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: pack-usb.sh [--dry-run] [--out <dir>] [--image <path-to-linux.img.zst>]

Options:
  --dry-run       Show actions without copying files.
  --out <dir>     Output staging directory (default: dist/usb-aio).
  --image <file>  Optional Linux base image to include and hash in SHA256SUMS.
  -h, --help      Show this help message.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --out) shift; OUT_DIR="${1:-}" ;;
    --image) shift; IMAGE_PATH="${1:-}" ;;
    -h|--help) usage; exit 0 ;;
    *) echo "[err] Unknown option: $1" >&2; usage; exit 1 ;;
  esac
  shift
done

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

sha256_cmd() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$@"
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$@"
  else
    echo "[err] Neither sha256sum nor shasum found." >&2
    exit 1
  fi
}

echo "[play-machine] Staging USB AIO bundle -> ${OUT_DIR} (dry-run=${DRY_RUN})"
run mkdir -p "${OUT_DIR}/image" "${OUT_DIR}/play-machine"

for item in LICENSE README.md README.es.md CONTRIBUTING.md assets docs linux-kit ps5-app tools web-launcher; do
  run cp -R "${ROOT_DIR}/${item}" "${OUT_DIR}/play-machine/"
done

if [[ -n "${IMAGE_PATH}" ]]; then
  [[ -f "${IMAGE_PATH}" ]] || { echo "[err] Image not found: ${IMAGE_PATH}" >&2; exit 1; }
  img_name="$(basename -- "${IMAGE_PATH}")"
  run cp -f "${IMAGE_PATH}" "${OUT_DIR}/image/${img_name}"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] hash ${OUT_DIR}/image/${img_name} -> ${OUT_DIR}/image/SHA256SUMS"
  else
    (cd "${OUT_DIR}/image" && sha256_cmd "${img_name}" > SHA256SUMS)
    echo "[ok] Wrote ${OUT_DIR}/image/SHA256SUMS"
  fi
else
  echo "[info] No --image provided; image/ folder created with placeholder note."
  if [[ "$DRY_RUN" -eq 0 ]]; then
    printf 'Place your base PS5 Linux image here and generate SHA256SUMS before sharing.\n' > "${OUT_DIR}/image/PLACE_IMAGE_HERE.txt"
  fi
fi

if [[ "$DRY_RUN" -eq 0 ]]; then
  cat > "${OUT_DIR}/README_FIRST.txt" <<'EOF'
Play Machine (Beta) — All-in-One USB Kit (by @ThePajaXD)
===================================================================

EN:
1. Verify image/SHA256SUMS before flashing your USB/SSD.
2. On PS5 (Y2JB PPSA01650): apply optional clean theme & title:
     python3 play-machine/ps5-app/theme-y2jb.py apply --host <PS5_IP> --port 2121
     python3 play-machine/ps5-app/theme-y2jb.py rename-db --host <PS5_IP> --port 2121
3. On PS5 Linux (first boot):
     sudo ./play-machine/linux-kit/install.sh --dry-run --all
     sudo ./play-machine/linux-kit/install.sh --all

ES:
1. Verifica image/SHA256SUMS antes de grabar tu USB/SSD.
2. En PS5 (Y2JB PPSA01650): aplica el tema y nombre limpios (con respaldo):
     python3 play-machine/ps5-app/theme-y2jb.py apply --host <IP_PS5> --port 2121
     python3 play-machine/ps5-app/theme-y2jb.py rename-db --host <IP_PS5> --port 2121
3. En PS5 Linux (primer arranque):
     sudo ./play-machine/linux-kit/install.sh --dry-run --all
     sudo ./play-machine/linux-kit/install.sh --all
EOF
fi

echo "[ok] USB AIO staging ready: ${OUT_DIR}"
