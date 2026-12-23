#!/usr/bin/env bash
# Play Machine — Upstream Loader Setup (MIT)
# Fetches third-party upstream repositories locally into web-launcher/upstream/
# without bundling any external binaries or exploits in this repository.
#
# Credits:
#   - Edigax/PS5-LiteJB
#   - ps5-linux-loader (upstream PS5 Linux loader community)

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
UPSTREAM_DIR="${SCRIPT_DIR}/upstream"
MANIFEST="${UPSTREAM_DIR}/manifest.json"
DRY_RUN=0

LITEJB_REPO="${LITEJB_REPO:-https://github.com/Edigax/PS5-LiteJB.git}"
LOADER_REPO="${LOADER_REPO:-https://github.com/ps5-linux/ps5-linux-loader.git}"

usage() {
  cat <<'EOF'
Usage: setup-upstream.sh [--dry-run] [--clean]

Options:
  --dry-run   Show actions without cloning or modifying files.
  --clean     Remove local web-launcher/upstream/ directory.
  -h, --help  Show this help message.

Environment overrides:
  LITEJB_REPO  Git URL for PS5-LiteJB
  LOADER_REPO  Git URL for ps5-linux-loader
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --clean)
      if [[ "$DRY_RUN" -eq 1 ]]; then
        echo "[dry-run] rm -rf ${UPSTREAM_DIR}"
      else
        rm -rf "${UPSTREAM_DIR}"
        echo "[ok] Removed ${UPSTREAM_DIR}"
      fi
      exit 0
      ;;
    -h|--help) usage; exit 0 ;;
    *) echo "[err] Unknown option: $1" >&2; usage; exit 1 ;;
  esac
  shift
done

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

command -v git >/dev/null 2>&1 || { echo "[err] git is required" >&2; exit 1; }

run mkdir -p "${UPSTREAM_DIR}"

clone_or_update() {
  local name="$1"
  local url="$2"
  local dest="${UPSTREAM_DIR}/${name}"
  if [[ -d "${dest}/.git" ]]; then
    echo "[info] Updating ${name}..."
    run git -C "${dest}" pull --ff-only
  else
    echo "[info] Cloning ${name} from ${url}..."
    run git clone --depth 1 "${url}" "${dest}"
  fi
}

clone_or_update "PS5-LiteJB" "${LITEJB_REPO}"
clone_or_update "ps5-linux-loader" "${LOADER_REPO}"

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[dry-run] write ${MANIFEST}"
else
  cat > "${MANIFEST}" <<EOF
{
  "project": "Play Machine",
  "updated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "sources": {
    "PS5-LiteJB": "${LITEJB_REPO}",
    "ps5-linux-loader": "${LOADER_REPO}"
  },
  "note": "Review upstream licenses and attach your local adapter as upstream/adapter.js exposing window.PlayMachineAdapter.boot()."
}
EOF
  echo "[ok] Upstream setup complete. Manifest written to ${MANIFEST}"
fi
