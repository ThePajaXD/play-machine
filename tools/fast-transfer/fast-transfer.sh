#!/usr/bin/env bash
# Play Machine — Wrapper for fast-transfer.py (MIT)
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
exec python3 "${SCRIPT_DIR}/fast-transfer.py" "$@"
