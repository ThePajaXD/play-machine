#!/usr/bin/env bash
# Play Machine — Module 04: Gaming Stack & Low-Latency Tuning
# Includes: Decky Loader v4.0.0, Panel de Control (Hooandee), GE-Proton11,
#           Gamescope real-time (--rt + cap_sys_nice + SteamOS3 UI flags),
#           PipeWire low-latency audio (256 @ 48 kHz), optional 8-bit RGB SDR
#           (max_bpc=8) + HDMI FreeSync VRR (hdmi.vrr=1), and optional VRAM sizing.
#
# Tested hardware baseline: PS5 Base CFI-1215A 01X (FW 13.60, MT7921, FLAVA3 1440p @ 120 Hz).
# All defaults are open and freely customizable via flags or environment variables
# for other PS5 revisions (IW620 / Slim VERDE / Pro MT7925) or personal preferences.

set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "${SCRIPT_DIR}/../lib/common.sh"

STEAM_USER="${STEAM_USER:-steam}"
STEAM_HOME="/home/${STEAM_USER}"
DECKY_VERSION="${DECKY_VERSION:-v4.0.0}"
PDC_REPO="${PDC_REPO:-Hooandee/panel-de-control}"
PROTON_PREFIX="${PROTON_PREFIX:-GE-Proton11}"
PIPEWIRE_QUANTUM="${PIPEWIRE_QUANTUM:-256}"
VRAM_HEX="${VRAM_HEX:-}"
BOOT_EFI="${BOOT_EFI:-/boot/efi}"
ENABLE_RGB_8BIT=0
ENABLE_HDMI_VRR=0
SKIP_DECKY=0
SKIP_PDC=0
SKIP_PROTON=0
SKIP_LATENCY=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) PM_DRY_RUN=1 ;;
    --skip-decky) SKIP_DECKY=1 ;;
    --skip-pdc) SKIP_PDC=1 ;;
    --skip-proton) SKIP_PROTON=1 ;;
    --skip-latency) SKIP_LATENCY=1 ;;
    --rgb-8bit) ENABLE_RGB_8BIT=1 ;;
    --enable-vrr) ENABLE_HDMI_VRR=1 ;;
    --quantum) shift; PIPEWIRE_QUANTUM="${1:-256}" ;;
    --vram-hex) shift; VRAM_HEX="${1:-}" ;;
    --decky-version) shift; DECKY_VERSION="${1:-v4.0.0}" ;;
    --user) shift; STEAM_USER="${1:-steam}"; STEAM_HOME="/home/${STEAM_USER}" ;;
    *) pm_err "Unknown option: $1"; exit 1 ;;
  esac
  shift
done

pm_require_root
pm_require_cmd curl
pm_require_cmd python3

DECKY_DIR="${STEAM_HOME}/homebrew"
PLUGINS_DIR="${DECKY_DIR}/plugins"
COMPAT_DIR="${STEAM_HOME}/.local/share/Steam/compatibilitytools.d"

# 1. Decky Loader v4.0.0 (pinned for Steam stable compatibility)
if [[ "${SKIP_DECKY}" -eq 0 ]]; then
  pm_log "Ensuring Decky Loader ${DECKY_VERSION}..."
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Download SteamDeckHomebrew/decky-loader ${DECKY_VERSION} -> ${DECKY_DIR}/services/PluginLoader (with backup)"
    pm_log "[dry-run] systemctl restart plugin_loader.service"
  else
    mkdir -p "${DECKY_DIR}/services" "${PLUGINS_DIR}"
    local_bin="${DECKY_DIR}/services/PluginLoader"
    if [[ -f "${local_bin}" ]]; then
      cp -a "${local_bin}" "${local_bin}.bak"
      pm_log "Backed up existing PluginLoader -> ${local_bin}.bak"
    fi
    url="https://github.com/SteamDeckHomebrew/decky-loader/releases/download/${DECKY_VERSION}/PluginLoader"
    curl -fsSL "${url}" -o "${local_bin}.tmp"
    chmod +x "${local_bin}.tmp"
    mv "${local_bin}.tmp" "${local_bin}"
    systemctl daemon-reload || true
    systemctl enable --now plugin_loader.service || true
    pm_ok "Decky Loader ${DECKY_VERSION} installed."
  fi
fi

# 2. Panel de Control (Hooandee/panel-de-control, owned by root:root)
if [[ "${SKIP_PDC}" -eq 0 ]]; then
  pm_log "Ensuring Panel de Control (${PDC_REPO})..."
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Query latest release of ${PDC_REPO}, extract into ${PLUGINS_DIR}/Panel de Control, chown -R root:root"
  else
    pdc_url="$(curl -fsSL "https://api.github.com/repos/${PDC_REPO}/releases/latest" | python3 -c '
import json, sys
data = json.load(sys.stdin)
for a in data.get("assets", []):
    if a["name"].endswith(".zip"):
        print(a["browser_download_url"])
        break
')"
    if [[ -z "${pdc_url}" ]]; then
      pm_warn "No .zip release asset found for ${PDC_REPO}; skipping."
    else
      tmp_zip="$(mktemp /tmp/pdc-XXXXXX.zip)"
      curl -fsSL "${pdc_url}" -o "${tmp_zip}"
      pm_require_cmd unzip
      mkdir -p "${PLUGINS_DIR}"
      unzip -oq "${tmp_zip}" -d "${PLUGINS_DIR}"
      rm -f "${tmp_zip}"
      if [[ -d "${PLUGINS_DIR}/Panel de Control" ]]; then
        chown -R root:root "${PLUGINS_DIR}/Panel de Control"
      fi
      pm_ok "Panel de Control installed and chowned root:root."
    fi
  fi
fi

# 3. Latest GE-Proton11 from GitHub API
if [[ "${SKIP_PROTON}" -eq 0 ]]; then
  pm_log "Checking latest ${PROTON_PREFIX} release..."
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Query GloriousEggroll/proton-ge-custom for latest ${PROTON_PREFIX}*, verify sha512sum if available, extract to ${COMPAT_DIR}"
  else
    read -r tag tar_url sum_url < <(curl -fsSL "https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases?per_page=15" | python3 -c "
import json, sys
prefix = '${PROTON_PREFIX}'
for rel in json.load(sys.stdin):
    tag = rel.get('tag_name', '')
    if tag.startswith(prefix):
        tar = next((a['browser_download_url'] for a in rel.get('assets', []) if a['name'].endswith('.tar.gz')), '')
        sha = next((a['browser_download_url'] for a in rel.get('assets', []) if a['name'].endswith('.sha512sum')), '')
        if tar:
            print(tag, tar, sha)
            break
")
    if [[ -z "${tag:-}" ]]; then
      pm_warn "No release matching ${PROTON_PREFIX}* found."
    elif [[ -d "${COMPAT_DIR}/${tag}" ]]; then
      pm_ok "Already installed: ${tag}"
    else
      mkdir -p "${COMPAT_DIR}"
      tmp_dir="$(mktemp -d /tmp/ge-proton-XXXXXX)"
      tar_file="${tmp_dir}/${tag}.tar.gz"
      curl -fL --progress-bar "${tar_url}" -o "${tar_file}"
      if [[ -n "${sum_url:-}" ]]; then
        sum_file="${tmp_dir}/${tag}.sha512sum"
        curl -fsSL "${sum_url}" -o "${sum_file}"
        (cd "${tmp_dir}" && sha512sum -c "${sum_file}")
      fi
      tar -xzf "${tar_file}" -C "${COMPAT_DIR}"
      chown -R "${STEAM_USER}:${STEAM_USER}" "${COMPAT_DIR}/${tag}"
      rm -rf "${tmp_dir}"
      pm_ok "Installed ${tag} into ${COMPAT_DIR}"
    fi
  fi
fi

# 4. Low-latency Gamescope RT + PipeWire audio tuning (tested on CFI-1215A, freely customizable)
if [[ "${SKIP_LATENCY}" -eq 0 ]]; then
  if [[ -x /usr/bin/gamescope ]] && command -v setcap >/dev/null 2>&1; then
    pm_run setcap "cap_sys_nice=eip" /usr/bin/gamescope
  fi
  if [[ -f /usr/bin/gamescope-session-ps5 ]]; then
    if ! grep -q -- '--rt' /usr/bin/gamescope-session-ps5; then
      pm_backup_file /usr/bin/gamescope-session-ps5
      pm_run sed -i 's|--backend drm \\|--backend drm \\\n    --rt \\|' /usr/bin/gamescope-session-ps5
      pm_ok "Enabled Gamescope --rt real-time scheduling."
    fi
    if ! grep -q -- '-steamos3' /usr/bin/gamescope-session-ps5; then
      pm_backup_file /usr/bin/gamescope-session-ps5
      pm_run sed -i 's|/usr/bin/steam -gamepadui$|/usr/bin/steam -gamepadui -steamos3 -steampal|' /usr/bin/gamescope-session-ps5
      pm_ok "Enabled SteamOS3 performance UI flags (-steamos3 -steampal)."
    fi
  fi

  PW_CONF="${STEAM_HOME}/.config/pipewire/pipewire.conf.d/99-play-machine-low-latency.conf"
  pm_write_file "${PW_CONF}" "context.properties = {
    default.clock.rate = 48000
    default.clock.allowed-rates = [ 44100 48000 ]
    default.clock.quantum = ${PIPEWIRE_QUANTUM}
    default.clock.min-quantum = 128
    default.clock.max-quantum = 1024
}
"
  if [[ "${PM_DRY_RUN}" -eq 0 && -d "${STEAM_HOME}/.config/pipewire" ]]; then
    chown -R "${STEAM_USER}:${STEAM_USER}" "${STEAM_HOME}/.config/pipewire"
  fi
fi

# 5. Optional VRAM sizing in /boot/efi/vram.txt (e.g. --vram-hex 0x100000000 for 4 GiB)
if [[ -n "${VRAM_HEX}" ]]; then
  VRAM_FILE="${BOOT_EFI}/vram.txt"
  pm_backup_file "${VRAM_FILE}"
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Write ${VRAM_HEX} -> ${VRAM_FILE} (takes effect on next cold boot)"
  else
    printf '%s\n' "${VRAM_HEX}" > "${VRAM_FILE}.new"
    sync
    mv -f "${VRAM_FILE}.new" "${VRAM_FILE}"
    sync
    pm_ok "Updated ${VRAM_FILE} to ${VRAM_HEX} (applies on next cold boot)."
  fi
fi

# 6. Optional 8-bit RGB SDR lock (max_bpc=8 for clean HDMI 2.0 1440p@120Hz bandwidth)
if [[ "${ENABLE_RGB_8BIT}" -eq 1 ]]; then
  pm_write_file "/usr/local/bin/dp-link-lock" "#!/bin/sh
# Play Machine: lock DP-1 to 8-bit RGB SDR (bpc=8) for HDMI 2.0 1440p@120Hz + FreeSync headroom.
f=/sys/kernel/debug/dri/0/DP-1/max_bpc
mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug
for i in \$(seq 60); do [ -e \"\$f\" ] && break; sleep 0.5; done
[ -e \"\$f\" ] && echo 8 > \"\$f\" 2>/dev/null || true
exit 0
" 0755
  if [[ "${PM_DRY_RUN}" -eq 0 && -w /sys/kernel/debug/dri/0/DP-1/max_bpc ]]; then
    echo 8 > /sys/kernel/debug/dri/0/DP-1/max_bpc 2>/dev/null || true
  fi
fi

# 7. Optional HDMI FreeSync VRR kernel parameter (FLAVA3 60/120 Hz monitors with FreeSync EDID)
if [[ "${ENABLE_HDMI_VRR}" -eq 1 ]]; then
  CMDLINE_FILE="${BOOT_EFI}/cmdline.txt"
  if [[ -f "${CMDLINE_FILE}" ]] && grep -qw "hdmi.vrr=1" "${CMDLINE_FILE}"; then
    pm_ok "hdmi.vrr=1 already present in ${CMDLINE_FILE}"
  else
    pm_backup_file "${CMDLINE_FILE}"
    if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
      pm_log "[dry-run] Append hdmi.vrr=1 to ${CMDLINE_FILE} (applies on next reboot)"
    elif [[ -f "${CMDLINE_FILE}" ]]; then
      cur_line="$(tr -d '\r\n' < "${CMDLINE_FILE}")"
      printf '%s hdmi.vrr=1\n' "${cur_line}" > "${CMDLINE_FILE}.new"
      sync
      mv -f "${CMDLINE_FILE}.new" "${CMDLINE_FILE}"
      sync
      pm_ok "Enabled hdmi.vrr=1 in ${CMDLINE_FILE} (applies on next reboot)."
    fi
  fi
fi

pm_ok "Gaming stack module complete."
