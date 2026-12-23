#!/usr/bin/env python3
"""Play Machine — Generate PS5 sce_sys DDS splash assets (MIT)

Converts pic0.png / pic1.png (1920x1080) into uncompressed DX10
R8G8B8A8_UNORM DDS files (exact size: 8,294,548 bytes) matching the
format accepted by PS5 FW 13.60 folder/shadowmount apps.
"""

from __future__ import annotations

import struct
import sys
from pathlib import Path
from PIL import Image

DDSD_CAPS = 0x1
DDSD_HEIGHT = 0x2
DDSD_WIDTH = 0x4
DDSD_PITCH = 0x8
DDSD_PIXELFORMAT = 0x1000
DDPF_FOURCC = 0x4
DDSCAPS_TEXTURE = 0x1000
DXGI_FORMAT_R8G8B8A8_UNORM = 28
D3D10_RESOURCE_DIMENSION_TEXTURE2D = 3


def write_dds_dx10_rgba(png_path: Path, dds_path: Path) -> None:
    im = Image.open(png_path).convert("RGBA")
    w, h = im.size
    pitch = w * 4
    header = struct.pack(
        "<4s7I44s2I4s5I5I",
        b"DDS ",
        124,
        DDSD_CAPS | DDSD_HEIGHT | DDSD_WIDTH | DDSD_PITCH | DDSD_PIXELFORMAT,
        h,
        w,
        pitch,
        0,
        1,
        b"\x00" * 44,
        32,
        DDPF_FOURCC,
        b"DX10",
        0, 0, 0, 0, 0,
        DDSCAPS_TEXTURE,
        0, 0, 0, 0,
    )
    dx10 = struct.pack(
        "<5I",
        DXGI_FORMAT_R8G8B8A8_UNORM,
        D3D10_RESOURCE_DIMENSION_TEXTURE2D,
        0,
        1,
        0,
    )
    raw = im.tobytes()
    dds_path.write_bytes(header + dx10 + raw)
    print(f"[ok] Wrote {dds_path} ({dds_path.stat().st_size} bytes, {w}x{h} DX10 RGBA)")


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit("Usage: generate-assets.py <sce_sys_in_dir> <sce_sys_out_dir>")
    in_dir = Path(sys.argv[1])
    out_dir = Path(sys.argv[2])
    out_dir.mkdir(parents=True, exist_ok=True)
    for name in ("pic0", "pic1"):
        write_dds_dx10_rgba(in_dir / f"{name}.png", out_dir / f"{name}.dds")


if __name__ == "__main__":
    main()
