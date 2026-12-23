#!/usr/bin/env bash
# Play Machine — Module 01: Network (MT7921 + IPv4 stability)

set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

NM_PROFILE="${NM_PROFILE:-}"
DNS_SERVERS="${DNS_SERVERS:-1.1.1.1,8.8.8.8}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) PM_DRY_RUN=1 ;;
    --profile) shift; NM_PROFILE="${1:-}" ;;
    --dns) shift; DNS_SERVERS="${1:-1.1.1.1,8.8.8.8}" ;;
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

# 2. Prefer IPv4 in glibc resolver to avoid timeouts when IPv6 is disabled
GAI_CONF="/etc/gai.conf"
pm_ensure_line "${GAI_CONF}" "precedence ::ffff:0:0/96  100"

# 3. Optional: harden a specific NetworkManager profile (e.g. mobile hotspot)
if [[ -n "${NM_PROFILE}" ]]; then
  pm_require_cmd nmcli
  pm_log "Configuring NetworkManager profile: ${NM_PROFILE}"
  pm_run nmcli connection modify "${NM_PROFILE}" \
    ipv4.dns "${DNS_SERVERS}" \
    ipv4.ignore-auto-dns yes \
    connection.metered no \
    ipv6.method disabled
  pm_ok "Profile '${NM_PROFILE}' updated (DNS=${DNS_SERVERS}, IPv6 disabled)."
else
  pm_log "Tip: pass --profile \"<SSID>\" to apply DNS (${DNS_SERVERS}) and disable IPv6 on a hotspot/Wi-Fi profile."
fi

# 4. Reload NetworkManager config safely
if command -v nmcli >/dev/null 2>&1 || [[ "${PM_DRY_RUN}" -eq 1 ]]; then
  pm_run nmcli general reload
fi

pm_ok "Network module complete. (Note: if Steam starts offline showing 0.0.0.0:80, restart the steam client in Gaming Mode.)"
