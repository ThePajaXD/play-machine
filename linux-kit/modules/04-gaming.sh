#!/usr/bin/env bash
# PS Machine — Module 04: Gaming Stack & Low-Latency Tuning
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
ENABLE_STEAMOS_UI=0
ENABLE_S3=0
ENABLE_BOOT_SPLASH=0
SHADER_BG_THREADS="${SHADER_BG_THREADS:-4}"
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
    --steamos-ui) ENABLE_STEAMOS_UI=1 ;;
    --enable-s3) ENABLE_S3=1 ;;
    --boot-splash) ENABLE_BOOT_SPLASH=1 ;;
    --shader-threads) shift; SHADER_BG_THREADS="${1:-4}" ;;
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
      mkdir -p "${PLUGINS_DIR}"
      python3 - "${tmp_zip}" "${PLUGINS_DIR}" <<'PY'
import os, sys, zipfile
zpath, dest = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(zpath, "r") as zf:
    for info in zf.infolist():
        out = zf.extract(info, dest)
        mode = info.external_attr >> 16
        if mode:
            os.chmod(out, mode & 0o7777)
PY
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

# 4. Low-latency Gamescope RT + sRGB DRM guard + PipeWire audio + Steam shader cap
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
    # Note: -steamos3 triggers SteamOS atomupd checks that block OOBE on fresh CachyOS installs;
    # keep it strictly opt-in via --steamos-ui (post-OOBE only).
    if [[ "${ENABLE_STEAMOS_UI}" -eq 1 ]] && ! grep -q -- '-steamos3' /usr/bin/gamescope-session-ps5; then
      pm_backup_file /usr/bin/gamescope-session-ps5
      pm_run sed -i 's|/usr/bin/steam -gamepadui$|/usr/bin/steam -gamepadui -steamos3 -steampal|' /usr/bin/gamescope-session-ps5
      pm_ok "Enabled SteamOS3 performance UI flags (-steamos3 -steampal)."
    fi
  fi

  # When --steamos-ui is enabled, match Desktop steam.desktop with -steamos3 (prevents Steam
  # client re-updates on Gaming Mode <-> Desktop switch) and stub steamos-update (exit 7 = up to date).
  if [[ "${ENABLE_STEAMOS_UI}" -eq 1 ]]; then
    if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
      pm_log "[dry-run] Create ${STEAM_HOME}/.local/share/applications/steam.desktop with -steamos3"
    elif [[ -f /usr/share/applications/steam.desktop ]]; then
      mkdir -p "${STEAM_HOME}/.local/share/applications"
      dst_desk="${STEAM_HOME}/.local/share/applications/steam.desktop"
      pm_backup_file "${dst_desk}"
      cp /usr/share/applications/steam.desktop "${dst_desk}"
      sed -i -E '/-steamos3/!s#^(Exec=(/usr/bin/)?steam)( |$)#\1 -steamos3\3#' "${dst_desk}"
      chown -R "${STEAM_USER}:${STEAM_USER}" "${STEAM_HOME}/.local/share/applications"
      pm_ok "Synced desktop steam.desktop with -steamos3."
    fi
    pm_write_file "/usr/bin/steamos-polkit-helpers/steamos-update" "#!/bin/sh
# PS Machine (MIT): rolling-release distro managed via pacman/linux-kit; return 7 (up to date).
exit 7
" 0755
    pm_write_file "/usr/bin/steamos-polkit-helpers/jupiter-biosupdate" "#!/bin/sh
# PS Machine (MIT): PS5 has no Steam Deck BIOS updater; exit 0 reports no BIOS update needed.
exit 0
" 0755
  fi

  # Upstream ps5-linux-image sRGB override: prevents BT2020_RGB black screens on PS5 DP->HDMI bridge
  GS_LUA="${STEAM_HOME}/.config/gamescope/scripts/ps5-display.lua"
  pm_write_file "${GS_LUA}" "-- Force sRGB colorimetry so gamescope does not set BT2020_RGB on the DP
-- connector. The PS5's internal DP->HDMI bridge cannot correctly translate
-- BT2020 signalling to HDMI, causing a black screen.
gamescope.config.known_displays.ps5_srgb_override = {
    pretty_name = \"PS5 sRGB Override\",
    hdr = {
        supported = false,
        force_enabled = false,
        eotf = gamescope.eotf.gamma22,
        max_content_light_level = 400,
        max_frame_average_luminance = 400,
        min_content_light_level = 0.5
    },
    colorimetry = {
        r = { x = 0.640, y = 0.330 },
        g = { x = 0.300, y = 0.600 },
        b = { x = 0.150, y = 0.060 },
        w = { x = 0.3127, y = 0.3290 }
    },
    matches = function(display)
        debug(\"[ps5_srgb_override] Forcing sRGB for PS5 external display\")
        return 100
    end
}
debug(\"Registered PS5 sRGB display override\")
"
  if [[ "${PM_DRY_RUN}" -eq 0 && -d "${STEAM_HOME}/.config/gamescope" ]]; then
    chown -R "${STEAM_USER}:${STEAM_USER}" "${STEAM_HOME}/.config/gamescope"
  fi

  # Cap Steam background shader pre-caching threads to prevent OOM spikes on 10.5 GiB RAM PS5
  STEAM_DEV_CFG="${STEAM_HOME}/.local/share/Steam/steam_dev.cfg"
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Ensure unShaderBackgroundProcessingThreads ${SHADER_BG_THREADS} in ${STEAM_DEV_CFG}"
  elif [[ -d "${STEAM_HOME}/.local/share/Steam" ]]; then
    if [[ -f "${STEAM_DEV_CFG}" ]] && grep -q '^unShaderBackgroundProcessingThreads' "${STEAM_DEV_CFG}"; then
      sed -i "s/^unShaderBackgroundProcessingThreads .*/unShaderBackgroundProcessingThreads ${SHADER_BG_THREADS}/" "${STEAM_DEV_CFG}"
    else
      printf 'unShaderBackgroundProcessingThreads %s\n' "${SHADER_BG_THREADS}" >> "${STEAM_DEV_CFG}"
    fi
    chown "${STEAM_USER}:${STEAM_USER}" "${STEAM_DEV_CFG}"
    pm_ok "Set unShaderBackgroundProcessingThreads ${SHADER_BG_THREADS} in ${STEAM_DEV_CFG}"
  fi

  PW_LEGACY="${STEAM_HOME}/.config/pipewire/pipewire.conf.d/99-play-machine-low-latency.conf"
  PW_CONF="${STEAM_HOME}/.config/pipewire/pipewire.conf.d/99-ps-machine-low-latency.conf"
  if [[ -f "${PW_LEGACY}" && "${PW_LEGACY}" != "${PW_CONF}" ]]; then
    pm_backup_file "${PW_LEGACY}"
    pm_run mv -f "${PW_LEGACY}" "${PW_CONF}"
  fi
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
# PS Machine: lock DP-1 to 8-bit RGB SDR (bpc=8) for HDMI 2.0 1440p@120Hz + FreeSync headroom.
f=/sys/kernel/debug/dri/0/DP-1/max_bpc
mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug
for i in \$(seq 300); do [ -e \"\$f\" ] && break; sleep 0.1; done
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
      if systemctl is-enabled ps5-kexec-load.service >/dev/null 2>&1; then
        systemctl restart ps5-kexec-load.service || true
      fi
      pm_ok "Enabled hdmi.vrr=1 in ${CMDLINE_FILE} (applies on next reboot)."
    fi
  fi
fi

# 8. Optional S3 Rest Mode (requires kernel-7.3.3-770c0a6+ with PR #98/#99, FW 3.00-13.60)
if [[ "${ENABLE_S3}" -eq 1 ]]; then
  CMDLINE_FILE="${BOOT_EFI}/cmdline.txt"
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Append S3_RESUME_ENABLED=1 mem_sleep_default=deep to ${CMDLINE_FILE}"
  elif [[ -f "${CMDLINE_FILE}" ]]; then
    pm_backup_file "${CMDLINE_FILE}"
    cur_line="$(tr '\r\n' '  ' < "${CMDLINE_FILE}" | sed 's/  */ /g; s/^ //; s/ $//')"
    for opt in S3_RESUME_ENABLED=1 mem_sleep_default=deep; do
      case " ${cur_line} " in
        *" ${opt} "*) ;;
        *) cur_line="${cur_line} ${opt}" ;;
      esac
    done
    printf '%s\n' "${cur_line}" > "${CMDLINE_FILE}.new"
    sync
    mv -f "${CMDLINE_FILE}.new" "${CMDLINE_FILE}"
    sync
    if systemctl is-enabled ps5-kexec-load.service >/dev/null 2>&1; then
      systemctl restart ps5-kexec-load.service || true
    fi
    pm_ok "Enabled S3_RESUME_ENABLED=1 mem_sleep_default=deep in ${CMDLINE_FILE}."
  fi

  pm_write_file "/etc/systemd/sleep.conf.d/99-ps5-no-sleep.conf" "[Sleep]
AllowSuspend=yes
AllowHibernation=no
AllowSuspendThenHibernate=no
AllowHybridSleep=no
"
  pm_write_file "/etc/systemd/logind.conf.d/99-ps5-power.conf" "[Login]
HandlePowerKey=poweroff
HandleSuspendKey=suspend
HandleHibernateKey=ignore
"
  pm_write_file "/etc/systemd/system-sleep/98-ps5-dp-link-lock-resume.sh" "#!/usr/bin/env bash
# PS Machine: re-apply 8-bit RGB SDR (max_bpc=8) after S3 resume.
[ \"\${1:-}\" = \"post\" ] || exit 0
if [ -x /usr/local/bin/dp-link-lock ]; then
  /usr/local/bin/dp-link-lock >/dev/null 2>&1 || true
fi
exit 0
" 0755
  pm_write_file "/etc/systemd/system-sleep/99-ps5-mt7921-resume.sh" "#!/usr/bin/env bash
# PS Machine: recover MT7921 Wi-Fi after S3 resume only if interface failed to return.
set -u
[ \"\${1:-}\" = \"post\" ] || exit 0
sleep 2
if ! ip link show wlp64s0f7 >/dev/null 2>&1; then
  modprobe -r mt7921e 2>/dev/null || true
  sleep 1
  modprobe mt7921e 2>/dev/null || true
  sleep 2
  nmcli networking off 2>/dev/null || true
  nmcli networking on 2>/dev/null || true
fi
exit 0
" 0755
fi

# 9. Optional PS Machine Boot Splash & Steam Startup Movie (--boot-splash)
if [[ "${ENABLE_BOOT_SPLASH}" -eq 1 ]]; then
  TOOLS_DIR="${SCRIPT_DIR}/../tools"
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    pm_log "[dry-run] Install plymouth, populate /usr/share/plymouth/themes/ps-machine/ (all two-step PNGs + 520x340 watermark.png)"
    pm_log "[dry-run] Silence /boot/efi/cmdline.txt (remove console=tty0, add quiet splash loglevel=3 plymouth.ignore-serial-consoles)"
    pm_log "[dry-run] Silence tty1 (~/.hushlogin, getty@tty1 --noissue + After=dp-link-lock.service) and wire plymouth quit --retain-splash"
    pm_log "[dry-run] Generate deck_startup.webm + symlink steam_os_startup.webm in ${STEAM_HOME}/.local/share/Steam/config/uioverrides/movies/"
  else
    command -v plymouthd >/dev/null 2>&1 || pacman -S --needed --noconfirm plymouth
    THEME_DIR="/usr/share/plymouth/themes/ps-machine"
    mkdir -p "${THEME_DIR}"
    cp -a /usr/share/plymouth/themes/spinner/animation-*.png /usr/share/plymouth/themes/spinner/throbber-*.png "${THEME_DIR}/" 2>/dev/null || true
    for req_png in lock.png bullet.png entry.png capslock.png keyboard.png keymap-render.png; do
      if [[ -f "/usr/share/plymouth/themes/spinner/${req_png}" ]]; then
        cp -a "/usr/share/plymouth/themes/spinner/${req_png}" "${THEME_DIR}/"
      fi
    done
    if python3 -c "import PIL" 2>/dev/null && [[ -f "${TOOLS_DIR}/gen-plymouth-watermark.py" ]]; then
      python3 "${TOOLS_DIR}/gen-plymouth-watermark.py" "${THEME_DIR}/watermark.png"
    fi
    pm_write_file "${THEME_DIR}/ps-machine.plymouth" "[Plymouth Theme]
Name=PS Machine
Description=Minimalist dark console boot splash with PS Machine logo and spinner
ModuleName=two-step

[two-step]
Font=Adwaita Sans 12
TitleFont=Adwaita Sans Light 26
MonospaceFont=Adwaita Mono 12
ImageDir=/usr/share/plymouth/themes/ps-machine
DialogHorizontalAlignment=.5
DialogVerticalAlignment=.382
TitleHorizontalAlignment=.5
TitleVerticalAlignment=.382
HorizontalAlignment=.5
VerticalAlignment=.68
WatermarkHorizontalAlignment=.5
WatermarkVerticalAlignment=.44
Transition=none
TransitionDuration=0.0
BackgroundStartColor=0x0b0e14
BackgroundEndColor=0x0b0e14
ProgressBarBackgroundColor=0x262c38
ProgressBarForegroundColor=0xf2f5fa
MessageBelowAnimation=true
UseFirmwareBackground=false

[boot-up]
UseEndAnimation=false
UseFirmwareBackground=false

[shutdown]
UseEndAnimation=false
UseFirmwareBackground=false

[reboot]
UseEndAnimation=false
UseFirmwareBackground=false
"
    pm_write_file "/etc/plymouth/plymouthd.conf" "[Daemon]
Theme=ps-machine
ShowDelay=0
DeviceTimeout=15
"
    mkdir -p /etc/systemd/system/sysinit.target.wants
    ln -sf /usr/lib/systemd/system/plymouth-start.service /etc/systemd/system/sysinit.target.wants/plymouth-start.service
    systemctl mask plymouth-quit.service plymouth-quit-wait.service || true

    # Silence tty1 & keep Plymouth visible until dp-link-lock finishes
    touch "${STEAM_HOME}/.hushlogin"
    chown "${STEAM_USER}:${STEAM_USER}" "${STEAM_HOME}/.hushlogin"
    pm_write_file "/etc/systemd/system/getty@tty1.service.d/20-ps-machine-quiet.conf" "[Unit]
After=dp-link-lock.service

[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin ${STEAM_USER} --noclear --noissue %I \$TERM
"
    if [[ -f /usr/bin/gamescope-session-ps5 ]] && ! grep -q 'plymouth quit' /usr/bin/gamescope-session-ps5; then
      pm_backup_file /usr/bin/gamescope-session-ps5
      python3 - <<'PY'
p = "/usr/bin/gamescope-session-ps5"
s = open(p, "r", encoding="utf-8").read()
needle = "/usr/bin/gamescope \\"
if needle in s:
    s = s.replace(needle, "sudo -n /usr/bin/plymouth quit --retain-splash 2>/dev/null || true\n\n" + needle, 1)
    open(p, "w", encoding="utf-8").write(s)
PY
      chmod 0755 /usr/bin/gamescope-session-ps5
    fi

    CMDLINE_FILE="${BOOT_EFI}/cmdline.txt"
    if [[ -f "${CMDLINE_FILE}" ]]; then
      pm_backup_file "${CMDLINE_FILE}"
      cur_line="$(tr '\r\n' '  ' < "${CMDLINE_FILE}" | sed 's/  */ /g; s/^ //; s/ $//; s/ console=tty0//g; s/^console=tty0 //g')"
      for opt in quiet splash loglevel=3 rd.udev.log_level=3 vt.global_cursor_default=0 plymouth.ignore-serial-consoles; do
        case " ${cur_line} " in
          *" ${opt} "*) ;;
          *) cur_line="${cur_line} ${opt}" ;;
        esac
      done
      printf '%s\n' "${cur_line}" > "${CMDLINE_FILE}.new"
      sync
      mv -f "${CMDLINE_FILE}.new" "${CMDLINE_FILE}"
      sync
    fi

    if command -v ffmpeg >/dev/null 2>&1 && python3 -c "import PIL" 2>/dev/null && [[ -f "${TOOLS_DIR}/gen-startup-movie.py" ]]; then
      MOVIES_DIR="${STEAM_HOME}/.local/share/Steam/config/uioverrides/movies"
      mkdir -p "${MOVIES_DIR}"
      python3 "${TOOLS_DIR}/gen-startup-movie.py" "${MOVIES_DIR}/deck_startup.webm"
      ln -sf deck_startup.webm "${MOVIES_DIR}/steam_os_startup.webm"
      chown -R "${STEAM_USER}:${STEAM_USER}" "${STEAM_HOME}/.local/share/Steam/config/uioverrides"
    fi

    systemctl daemon-reload
    if systemctl is-enabled ps5-kexec-load.service >/dev/null 2>&1 || systemctl is-enabled ps5-kexec-load.timer >/dev/null 2>&1; then
      systemctl restart ps5-kexec-load.service || true
    fi
    pm_ok "Boot splash & Steam startup animation configured."
  fi
fi

pm_ok "Gaming stack module complete."
