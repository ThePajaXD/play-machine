#!/usr/bin/env bash
# Play Machine — Module 02: System (fstrim, governor, zram0 zstd, IgnorePkg, sysctl)

set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) PM_DRY_RUN=1 ;;
    *) pm_err "Unknown option: $1"; exit 1 ;;
  esac
  shift
done

pm_require_root

# 1. Enable periodic SSD TRIM
pm_require_cmd systemctl
pm_run systemctl enable --now fstrim.timer

# 2. Configure zram0 with zstd (50% RAM) & prevent systemd ordering cycle on PS5
ZRAM_CONF="/etc/systemd/zram-generator.conf"
pm_write_file "${ZRAM_CONF}" "[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
"
if [[ -f /etc/systemd/system/ps5-zram.service ]] && grep -q '^After=systemd-modules-load\.service$' /etc/systemd/system/ps5-zram.service; then
  pm_backup_file /etc/systemd/system/ps5-zram.service
  pm_run sed -i 's/^After=systemd-modules-load\.service$/After=local-fs-pre.target/' /etc/systemd/system/ps5-zram.service
  pm_ok "Fixed systemd ordering cycle in /etc/systemd/system/ps5-zram.service"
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

# 7. Optimize external USB SSD queue for low-latency game asset streaming
STORAGE_RULE="/etc/udev/rules.d/60-ps5-storage.rules"
pm_write_file "${STORAGE_RULE}" "# Optimize USB SSD queue for low-latency game asset streaming over usb-storage
ACTION==\"add|change\", SUBSYSTEM==\"block\", KERNEL==\"sd[a-z]\", ATTR{queue/rotational}==\"0\", ATTR{queue/scheduler}=\"mq-deadline\", ATTR{queue/read_ahead_kb}=\"256\"
"

pm_ok "System module complete."
