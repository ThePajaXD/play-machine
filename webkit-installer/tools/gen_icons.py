#!/usr/bin/env python3
"""Generate assets/icon.ico from assets/icon0.png using Pillow."""

import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PNG_PATH = os.path.join(ROOT, "assets", "icon0.png")
ICO_PATH = os.path.join(ROOT, "assets", "icon.ico")


def main():
    if not os.path.isfile(PNG_PATH):
        print(f"Error: missing {PNG_PATH}", file=sys.stderr)
        return 1
    try:
        from PIL import Image
    except ImportError:
        print("Error: Pillow (PIL) is required to build icon.ico", file=sys.stderr)
        return 1

    img = Image.open(PNG_PATH).convert("RGBA")
    img.save(ICO_PATH, format="ICO", sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (16, 16)])
    print(f"Generated {ICO_PATH} from {PNG_PATH}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
