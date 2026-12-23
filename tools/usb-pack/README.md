# `tools/usb-pack/` — Community All-in-One USB Staging

Stages a clean folder you can copy onto an external USB/SSD drive without accidentally committing multi-GB disk images or touching raw block devices.

```bash
# Dry-run preview
./tools/usb-pack/pack-usb.sh --dry-run

# Stage repo only
./tools/usb-pack/pack-usb.sh

# Stage repo + base Linux image + SHA256SUMS
./tools/usb-pack/pack-usb.sh --image /path/to/play-machine-base.img.zst
```
