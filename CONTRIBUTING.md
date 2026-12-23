# Contributing to Play Machine

Thank you for helping make **Play Machine** simpler, cleaner, and more stable for everyone!

**Play Machine** (Beta) is an open, community-driven kit by **`@ThePajaXD`** licensed under **MIT**.

## What We Accept

- Stability fixes tested on real PS5 hardware (include FW version + kernel version in your PR).
- Improvements to `linux-kit/` modules (must keep `--dry-run`, idempotency, backup, and rollback!).
- Aesthetic improvements to `web-launcher/` and `ps5-app/` (original artwork only — no Sony/Valve logos).
- Reproducible USB/SSD installer scripts (`tools/usb-pack/`), docs (EN/ES), and translations.

## What We Do NOT Commit

- Raw OS/disk images (`*.img`, `*.iso`, `*.zst` multi-GB dumps) — share those via external release links with `SHA256SUMS`.
- Proprietary firmware, Sony SDK files, `app.pkg` dumps, or bundled exploits.
- Unverified "magic tweaks" that break stability or lack rollback.

## Testing Before Opening a PR

```bash
bash -n linux-kit/install.sh linux-kit/lib/common.sh linux-kit/modules/*.sh
python3 -m py_compile tools/fast-transfer/fast-transfer.py web-launcher/play-machine-host.py ps5-app/theme-y2jb.py
./linux-kit/install.sh --dry-run --all
```
