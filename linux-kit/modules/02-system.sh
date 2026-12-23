#!/usr/bin/env bash
# Play Machine — Module 02: System (fstrim, governor, zram0, anti-OOM swapfile/ananicy, IgnorePkg, sysctl, udev)

set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

STEAM_USER="${STEAM_USER:-steam}"
STEAM_HOME="/home/${STEAM_USER}"
SWAPFILE_SIZE="${SWAPFILE_SIZE:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) PM_DRY_RUN=1 ;;
    --swapfile) shift; SWAPFILE_SIZE="${1:-8G}" ;;
    --user) shift; STEAM_USER="${1:-steam}"; STEAM_HOME="/home/${STEAM_USER}" ;;
    *) pm_err "Unknown option: $1"; exit 1 ;;
  esac
  shift
done

pm_require_root

# 1. Enable periodic SSD TRIM
pm_require_cmd systemctl
pm_run systemctl enable --now fstrim.timer

# 2. Configure zram0 with zstd & prevent systemd ordering cycle on PS5
if [[ -f /etc/systemd/system/ps5-zram.service ]]; then
  if grep -q '^After=systemd-modules-load\.service$' /etc/systemd/system/ps5-zram.service; then
    pm_backup_file /etc/systemd/system/ps5-zram.service
    pm_run sed -i 's/^After=systemd-modules-load\.service$/After=local-fs-pre.target/' /etc/systemd/system/ps5-zram.service
    pm_ok "Fixed systemd ordering cycle in /etc/systemd/system/ps5-zram.service"
  else
    pm_ok "ps5-zram.service already present; skipping conflicting zram-generator.conf"
  fi
else
  ZRAM_CONF="/etc/systemd/zram-generator.conf"
  pm_write_file "${ZRAM_CONF}" "[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
"
fi

# 2b. Optional SSD fallback swapfile (priority -10 behind zram0 pri=100) to prevent OOM freezes during shader builds
if [[ -n "${SWAPFILE_SIZE}" ]]; then
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Ensure /swapfile (${SWAPFILE_SIZE}, pri=-10) is created, active, and in /etc/fstab"
  else
    if [[ ! -f /swapfile ]]; then
      fallocate -l "${SWAPFILE_SIZE}" /swapfile
      chmod 600 /swapfile
      mkswap /swapfile
    fi
    if ! swapon --show=NAME --noheadings | grep -qx '/swapfile'; then
      swapon -p -10 /swapfile
    fi
    pm_ensure_line "/etc/fstab" "/swapfile none swap defaults,pri=-10 0 0"
    pm_ok "Fallback swapfile active (/swapfile, ${SWAPFILE_SIZE}, pri=-10)."
  fi
fi

# 2c. Prioritize Steam shader pre-caching (fossilize_replay) for OOM before Steam/Gamescope
if [[ -d /etc/ananicy.d || "${PM_DRY_RUN}" -eq 1 ]]; then
  pm_write_file "/etc/ananicy.d/99-ps5-fossilize-oom.rules" "# Play Machine: ensure Steam shader pre-caching yields RAM before Steam/Gamescope
{ \"name\": \"fossilize_replay\", \"type\": \"BG_CPUIO\", \"oom_score_adj\": 500 }
"
  if [[ "${PM_DRY_RUN}" -eq 0 ]] && systemctl is-active --quiet ananicy-cpp 2>/dev/null; then
    systemctl restart ananicy-cpp || true
  fi
fi

# 3. CPU governor: performance (Zen 2 Oberon)
GOV_SERVICE="/etc/systemd/system/ps5-cpu-performance.service"
pm_write_file "${GOV_SERVICE}" "[Unit]
Description=Play Machine — Set CPU scaling governor to performance
After=multi-user.target

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'for g in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do [ -w \"\$g\" ] && echo performance > \"\$g\"; done'
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
"
pm_run systemctl daemon-reload
pm_run systemctl enable --now ps5-cpu-performance.service

# 4. Stable sysctl defaults for gaming + zram
SYSCTL_CONF="/etc/sysctl.d/90-play-machine.conf"
pm_write_file "${SYSCTL_CONF}" "vm.swappiness = 100
vm.page-cluster = 0
vm.vfs_cache_pressure = 50
vm.max_map_count = 2147483642
"
pm_run sysctl --system

# 5. Protect linux-ps5 from unattended pacman upgrades
PACMAN_CONF="/etc/pacman.conf"
if [[ -f "${PACMAN_CONF}" ]]; then
  if grep -Eq '^[[:space:]]*IgnorePkg[[:space:]]*=.*\blinux-ps5\b' "${PACMAN_CONF}"; then
    pm_ok "IgnorePkg already protects linux-ps5 in ${PACMAN_CONF}"
  else
    pm_backup_file "${PACMAN_CONF}"
    if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
      pm_log "[dry-run] Add 'IgnorePkg = linux-ps5' under [options] in ${PACMAN_CONF}"
    else
      if grep -Eq '^[[:space:]]*#?[[:space:]]*IgnorePkg[[:space:]]*=' "${PACMAN_CONF}"; then
        sed -i -E '0,/^[[:space:]]*#?[[:space:]]*IgnorePkg[[:space:]]*=.*/s//IgnorePkg = linux-ps5/' "${PACMAN_CONF}"
      else
        sed -i -E '/^\[options\]/a IgnorePkg = linux-ps5' "${PACMAN_CONF}"
      fi
      pm_ok "Protected linux-ps5 via IgnorePkg in ${PACMAN_CONF}"
    fi
  fi
fi

# 6. Cap systemd journal size
JOURNAL_CONF="/etc/systemd/journald.conf.d/90-play-machine.conf"
pm_write_file "${JOURNAL_CONF}" "[Journal]
SystemMaxUse=100M
"

# 7. Optimize external USB SSD queue (run rotational=0 before read_ahead_kb=256)
if [[ -f /etc/udev/rules.d/60-ssd-rotational.rules ]]; then
  pm_backup_file /etc/udev/rules.d/60-ssd-rotational.rules
  pm_run mv /etc/udev/rules.d/60-ssd-rotational.rules /etc/udev/rules.d/59-ssd-rotational.rules
fi
STORAGE_RULE="/etc/udev/rules.d/60-ps5-storage.rules"
pm_write_file "${STORAGE_RULE}" "# Optimize USB SSD queue for low-latency game asset streaming over usb-storage
ACTION==\"add|change\", SUBSYSTEM==\"block\", KERNEL==\"sd[a-z]\", ENV{ID_BUS}==\"usb\", ATTR{queue/scheduler}=\"mq-deadline\", ATTR{queue/read_ahead_kb}=\"256\"
ACTION==\"add|change\", SUBSYSTEM==\"block\", KERNEL==\"sd[a-z]\", ATTR{queue/rotational}==\"0\", ATTR{queue/scheduler}=\"mq-deadline\", ATTR{queue/read_ahead_kb}=\"256\"
"

# 8. Prevent xdg-desktop-portal-gtk crash-loop in Gaming Mode (keeps Desktop Mode intact)
PORTAL_DROPIN="${STEAM_HOME}/.config/systemd/user/xdg-desktop-portal-gtk.service.d/10-require-display.conf"
pm_write_file "${PORTAL_DROPIN}" "[Unit]
ConditionEnvironment=DISPLAY
"
if [[ "${PM_DRY_RUN}" -eq 0 && -d "${STEAM_HOME}/.config/systemd" ]]; then
  chown -R "${STEAM_USER}:${STEAM_USER}" "${STEAM_HOME}/.config/systemd"
fi

pm_ok "System module complete."
