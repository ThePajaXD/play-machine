#!/usr/bin/env python3
"""Render a 5.5s 1080p60 Play Machine boot animation (deck_startup.webm) for Steam Gaming Mode (MIT)."""

import math
import os
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1920, 1080
FPS = 60
DURATION = 5.5
FRAMES = int(FPS * DURATION)
BG = (11, 14, 20)
FG = (242, 245, 250)


def ease_out_cubic(t):
    t = max(0.0, min(1.0, t))
    return 1.0 - (1.0 - t) ** 3


def ease_in_out_cubic(t):
    t = max(0.0, min(1.0, t))
    return 4 * t * t * t if t < 0.5 else 1 - ((-2 * t + 2) ** 3) / 2


def render_logo(size=320):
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


def make_glow():
    g = Image.new("RGBA", (700, 700), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    d.ellipse([150, 150, 550, 550], fill=(70, 130, 230, 55))
    return g.filter(ImageFilter.GaussianBlur(95))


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
        raise SystemExit("Usage: gen-startup-movie.py <output.webm>")
    out_path = sys.argv[1]
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)

    logo_base = render_logo(320)
    glow_base = make_glow()
    font = load_font(30)
    wordmark = "P L A Y   M A C H I N E"

    wm_layer = Image.new("RGBA", (800, 80), (0, 0, 0, 0))
    wd = ImageDraw.Draw(wm_layer)
    bbox = wd.textbbox((0, 0), wordmark, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    wd.text(((800 - tw) // 2, (80 - th) // 2), wordmark, font=font, fill=(215, 224, 238, 255))

    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
        "-f", "lavfi", "-t", str(DURATION), "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
        "-c:v", "libvpx-vp9", "-pix_fmt", "yuv420p", "-b:v", "0", "-crf", "24",
        "-deadline", "good", "-cpu-used", "4", "-row-mt", "1", "-threads", "8",
        "-c:a", "libopus", "-b:a", "64k", "-shortest",
        out_path,
    ]
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)

    bar_w, bar_h = 340, 6
    bar_x = (W - bar_w) // 2
    bar_y = 708

    for i in range(FRAMES):
        t = i / FPS
        fade_out = 1.0 - ease_in_out_cubic((t - 4.75) / 0.75) if t > 4.75 else 1.0
        in_p = ease_out_cubic(t / 0.50)
        logo_alpha = in_p * fade_out
        scale = 0.90 + 0.10 * in_p
        wm_alpha = ease_out_cubic((t - 0.25) / 0.50) * fade_out
        bar_alpha = ease_out_cubic((t - 0.35) / 0.35) * fade_out
        fill_p = ease_in_out_cubic((t - 0.40) / 4.25)

        frame = Image.new("RGBA", (W, H), BG + (255,))
        if logo_alpha > 0.01:
            g_a = logo_alpha * (0.75 + 0.25 * math.sin(t * 2.2))
            glow = glow_base.copy()
            _, _, _, a = glow.split()
            glow.putalpha(a.point(lambda px: int(px * g_a)))
            frame.alpha_composite(glow, ((W - 700) // 2, 430 - 350))

            lw = max(1, int(round(320 * scale)))
            logo = logo_base.resize((lw, lw), Image.Resampling.BILINEAR)
            if logo_alpha < 0.999:
                _, _, _, la = logo.split()
                logo.putalpha(la.point(lambda px: int(px * logo_alpha)))
            frame.alpha_composite(logo, ((W - lw) // 2, 430 - lw // 2))

        if wm_alpha > 0.01:
            wm = wm_layer.copy()
            _, _, _, wa = wm.split()
            wm.putalpha(wa.point(lambda px: int(px * wm_alpha)))
            frame.alpha_composite(wm, ((W - 800) // 2, 608))

        if bar_alpha > 0.01:
            ov = Image.new("RGBA", (bar_w + 8, bar_h + 8), (0, 0, 0, 0))
            od = ImageDraw.Draw(ov)
            od.rounded_rectangle(
                [4, 4, 4 + bar_w, 4 + bar_h],
                radius=bar_h // 2,
                fill=(32, 40, 56, int(255 * bar_alpha)),
            )
            fw = int(round(bar_w * fill_p))
            if fw >= bar_h:
                od.rounded_rectangle(
                    [4, 4, 4 + fw, 4 + bar_h],
                    radius=bar_h // 2,
                    fill=(242, 245, 250, int(255 * bar_alpha)),
                )
            frame.alpha_composite(ov, (bar_x - 4, bar_y - 4))

        proc.stdin.write(frame.convert("RGB").tobytes())

    proc.stdin.close()
    rc = proc.wait()
    if rc != 0:
        raise SystemExit(f"ffmpeg failed with exit code {rc}")
    print(f"OK: {out_path} ({os.path.getsize(out_path)} bytes)")


if __name__ == "__main__":
    main()
