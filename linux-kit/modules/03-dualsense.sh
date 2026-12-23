#!/usr/bin/env bash
# Play Machine — Module 03: DualSense Bluetooth Stability & Fast Reconnect
# Verified on real PS5 FW 13.60 + CachyOS/SteamOS PS5 (kernel 7.3.3-1).
#
# Key community-verified fixes (BlueZ + PS5-CachyOS):
#   1. UserspaceHID=true in /etc/bluetooth/input.conf (fixes HIDP reconnect errors).
#   2. Never spam active `bluetoothctl connect` on USB unplug — it collides with
#      the controller's own incoming connection (errno 114: Operation already in progress).
#   3. Fast-polling bt-connectable.service (`sleep 0.2`) keeps adapter connectable
#      without stalling multi-user.target.
#   4. 99-ps5-bt-no-phantom.rules prevents the 45s MediaTek BT boot hang & phantom hci1.
#   5. Pairs cleanly alongside ps5-linux-loader's ps5-bt-sync / ps5-bt-import service.
#   6. Note: BlueZ's optional `sixaxis` plugin (bluez-plugins) enables USB-cable
#      auto-pairing like Orbis OS on distributions that compile it in.

set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

EXPLICIT_MAC=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) PM_DRY_RUN=1 ;;
    --mac) shift; EXPLICIT_MAC="${1:-}" ;;
    *) pm_err "Unknown option: $1"; exit 1 ;;
  esac
  shift
done

pm_require_root

# 1. Full DualSense / DualSense Edge udev rules (USB + BT + input + LEDs)
UDEV_RULE="/etc/udev/rules.d/70-ps5-dualsense.rules"
pm_write_file "${UDEV_RULE}" "# Sony DualSense (054c:0ce6) & DualSense Edge (054c:0df2) - USB & Bluetooth
KERNEL==\"hidraw*\", ATTRS{idVendor}==\"054c\", ATTRS{idProduct}==\"0ce6\", MODE=\"0660\", TAG+=\"uaccess\"
KERNEL==\"hidraw*\", ATTRS{idVendor}==\"054c\", ATTRS{idProduct}==\"0df2\", MODE=\"0660\", TAG+=\"uaccess\"
KERNEL==\"hidraw*\", KERNELS==\"*054C:0CE6*\", MODE=\"0660\", TAG+=\"uaccess\"
KERNEL==\"hidraw*\", KERNELS==\"*054C:0DF2*\", MODE=\"0660\", TAG+=\"uaccess\"

SUBSYSTEM==\"input\", KERNEL==\"event*|js*\", KERNELS==\"*054C:0CE6*\", MODE=\"0660\", TAG+=\"uaccess\"
SUBSYSTEM==\"input\", KERNEL==\"event*|js*\", KERNELS==\"*054C:0DF2*\", MODE=\"0660\", TAG+=\"uaccess\"

SUBSYSTEM==\"leds\", KERNELS==\"*054C:0CE6*\", RUN+=\"/bin/sh -c 'chmod 0666 %S%p/brightness %S%p/multi_intensity 2>/dev/null || true'\"
SUBSYSTEM==\"leds\", KERNELS==\"*054C:0DF2*\", RUN+=\"/bin/sh -c 'chmod 0666 %S%p/brightness %S%p/multi_intensity 2>/dev/null || true'\"
"

# 2. Prevent phantom hci1 controller & 45s MediaTek BT boot hang on PS5
NO_PHANTOM="/etc/udev/rules.d/99-ps5-bt-no-phantom.rules"
pm_write_file "${NO_PHANTOM}" "# PS5 internal BT (Marvell 1286:2059): keep btusb off interface 1.2 (phantom hci1)
ACTION==\"add\", SUBSYSTEM==\"usb\", ATTRS{idVendor}==\"1286\", ATTRS{idProduct}==\"2059\", ATTR{bInterfaceNumber}==\"02\", ATTR{authorized}=\"0\"

# PS5 internal BT (MediaTek 0e8d:3603):
# - Interface 02 (BT_ISO_If): causes command 0xfd98 tx timeout (-110) and 45s USB reset hang at boot
# - Interfaces 03 & 04: register phantom second HCI controller (hci1) that poisons hci0
ACTION==\"add\", SUBSYSTEM==\"usb\", ATTRS{idVendor}==\"0e8d\", ATTRS{idProduct}==\"3603\", ATTR{bInterfaceNumber}==\"02\", ATTR{authorized}=\"0\"
ACTION==\"add\", SUBSYSTEM==\"usb\", ATTRS{idVendor}==\"0e8d\", ATTRS{idProduct}==\"3603\", ATTR{bInterfaceNumber}==\"03\", ATTR{authorized}=\"0\"
ACTION==\"add\", SUBSYSTEM==\"usb\", ATTRS{idVendor}==\"0e8d\", ATTRS{idProduct}==\"3603\", ATTR{bInterfaceNumber}==\"04\", ATTR{authorized}=\"0\"
"

# 3. Low-latency Bluetooth auto-enable & fast reconnect policy
BT_CONF="/etc/bluetooth/main.conf"
pm_write_file "${BT_CONF}" "[General]
PairableTimeout=0
JustWorksRepairing=always
DiscoverableTimeout = 0
AlwaysPairable = true
FastConnectable = true
[LE]
MinConnectionInterval=6
MaxConnectionInterval=9
ConnectionLatency=0
[Policy]
AutoEnable=true
ReconnectAttempts=7
ReconnectIntervals=1,2,4,8,16,32,64
"

# 4. Critical BlueZ DualSense reconnect fix (prevents HIDP connection errors)
BT_INPUT="/etc/bluetooth/input.conf"
pm_write_file "${BT_INPUT}" "[General]
UserspaceHID=true
ClassicBondedOnly=false
"

# 5. Fast-polling bt-connectable.service (accepts incoming DualSense connections cleanly)
BT_CONN_SVC="/etc/systemd/system/bt-connectable.service"
pm_write_file "${BT_CONN_SVC}" "[Unit]
Description=Make Bluetooth adapter accept incoming connections (DualSense reconnect)
After=bluetooth.service
Requires=bluetooth.service
PartOf=bluetooth.service

[Service]
Type=oneshot
ExecStart=/bin/bash -c \"for i in {1..100}; do if bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then btmgmt --index 0 connectable on && btmgmt --index 0 bondable on && exit 0; fi; sleep 0.2; done; exit 1\"
RemainAfterExit=yes

[Install]
WantedBy=bluetooth.target multi-user.target
"

if command -v udevadm >/dev/null 2>&1 || [[ "${PM_DRY_RUN}" -eq 1 ]]; then
  pm_run udevadm control --reload-rules
  pm_run udevadm trigger --subsystem-match=hidraw
fi
if command -v systemctl >/dev/null 2>&1 || [[ "${PM_DRY_RUN}" -eq 1 ]]; then
  pm_run systemctl daemon-reload
  pm_run systemctl enable --now bluetooth.service
  pm_run systemctl enable --now bt-connectable.service
fi

# 6. Trust paired DualSense controllers (do NOT actively call bluetoothctl connect)
if [[ -n "${EXPLICIT_MAC}" ]]; then
  pm_require_cmd bluetoothctl
  pm_run bluetoothctl trust "${EXPLICIT_MAC}"
elif [[ "${PM_DRY_RUN}" -eq 1 ]]; then
  pm_log "[dry-run] Would ensure paired DualSense controllers are Trusted (without forcing connect)."
else
  if command -v bluetoothctl >/dev/null 2>&1; then
    while IFS= read -r line; do
      if echo "${line}" | grep -Eqi 'DualSense|Wireless Controller'; then
        mac="$(echo "${line}" | awk '{print $2}')"
        pm_run bluetoothctl trust "${mac}"
      fi
    done < <(bluetoothctl devices Paired 2>/dev/null || true)
  fi
fi

pm_ok "DualSense module complete. (Press PS button wirelessly to reconnect; avoid plugging USB while already connected via BT.)"
