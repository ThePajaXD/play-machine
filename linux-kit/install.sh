#!/usr/bin/env bash
# Play Machine — Modular linux-kit Installer (MIT)
# Tested on PS5 FW 13.60 + CachyOS/SteamOS PS5 (kernel 7.3.3-1).

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

MODULES_DIR="${SCRIPT_DIR}/modules"
SELECTED_MODULES=()
RUN_ALL=0
DO_ROLLBACK=""
EXTRA_ARGS=()

usage() {
  cat <<'EOF'
Play Machine — linux-kit installer

Usage:
  install.sh [--dry-run] --all
  install.sh [--dry-run] --module <name> [-- <module-args>]
  install.sh [--dry-run] --rollback <backup-id>
  install.sh --list

Modules:
  network         MT7921 power save off, IPv4 preference, nm-online 6s cap, DNS/regdom
  system          fstrim.timer, governor, zram0, --swapfile/ananicy anti-OOM, IgnorePkg, udev
  dualsense       Auto-trust paired DualSense + 70-ps5-dualsense.rules
  gaming          Decky v4.0.0, Panel de Control, GE-Proton11, ps5-display.lua, --enable-s3, --steamos-ui, --boot-splash
  kernel-manager  Safe GitHub release kernel upgrade w/ SHA-256 & rollback
EOF
}

resolve_module() {
  case "$1" in
    network|01-network) echo "${MODULES_DIR}/01-network.sh" ;;
    system|02-system) echo "${MODULES_DIR}/02-system.sh" ;;
    dualsense|03-dualsense) echo "${MODULES_DIR}/03-dualsense.sh" ;;
    gaming|04-gaming) echo "${MODULES_DIR}/04-gaming.sh" ;;
    kernel-manager|kernel|05-kernel-manager) echo "${MODULES_DIR}/05-kernel-manager.sh" ;;
    *) pm_err "Unknown module: $1"; exit 1 ;;
  esac
}

if [[ $# -eq 0 ]]; then
  usage
  exit 0
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) export PM_DRY_RUN=1 ;;
    --all) RUN_ALL=1 ;;
    --module)
      shift
      [[ $# -gt 0 ]] || { pm_err "--module requires a name"; exit 1; }
      SELECTED_MODULES+=("$1")
      ;;
    --rollback)
      shift
      [[ $# -gt 0 ]] || { pm_err "--rollback requires a backup ID"; exit 1; }
      DO_ROLLBACK="$1"
      ;;
    --list)
      printf 'network\nsystem\ndualsense\ngaming\nkernel-manager\n'
      exit 0
      ;;
    -h|--help) usage; exit 0 ;;
    --) shift; EXTRA_ARGS=("$@"); break ;;
    *) pm_err "Unknown option: $1"; usage; exit 1 ;;
  esac
  shift
done

export PM_RUN_ID
pm_log "Run ID: ${PM_RUN_ID} (dry-run=${PM_DRY_RUN})"

if [[ -n "${DO_ROLLBACK}" ]]; then
  pm_rollback_backup "${DO_ROLLBACK}"
  exit 0
fi

if [[ "${RUN_ALL}" -eq 1 ]]; then
  SELECTED_MODULES=("dualsense" "network" "system" "gaming")
  pm_log "Running default production stack (DualSense first; kernel-manager is opt-in via --module kernel-manager)."
fi

[[ "${#SELECTED_MODULES[@]}" -gt 0 ]] || { usage; exit 1; }

for mod in "${SELECTED_MODULES[@]}"; do
  script="$(resolve_module "${mod}")"
  pm_log "=== Module: ${mod} ==="
  if [[ "${#EXTRA_ARGS[@]}" -gt 0 ]]; then
    bash "${script}" "${EXTRA_ARGS[@]}"
  else
    bash "${script}"
  fi
done

pm_ok "Done. Backup ID (if changes were made): ${PM_RUN_ID}"
