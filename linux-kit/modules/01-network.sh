#!/usr/bin/env bash
# PS Machine — Module 01: Network (MT7921 + IPv4 stability)

set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

NM_PROFILE="${NM_PROFILE:-}"
DNS_SERVERS="${DNS_SERVERS:-1.1.1.1,8.8.8.8}"
WAIT_ONLINE_CAP="${WAIT_ONLINE_CAP:-6}"
SKIP_WAIT_ONLINE=0
WIRELESS_REGDOM="${WIRELESS_REGDOM:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) PM_DRY_RUN=1 ;;
    --profile) shift; NM_PROFILE="${1:-}" ;;
    --dns) shift; DNS_SERVERS="${1:-1.1.1.1,8.8.8.8}" ;;
    --wait-online-cap) shift; WAIT_ONLINE_CAP="${1:-6}" ;;
    --skip-wait-online) SKIP_WAIT_ONLINE=1 ;;
    --regdom) shift; WIRELESS_REGDOM="${1:-}" ;;
    *) pm_err "Unknown option: $1"; exit 1 ;;
  esac
  shift
done

pm_require_root

# 1. Disable MediaTek MT7921 Wi-Fi power saving and random MAC scanning
NM_CONF="/etc/NetworkManager/conf.d/ps5-wifi-powersave.conf"
pm_write_file "${NM_CONF}" "[connection]
wifi.powersave = 2

[device]
wifi.scan-rand-mac-address = no
"

# 2. Prefer IPv4 in glibc resolver & use systemd-resolved stub (/etc/resolv.conf -> 127.0.0.53)
#    so Steam never stalls on 0.0.0.0:0 when starting before Wi-Fi DHCP finishes.
GAI_CONF="/etc/gai.conf"
pm_ensure_line "${GAI_CONF}" "precedence ::ffff:0:0/96  100"
if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
  pm_log "[dry-run] Point /etc/resolv.conf -> /run/systemd/resolve/stub-resolv.conf if systemd-resolved is active"
elif [[ -f /run/systemd/resolve/stub-resolv.conf ]] && systemctl is-active --quiet systemd-resolved 2>/dev/null; then
  if [[ ! -L /etc/resolv.conf ]]; then
    pm_backup_file /etc/resolv.conf
  fi
  ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
  pm_ok "Linked /etc/resolv.conf -> /run/systemd/resolve/stub-resolv.conf (127.0.0.53)."
fi

# 3. Optional: harden a specific NetworkManager profile (e.g. mobile hotspot)
if [[ -n "${NM_PROFILE}" ]]; then
  pm_require_cmd nmcli
  pm_log "Configuring NetworkManager profile: ${NM_PROFILE}"
  pm_run nmcli connection modify "${NM_PROFILE}" \
    ipv4.dns "${DNS_SERVERS}" \
    ipv4.ignore-auto-dns yes \
    connection.metered no \
    connection.autoconnect-retries 0 \
    ipv6.method disabled
  pm_ok "Profile '${NM_PROFILE}' updated (DNS=${DNS_SERVERS}, IPv6 disabled)."
else
  pm_log "Tip: pass --profile \"<SSID>\" to apply DNS (${DNS_SERVERS}) and disable IPv6 on a hotspot/Wi-Fi profile."
fi

# 4. Cap NetworkManager-wait-online (non-blocking) so Steam avoids 0.0.0.0 offline boot race
if [[ "${SKIP_WAIT_ONLINE}" -eq 0 ]]; then
  WAIT_DROPIN="/etc/systemd/system/NetworkManager-wait-online.service.d/10-ps5-fast-timeout.conf"
  pm_write_file "${WAIT_DROPIN}" "[Service]
ExecStart=
ExecStart=-/usr/bin/nm-online -s -q -t ${WAIT_ONLINE_CAP}
"
  if command -v systemctl >/dev/null 2>&1 || [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_run systemctl daemon-reload
    pm_run systemctl enable NetworkManager-wait-online.service
  fi
fi

# 5. Optional: set regulatory domain (fixes udev set-wireless-regdom exit code 1)
if [[ -n "${WIRELESS_REGDOM}" ]]; then
  REGDOM_FILE="/etc/conf.d/wireless-regdom"
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Set WIRELESS_REGDOM=\"${WIRELESS_REGDOM}\" in ${REGDOM_FILE}"
  elif [[ -f "${REGDOM_FILE}" ]]; then
    pm_backup_file "${REGDOM_FILE}"
    if grep -Eq "^#?WIRELESS_REGDOM=\"${WIRELESS_REGDOM}\"" "${REGDOM_FILE}"; then
      sed -i -E "s|^#?WIRELESS_REGDOM=\"${WIRELESS_REGDOM}\"|WIRELESS_REGDOM=\"${WIRELESS_REGDOM}\"|" "${REGDOM_FILE}"
    else
      printf 'WIRELESS_REGDOM="%s"\n' "${WIRELESS_REGDOM}" >> "${REGDOM_FILE}"
    fi
    pm_ok "Set WIRELESS_REGDOM=${WIRELESS_REGDOM} in ${REGDOM_FILE}"
  fi
fi

# 6. Reload NetworkManager config safely
if command -v nmcli >/dev/null 2>&1 || [[ "${PM_DRY_RUN}" -eq 1 ]]; then
  pm_run nmcli general reload
fi

pm_ok "Network module complete."
