#!/usr/bin/env bash
# PS Machine — Module 02: System (fstrim, governor, zram0, anti-OOM swapfile/ananicy, IgnorePkg, sysctl, udev)

set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

STEAM_USER="${STEAM_USER:-steam}"
STEAM_HOME="/home/${STEAM_USER}"
SWAPFILE_SIZE="${SWAPFILE_SIZE:-}"
FAST_BOOT=0
BOOT_EFI="${BOOT_EFI:-/boot/efi}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) PM_DRY_RUN=1 ;;
    --swapfile) shift; SWAPFILE_SIZE="${1:-8G}" ;;
    --fast-boot) FAST_BOOT=1 ;;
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
  pm_write_file "/etc/ananicy.d/99-ps5-fossilize-oom.rules" "# PS Machine: ensure Steam shader pre-caching yields RAM before Steam/Gamescope
{ \"name\": \"fossilize_replay\", \"type\": \"BG_CPUIO\", \"oom_score_adj\": 500 }
"
  if [[ "${PM_DRY_RUN}" -eq 0 ]] && systemctl is-active --quiet ananicy-cpp 2>/dev/null; then
    systemctl restart ananicy-cpp || true
  fi
fi

# 3. CPU governor: performance (Zen 2 Oberon) — skip if distro ps5-performance.service already manages it
if [[ -f /etc/systemd/system/ps5-performance.service ]] && systemctl is-enabled --quiet ps5-performance.service 2>/dev/null; then
  pm_ok "ps5-performance.service already active/enabled; skipping duplicate ps5-cpu-performance.service"
else
  GOV_SERVICE="/etc/systemd/system/ps5-cpu-performance.service"
  pm_write_file "${GOV_SERVICE}" "[Unit]
Description=PS Machine — Set CPU scaling governor to performance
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
fi

# 4. Stable sysctl defaults for gaming + zram
SYSCTL_CONF="/etc/sysctl.d/90-ps-machine.conf"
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

# 6. Cap systemd journal size (zz- prefix wins lexicographically over distro size.conf)
JOURNAL_CONF="/etc/systemd/journald.conf.d/zz-ps-machine.conf"
pm_write_file "${JOURNAL_CONF}" "[Journal]
SystemMaxUse=100M
"

# 7. Optimize external USB SSD queue (priority 65 runs after 60-persistent-storage.rules)
if [[ "${PM_DRY_RUN}" -eq 0 ]]; then
  for legacy in /etc/udev/rules.d/59-ssd-rotational.rules /etc/udev/rules.d/60-ssd-rotational.rules /etc/udev/rules.d/60-ps5-storage.rules; do
    if [[ -f "${legacy}" ]]; then
      mkdir -p /etc/udev/rules.d.bak
      mv "${legacy}" "/etc/udev/rules.d.bak/$(basename "${legacy}")"
    fi
  done
fi
STORAGE_RULE="/etc/udev/rules.d/65-ps5-storage.rules"
pm_write_file "${STORAGE_RULE}" "# PS Machine: run after 60-persistent-storage.rules so ID_MODEL and parent USB subsystem are available
ACTION==\"add|change\", SUBSYSTEM==\"block\", KERNEL==\"sd[a-z]\", SUBSYSTEMS==\"usb\", ATTR{queue/rotational}=\"0\", ATTR{queue/scheduler}=\"mq-deadline\", ATTR{queue/read_ahead_kb}=\"256\"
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

# 9. Optional cold-boot speedup (--fast-boot): slim autodetect initrd (~53M -> ~12M),
#    non-blocking BT/restore services, parallel kexec preload + reboot.target guard, and kho=off.
if [[ "${FAST_BOOT}" -eq 1 ]]; then
  for svc in ps5-bt-quiet.service bt-connectable.service; do
    if [[ -f "/etc/systemd/system/${svc}" || "${PM_DRY_RUN}" -eq 1 ]]; then
      pm_write_file "/etc/systemd/system/${svc}.d/10-nonblocking.conf" "[Service]
Type=simple
RemainAfterExit=no
"
    fi
  done

  if [[ -f /etc/systemd/system/ps5-auto-restore.service ]]; then
    pm_backup_file /etc/systemd/system/ps5-auto-restore.service
    pm_run sed -i 's/^Before=getty@tty1\.service multi-user\.target/Before=multi-user.target/' /etc/systemd/system/ps5-auto-restore.service
    pm_run sed -i 's/^Type=oneshot/Type=simple/' /etc/systemd/system/ps5-auto-restore.service
  fi

  if [[ -f /etc/systemd/system/systemd-reboot.service.d/kexec.conf ]]; then
    pm_run chown root:root /etc/systemd/system/systemd-reboot.service.d/kexec.conf
    pm_run chmod 0644 /etc/systemd/system/systemd-reboot.service.d/kexec.conf
  fi

  if [[ -f /etc/systemd/system/ps5-kexec-load.service || "${PM_DRY_RUN}" -eq 1 ]]; then
    # Disable any legacy deferred timer (which caused reboots <45s to fall back to Orbis)
    if [[ "${PM_DRY_RUN}" -eq 1 ]] || systemctl is-enabled --quiet ps5-kexec-load.timer 2>/dev/null; then
      pm_run systemctl disable --now ps5-kexec-load.timer || true
    fi
    pm_write_file "/etc/systemd/system/ps5-kexec-load.service" "[Unit]
Description=Preload PS5 Linux kernel for kexec reboot (non-blocking)
After=local-fs.target

[Service]
Type=simple
ExecStart=/bin/sh -c 'if [ -f /boot/efi/bzImage ] && [ -f /boot/efi/initrd.img ] && [ -f /boot/efi/cmdline.txt ]; then /usr/bin/kexec -l /boot/efi/bzImage --initrd=/boot/efi/initrd.img --command-line=\"\$(cat /boot/efi/cmdline.txt)\"; fi'

[Install]
WantedBy=multi-user.target
"
    pm_write_file "/etc/systemd/system/ps5-kexec-ensure.service" "[Unit]
Description=Ensure PS5 kexec kernel is loaded before reboot (prevents Orbis fallback)
DefaultDependencies=no
Before=shutdown.target umount.target reboot.target
After=local-fs.target

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'if [ \"\$(cat /sys/kernel/kexec_loaded 2>/dev/null || echo 0)\" != \"1\" ] && [ -f /boot/efi/bzImage ] && [ -f /boot/efi/initrd.img ] && [ -f /boot/efi/cmdline.txt ]; then /usr/bin/kexec -l /boot/efi/bzImage --initrd=/boot/efi/initrd.img --command-line=\"\$(cat /boot/efi/cmdline.txt)\"; fi'

[Install]
WantedBy=reboot.target
"
    pm_run systemctl daemon-reload
    pm_run systemctl enable ps5-kexec-load.service ps5-kexec-ensure.service
  fi

  # Reclaim ~1.1-1.5 GiB of GPU/TTM-usable RAM otherwise held by KHO scratch CMA (ps5-linux-patches#91)
  CMDLINE_FILE="${BOOT_EFI}/cmdline.txt"
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Ensure kho=off in ${CMDLINE_FILE} to reclaim KHO scratch RAM for GPU/TTM"
  elif [[ -f "${CMDLINE_FILE}" ]] && ! grep -qw 'kho=off' "${CMDLINE_FILE}"; then
    pm_backup_file "${CMDLINE_FILE}"
    cur_line="$(tr '\r\n' '  ' < "${CMDLINE_FILE}" | sed 's/  */ /g; s/^ //; s/ $//')"
    printf '%s kho=off\n' "${cur_line}" > "${CMDLINE_FILE}.new"
    sync
    mv -f "${CMDLINE_FILE}.new" "${CMDLINE_FILE}"
    sync
    pm_ok "Added kho=off to ${CMDLINE_FILE} (reclaims ~1.1-1.5 GiB GPU-usable RAM on next boot)."
  fi

  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Backup ${BOOT_EFI}/{bzImage,initrd.img,cmdline.txt} -> ${BOOT_EFI}/backup-<kver>-full-initrd/"
    pm_log "[dry-run] Enable autodetect (MODULES=(), HOOKS=(base udev autodetect modconf block filesystems fsck)) and rebuild ${BOOT_EFI}/initrd.img"
  elif [[ -f /etc/mkinitcpio.conf && -f "${BOOT_EFI}/initrd.img" ]]; then
    kver="$(uname -r)"
    bdir="${BOOT_EFI}/backup-${kver}-full-initrd"
    mkdir -p "${bdir}"
    if [[ ! -f "${bdir}/initrd.img" ]]; then
      cp -a "${BOOT_EFI}/bzImage" "${BOOT_EFI}/initrd.img" "${BOOT_EFI}/cmdline.txt" "${bdir}/" 2>/dev/null || true
    fi
    pm_backup_file /etc/mkinitcpio.conf
    sed -i 's/^MODULES=.*/MODULES=()/' /etc/mkinitcpio.conf
    sed -i 's/^HOOKS=.*/HOOKS=(base udev autodetect modconf block filesystems fsck)/' /etc/mkinitcpio.conf
    mkinitcpio -k "${kver}" -g "/boot/initrd.img-${kver}"
    new_size="$(stat -c '%s' "/boot/initrd.img-${kver}")"
    if [[ "${new_size}" -lt 2000000 ]]; then
      pm_err "Generated initrd unexpectedly small (${new_size} bytes); keeping existing ${BOOT_EFI}/initrd.img"
      exit 1
    fi
    cp "/boot/initrd.img-${kver}" "${BOOT_EFI}/initrd.img.new"
    sync
    mv -f "${BOOT_EFI}/initrd.img.new" "${BOOT_EFI}/initrd.img"
    sync
    pm_ok "Fast-boot initrd deployed (${new_size} bytes; backup in ${bdir})."
  fi

  if [[ "${PM_DRY_RUN}" -eq 0 ]] && systemctl is-enabled ps5-kexec-load.service >/dev/null 2>&1; then
    systemctl restart ps5-kexec-load.service || true
    pm_ok "Refreshed preloaded kexec kernel with updated initrd/cmdline."
  fi
fi

pm_ok "System module complete."
