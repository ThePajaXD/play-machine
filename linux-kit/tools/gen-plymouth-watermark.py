#!/usr/bin/env python3
"""Render Play Machine watermark.png (520x340) for the Plymouth two-step theme (MIT)."""

import os
import sys
from PIL import Image, ImageDraw, ImageFont

BG = (11, 14, 20)
FG = (242, 245, 250)
WM_COLOR = (215, 224, 238, 255)


def render_logo(size=250):
    """Supersampled Play Machine glyph matching assets/icon-dark.svg."""
    s_raw = size * 2
    im = Image.new("RGBA", (s_raw, s_raw), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def sc(v):
        return round(v * s_raw / 1200)

    d.rounded_rectangle([sc(244), sc(206), sc(244 + 712), sc(206 + 488)], radius=sc(94), fill=FG + (255,))
    d.rounded_rectangle([sc(244), sc(750), sc(244 + 712), sc(750 + 244)], radius=sc(75), fill=FG + (255,))
    d.rounded_rectangle([sc(356), sc(844), sc(356 + 338), sc(844 + 56)], radius=sc(28), fill=BG + (255,))
    d.ellipse([sc(806 - 37.5), sc(871 - 37.5), sc(806 + 37.5), sc(871 + 37.5)], fill=BG + (255,))
    return im.resize((size, size), Image.Resampling.LANCZOS)


def load_font(px):
    for cand in (
        "/usr/share/fonts/Adwaita/AdwaitaSans-Regular.ttf",
        "/usr/share/fonts/TTF/DejaVuSans.ttf",
        "/usr/share/fonts/noto/NotoSans-Regular.ttf",
        "/usr/share/fonts/gnu-free/FreeSans.ttf",
    ):
        if os.path.isfile(cand):
            try:
                return ImageFont.truetype(cand, px)
            except Exception:
                pass
    return ImageFont.load_default()


def main():
    if len(sys.argv) < 2:
        raise SystemExit("Usage: gen-plymouth-watermark.py <output.png>")
    out_path = sys.argv[1]
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)

    w, h = 520, 340
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    logo = render_logo(250)
    canvas.alpha_composite(logo, ((w - logo.width) // 2, 10))

    font = load_font(28)
    wordmark = "P L A Y   M A C H I N E"
    draw = ImageDraw.Draw(canvas)
    bbox = draw.textbbox((0, 0), wordmark, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    draw.text(((w - tw) // 2, 286 - th // 2), wordmark, font=font, fill=WM_COLOR)

    canvas.save(out_path, "PNG", optimize=True)
    print(f"OK: {out_path} ({os.path.getsize(out_path)} bytes, {w}x{h})")


if __name__ == "__main__":
    main()
