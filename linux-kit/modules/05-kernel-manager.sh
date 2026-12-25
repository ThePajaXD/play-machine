#!/usr/bin/env bash
# PS Machine — Module 05: Safe PS5 Kernel Manager (GitHub release + SHA-256 + rollback)
# Fallback for repo.etawen.dev HTTP 525 outages. Uses ps5-linux/ps5-linux-patches releases.

set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

KERNEL_REPO="${KERNEL_REPO:-ps5-linux/ps5-linux-patches}"
BOOT_EFI="${BOOT_EFI:-/boot/efi}"
ACTION="upgrade"
TARGET_TAG=""
SHA256_EXPECTED=""
ROLLBACK_VER=""

usage() {
  cat <<'EOF'
Usage:
  05-kernel-manager.sh [--dry-run] [--tag <release-tag>] [--sha256 <expected-hash>]
  05-kernel-manager.sh [--dry-run] --rollback <version>
  05-kernel-manager.sh --list-backups

Behavior:
  1. Backs up current /boot/efi/{bzImage,initrd.img,cmdline.txt} -> /boot/efi/backup-<kver>/
  2. Downloads linux-ps5 .pkg.tar.zst from GitHub ps5-linux/ps5-linux-patches
  3. Verifies SHA-256 (from --sha256 or release digest/checksum asset)
  4. Installs with pacman -U --ask 4 (keeps IgnorePkg = linux-ps5 intact)
  5. Rebuilds initrd via mkinitcpio and copies bzImage + initrd.img to /boot/efi/
  6. Calls sync and prints post-reboot checks
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) PM_DRY_RUN=1 ;;
    --tag) shift; TARGET_TAG="${1:-}" ;;
    --sha256) shift; SHA256_EXPECTED="${1:-}" ;;
    --rollback) shift; ACTION="rollback"; ROLLBACK_VER="${1:-}" ;;
    --list-backups) ACTION="list" ;;
    -h|--help) usage; exit 0 ;;
    *) pm_err "Unknown option: $1"; usage; exit 1 ;;
  esac
  shift
done

if [[ "${ACTION}" == "list" ]]; then
  pm_log "Kernel backups in ${BOOT_EFI}:"
  ls -1d "${BOOT_EFI}"/backup-* 2>/dev/null || echo "  (none)"
  exit 0
fi

pm_require_root

if [[ "${ACTION}" == "rollback" ]]; then
  [[ -n "${ROLLBACK_VER}" ]] || { pm_err "Provide backup version for --rollback"; exit 1; }
  bdir="${BOOT_EFI}/backup-${ROLLBACK_VER}"
  if [[ ! -d "${bdir}" ]]; then
    pm_err "Backup not found: ${bdir}"
    exit 1
  fi
  pm_log "Restoring kernel boot files from ${bdir}..."
  pm_run cp -a "${bdir}/bzImage" "${BOOT_EFI}/bzImage"
  pm_run cp -a "${bdir}/initrd.img" "${BOOT_EFI}/initrd.img"
  [[ -f "${bdir}/cmdline.txt" ]] && pm_run cp -a "${bdir}/cmdline.txt" "${BOOT_EFI}/cmdline.txt"
  pm_run sync
  if [[ "${PM_DRY_RUN}" -eq 0 ]] && systemctl is-enabled ps5-kexec-load.service >/dev/null 2>&1; then
    systemctl restart ps5-kexec-load.service || true
  fi
  pm_ok "Rollback restored from ${bdir}. Reinstall matching pacman package if modules differ, then reboot."
  exit 0
fi

pm_require_cmd curl
pm_require_cmd python3
pm_require_cmd sha256sum
pm_require_cmd pacman
pm_require_cmd mkinitcpio

CUR_VER="$(uname -r)"
CUR_STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${BOOT_EFI}/backup-${CUR_VER}-${CUR_STAMP}"

pm_log "Current kernel: ${CUR_VER}"
pm_log "Step 1/5: Backing up ${BOOT_EFI} -> ${BACKUP_DIR}"
pm_run mkdir -p "${BACKUP_DIR}"
for f in bzImage initrd.img cmdline.txt; do
  if [[ -f "${BOOT_EFI}/${f}" ]]; then
    pm_run cp -a "${BOOT_EFI}/${f}" "${BACKUP_DIR}/${f}"
  fi
done

if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
  pm_log "[dry-run] Step 2/5: Query GitHub ${KERNEL_REPO} (${TARGET_TAG:-latest}) for linux-ps5-*.pkg.tar.zst"
  pm_log "[dry-run] Step 3/5: Verify SHA-256 checksum (expected=${SHA256_EXPECTED:-release-digest})"
  pm_log "[dry-run] Step 4/5: pacman -U --ask 4 <pkg> && mkinitcpio -k <new-ver> -g /boot/initrd.img-<new-ver>"
  pm_log "[dry-run] Step 5/5: cp /boot/vmlinuz-<new-ver> ${BOOT_EFI}/bzImage && cp /boot/initrd.img-<new-ver> ${BOOT_EFI}/initrd.img && sync"
  pm_ok "Dry-run complete."
  exit 0
fi

API_URL="https://api.github.com/repos/${KERNEL_REPO}/releases/latest"
[[ -n "${TARGET_TAG}" ]] && API_URL="https://api.github.com/repos/${KERNEL_REPO}/releases/tags/${TARGET_TAG}"

pm_log "Step 2/5: Fetching release metadata from ${API_URL}"
read -r rel_tag pkg_name pkg_url api_digest < <(curl -fsSL "${API_URL}" | python3 -c "
import json, sys
data = json.load(sys.stdin)
tag = data.get('tag_name', '')
for a in data.get('assets', []):
    name = a.get('name', '')
    if name.startswith('linux-ps5-') and name.endswith('.pkg.tar.zst') and 'headers' not in name:
        digest = (a.get('digest') or '').replace('sha256:', '')
        print(tag, name, a['browser_download_url'], digest or 'NONE')
        break
")

if [[ -z "${pkg_url:-}" ]]; then
  pm_err "No linux-ps5 .pkg.tar.zst asset found in release ${TARGET_TAG:-latest}."
  exit 1
fi

TMP_DIR="$(mktemp -d /tmp/ps5-kernel-XXXXXX)"
trap 'rm -rf "${TMP_DIR}"' EXIT
PKG_PATH="${TMP_DIR}/${pkg_name}"

pm_log "Downloading ${pkg_name} (${rel_tag})..."
curl -fL --progress-bar "${pkg_url}" -o "${PKG_PATH}"

pm_log "Step 3/5: Verifying SHA-256..."
ACTUAL_SHA="$(sha256sum "${PKG_PATH}" | awk '{print $1}')"
EXPECTED="${SHA256_EXPECTED}"
if [[ -z "${EXPECTED}" && "${api_digest}" != "NONE" ]]; then
  EXPECTED="${api_digest}"
fi

if [[ -z "${EXPECTED}" ]]; then
  pm_err "No SHA-256 digest provided by GitHub API or --sha256. Aborting for safety."
  pm_err "Computed SHA-256: ${ACTUAL_SHA}"
  exit 1
fi

if [[ "${ACTUAL_SHA}" != "${EXPECTED}" ]]; then
  pm_err "SHA-256 mismatch! Expected: ${EXPECTED} | Actual: ${ACTUAL_SHA}"
  exit 1
fi
pm_ok "SHA-256 verified: ${ACTUAL_SHA}"

pm_log "Step 4/5: Installing ${pkg_name} with pacman -U --ask 4..."
pacman -U --ask 4 --noconfirm "${PKG_PATH}"

NEW_VER="$(ls -1t /usr/lib/modules | head -n 1)"
[[ -n "${NEW_VER}" ]] || { pm_err "Could not detect installed kernel version in /usr/lib/modules"; exit 1; }
VMLINUZ="/boot/vmlinuz-${NEW_VER}"
[[ -f "${VMLINUZ}" ]] || VMLINUZ="$(ls -1t /boot/vmlinuz-* | head -n 1)"

if [[ -f "${BOOT_EFI}/bzImage" && -f "${BOOT_EFI}/initrd.img" ]] && cmp -s "${VMLINUZ}" "${BOOT_EFI}/bzImage"; then
  pm_ok "Step 5/5: Package post_install already deployed matching kernel & initrd to ${BOOT_EFI}; syncing."
  sync
else
  mkinitcpio -k "${NEW_VER}" -g "/boot/initrd.img-${NEW_VER}"

  pm_log "Step 5/5: Atomically copying kernel & initrd to ${BOOT_EFI}..."
  cp "${VMLINUZ}" "${BOOT_EFI}/bzImage.new"
  cp "/boot/initrd.img-${NEW_VER}" "${BOOT_EFI}/initrd.img.new"
  sync
  mv -f "${BOOT_EFI}/bzImage.new" "${BOOT_EFI}/bzImage"
  mv -f "${BOOT_EFI}/initrd.img.new" "${BOOT_EFI}/initrd.img"
  sync
fi

if systemctl is-enabled ps5-kexec-load.service >/dev/null 2>&1; then
  systemctl restart ps5-kexec-load.service || true
  pm_ok "Refreshed preloaded kexec kernel with ${NEW_VER}."
fi

pm_ok "Installed ${NEW_VER} from ${rel_tag}. Backup saved at ${BACKUP_DIR}."
pm_log "After reboot verify: uname -r | systemctl --failed | Wi-Fi MT7921 | PipeWire | HDMI 1440p120"
