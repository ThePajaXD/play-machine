#!/usr/bin/env bash
# Play Machine — Shared helpers for linux-kit modules (MIT)

set -euo pipefail

PM_DRY_RUN="${PM_DRY_RUN:-0}"
PM_BACKUP_ROOT="${PM_BACKUP_ROOT:-/var/lib/play-machine/backups}"
PM_RUN_ID="${PM_RUN_ID:-$(date -u +%Y%m%d-%H%M%S)}"
PM_BACKUP_DIR="${PM_BACKUP_ROOT}/${PM_RUN_ID}"

pm_log()  { printf '[play-machine] %s\n' "$*"; }
pm_ok()   { printf '[ok] %s\n' "$*"; }
pm_warn() { printf '[warn] %s\n' "$*" >&2; }
pm_err()  { printf '[err] %s\n' "$*" >&2; }

pm_run() {
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    printf '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

pm_require_root() {
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    return 0
  fi
  if [[ "${EUID}" -ne 0 ]]; then
    pm_err "This action requires root privileges. Re-run with sudo."
    exit 1
  fi
}

pm_require_cmd() {
  local cmd="$1"
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
      pm_warn "Command '${cmd}' not present locally (allowed in --dry-run)."
      return 0
    fi
    pm_err "Required command not found: ${cmd}"
    exit 1
  fi
}

pm_backup_file() {
  local target="$1"
  if [[ ! -e "${target}" ]]; then
    return 0
  fi
  local dest="${PM_BACKUP_DIR}${target}"
  pm_run mkdir -p "$(dirname -- "${dest}")"
  pm_run cp -a "${target}" "${dest}"
  pm_log "Backed up ${target} -> ${dest}"
}

pm_write_file() {
  local target="$1"
  local content="$2"
  local mode="${3:-0644}"

  if [[ -f "${target}" ]] && diff -q "${target}" <(printf '%s' "${content}") >/dev/null 2>&1; then
    pm_ok "Unchanged (idempotent): ${target}"
    return 0
  fi

  pm_backup_file "${target}"
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    printf '[dry-run] write %s (mode %s)\n' "${target}" "${mode}"
  else
    mkdir -p "$(dirname -- "${target}")"
    printf '%s' "${content}" > "${target}"
    chmod "${mode}" "${target}"
    pm_ok "Updated ${target}"
  fi
}

pm_ensure_line() {
  local target="$1"
  local line="$2"
  if [[ -f "${target}" ]] && grep -Fqx -- "${line}" "${target}"; then
    pm_ok "Line already present in ${target}: ${line}"
    return 0
  fi
  pm_backup_file "${target}"
  if [[ "${PM_DRY_RUN}" -eq 1 ]]; then
    printf '[dry-run] append to %s: %s\n' "${target}" "${line}"
  else
    mkdir -p "$(dirname -- "${target}")"
    touch "${target}"
    printf '%s\n' "${line}" >> "${target}"
    pm_ok "Appended line to ${target}"
  fi
}

pm_rollback_backup() {
  local run_id="${1:-}"
  if [[ -z "${run_id}" ]]; then
    pm_err "Missing backup ID. Available backups in ${PM_BACKUP_ROOT}:"
    ls -1 "${PM_BACKUP_ROOT}" 2>/dev/null || echo "  (none)"
    exit 1
  fi
  local src="${PM_BACKUP_ROOT}/${run_id}"
  if [[ ! -d "${src}" ]]; then
    pm_err "Backup directory not found: ${src}"
    exit 1
  fi
  pm_require_root
  pm_log "Restoring files from ${src}..."
  while IFS= read -r -d '' file; do
    local rel="${file#"${src}"}"
    pm_run mkdir -p "$(dirname -- "${rel}")"
    pm_run cp -a "${file}" "${rel}"
    pm_ok "Restored ${rel}"
  done < <(find "${src}" -type f -print0)
}
