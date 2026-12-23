#!/usr/bin/env python3
"""Play Machine — Aesthetic Y2JB (PPSA01650) Theme & Rename Tool (MIT)

Author: @ThePajaXD
Verified on real PS5 FW 13.60 hardware:
  - Safely backs up, applies, or restores the clean minimalist Play Machine
    icon + 4K splash screens on /user/appmeta/PPSA01650/ over FTP.
  - Optional --rename-db safely updates visible display name in app.db &
    appinfo.db (leaving param.json / Sony asa.sign / CONTENT_ID untouched),
    bumps ?ts= icon cache-busters, and validates PRAGMA integrity_check.
"""

from __future__ import annotations

import argparse
import ftplib
import json
import re
import shutil
import sqlite3
import struct
import tempfile
import time
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT_DIR = Path(__file__).resolve().parent.parent
ICON_SRC = ROOT_DIR / "assets" / "icon.png"
DEFAULT_BACKUP = Path.home() / "ai-ops" / "mac" / "backups" / "PPSA01650-appmeta"
DEFAULT_DB_BACKUP = Path.home() / "ai-ops" / "mac" / "backups" / "PPSA01650-dbs"
REMOTE_META = "/user/appmeta/PPSA01650"
REMOTE_MMS = "/system_data/priv/mms"
TARGET_TITLE_ID = "PPSA01650"
TARGET_CONCEPT_ID = "cid:scp:000000000003228d"

DDSD_CAPS = 0x1
DDSD_HEIGHT = 0x2
DDSD_WIDTH = 0x4
DDSD_PITCH = 0x8
DDSD_PIXELFORMAT = 0x1000
DDPF_FOURCC = 0x4
DDSCAPS_TEXTURE = 0x1000
DXGI_FORMAT_R8G8B8A8_UNORM = 28
D3D10_RESOURCE_DIMENSION_TEXTURE2D = 3


def encode_dds_dx10_rgba(im: Image.Image) -> bytes:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    header = struct.pack(
        "<4s7I44s2I4s5I5I",
        b"DDS ",
        124,
        DDSD_CAPS | DDSD_HEIGHT | DDSD_WIDTH | DDSD_PITCH | DDSD_PIXELFORMAT,
        h, w, w * 4, 0, 1,
        b"\x00" * 44,
        32, DDPF_FOURCC, b"DX10",
        0, 0, 0, 0, 0,
        DDSCAPS_TEXTURE, 0, 0, 0, 0,
    )
    dx10 = struct.pack("<5I", DXGI_FORMAT_R8G8B8A8_UNORM, D3D10_RESOURCE_DIMENSION_TEXTURE2D, 0, 1, 0)
    return header + dx10 + rgba.tobytes()


def render_theme(out_dir: Path, subtle: bool = True) -> dict[str, Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    src = Image.open(ICON_SRC).convert("L")
    mask = src.point(lambda p: 255 - p)

    bg = (10, 13, 18, 255)      # deep matte charcoal
    fg = (240, 243, 248, 255)   # soft off-white

    def paste_glyph(canvas: Image.Image, size: int, cx: int, cy: int) -> None:
        m = mask.resize((size, size), Image.Resampling.LANCZOS)
        g = Image.new("RGBA", (size, size), fg)
        canvas.paste(g, (cx - size // 2, cy - size // 2), m)

    # Icon 512x512 PNG + 256x256 DX10 DDS (262,292 bytes exact)
    icon512 = Image.new("RGBA", (512, 512), bg)
    paste_glyph(icon512, 340, 256, 256)
    p_icon_png = out_dir / "icon0.png"
    icon512.convert("RGB").save(p_icon_png, optimize=True)

    icon256 = icon512.resize((256, 256), Image.Resampling.LANCZOS)
    p_icon_dds = out_dir / "icon0.dds"
    p_icon_dds.write_bytes(encode_dds_dx10_rgba(icon256))

    # Splash 3840x2160 PNG (4K) + 1920x1080 DX10 DDS (8,294,548 bytes exact)
    splash_4k = Image.new("RGBA", (3840, 2160), bg)
    draw = ImageDraw.Draw(splash_4k)
    for y in range(2160):
        t = y / 2159.0
        r = int(17 + (8 - 17) * t)
        g = int(21 + (10 - 21) * t)
        b = int(29 + (15 - 29) * t)
        draw.line([(0, y), (3840, y)], fill=(r, g, b, 255))

    paste_glyph(splash_4k, 640, 1920, 970 if not subtle else 1040)
    if not subtle:
        try:
            f_title = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 120)
        except Exception:
            f_title = ImageFont.load_default()
        title = "Play Machine"
        tb = draw.textbbox((0, 0), title, font=f_title)
        draw.text((1920 - (tb[2] - tb[0]) // 2, 1360), title, fill=fg, font=f_title)

    p_pic_png = out_dir / "pic0.png"
    splash_4k.convert("RGB").save(p_pic_png, optimize=True)
    splash = splash_4k.resize((1920, 1080), Image.Resampling.LANCZOS)
    dds_bytes = encode_dds_dx10_rgba(splash)
    files = {
        "icon0.png": p_icon_png,
        "icon0.dds": p_icon_dds,
        "pic0.png": p_pic_png,
    }
    for name in ("pic0.dds", "pic1.dds", "pic2.dds"):
        p = out_dir / name
        p.write_bytes(dds_bytes)
        files[name] = p

    print(f"[ok] Rendered theme assets in {out_dir} (icon0.dds={p_icon_dds.stat().st_size} B, pic0.dds={len(dds_bytes)} B)")
    return files


def ftp_backup_dir(ftp: ftplib.FTP, remote_dir: str, backup_dir: Path, only: tuple[str, ...] | None = None) -> None:
    backup_dir.mkdir(parents=True, exist_ok=True)
    names = []
    if only is not None:
        names = list(only)
    else:
        ftp.retrlines(f"LIST {remote_dir}", lambda l: names.append(l.split()[-1]))
    for name in names:
        if name in (".", ".."):
            continue
        dst = backup_dir / name
        with dst.open("wb") as fh:
            ftp.retrbinary(f"RETR {remote_dir}/{name}", fh.write, blocksize=65536)
        print(f"[backup] {remote_dir}/{name} -> {dst} ({dst.stat().st_size} B)")


def _bump_ts(val: object, new_ts: str) -> object:
    if isinstance(val, str) and f"/user/appmeta/{TARGET_TITLE_ID}/" in val:
        return re.sub(r"\?ts=\d+", f"?ts={new_ts}", val)
    return val


def patch_dbs(backup_dir: Path, out_dir: Path, old_title: str, new_title: str) -> tuple[Path, Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    new_ts = str(int(time.time()))

    # 1. appinfo.db
    p_ai = out_dir / "appinfo.db"
    shutil.copy2(backup_dir / "appinfo.db", p_ai)
    con = sqlite3.connect(p_ai)
    c1 = con.execute(
        "UPDATE tbl_appinfo SET val=? WHERE titleId=? AND key IN ('TITLE','TITLE_01') AND val=?",
        (new_title, TARGET_TITLE_ID, old_title),
    ).rowcount
    c2 = con.execute(
        "UPDATE tbl_conceptinfo SET val=? WHERE local_concept_id=? AND key IN ('concept_name','concept_name_01') AND val=?",
        (new_title, TARGET_CONCEPT_ID, old_title),
    ).rowcount
    con.commit()
    chk = con.execute("PRAGMA integrity_check").fetchone()[0]
    con.close()
    if chk != "ok":
        raise RuntimeError(f"appinfo.db integrity check failed: {chk}")
    print(f"[ok] appinfo.db patched: tbl_appinfo={c1}, tbl_conceptinfo={c2}, integrity={chk}")

    # 2. app.db
    p_app = out_dir / "app.db"
    shutil.copy2(backup_dir / "app.db", p_app)
    con = sqlite3.connect(p_app)
    tables = [r[0] for r in con.execute("SELECT name FROM sqlite_master WHERE type='table'")]
    rows_updated = 0

    for t in tables:
        if t.startswith("tbl_iconinfo_"):
            rows_updated += con.execute(
                f"UPDATE '{t}' SET titleName=? WHERE titleId=? AND titleName=?",
                (new_title, TARGET_TITLE_ID, old_title),
            ).rowcount
        elif t.startswith("tbl_concepticoninfo_"):
            for cid, i0, p0 in list(con.execute(
                f"SELECT localConceptId, icon0Info, pic0Info FROM '{t}' WHERE primaryTitleId=?",
                (TARGET_TITLE_ID,),
            )):
                rows_updated += con.execute(
                    f"UPDATE '{t}' SET conceptName=?, primaryTitleName=?, icon0Info=?, pic0Info=? WHERE localConceptId=?",
                    (new_title, new_title, _bump_ts(i0, new_ts), _bump_ts(p0, new_ts), cid),
                ).rowcount

    for tid, i0, p0, jstr in list(con.execute(
        "SELECT titleId, icon0Info, pic0Info, AppInfoJson FROM tbl_contentinfo WHERE titleId=?",
        (TARGET_TITLE_ID,),
    )):
        new_json = jstr
        if jstr:
            obj = json.loads(jstr)
            for k in ("TITLE", "TITLE_01"):
                if obj.get(k) == old_title:
                    obj[k] = new_title
            new_json = json.dumps(obj, separators=(",", ":"), ensure_ascii=False)
        rows_updated += con.execute(
            "UPDATE tbl_contentinfo SET titleName=?, icon0Info=?, pic0Info=?, AppInfoJson=? WHERE titleId=?",
            (new_title, _bump_ts(i0, new_ts), _bump_ts(p0, new_ts), new_json, tid),
        ).rowcount

    for cid, i0, p0, jstr in list(con.execute(
        "SELECT localConceptId, icon0Info, pic0Info, ConceptInfoJson FROM tbl_conceptmetadata WHERE localConceptId=?",
        (TARGET_CONCEPT_ID,),
    )):
        new_json = jstr
        if jstr:
            obj = json.loads(jstr)
            for item in obj.get("field_list", []):
                if item.get("key") in ("concept_name", "concept_name_01") and item.get("data") == old_title:
                    item["data"] = new_title
            new_json = json.dumps(obj, separators=(",", ":"), ensure_ascii=False)
        rows_updated += con.execute(
            "UPDATE tbl_conceptmetadata SET conceptName=?, icon0Info=?, pic0Info=?, ConceptInfoJson=? WHERE localConceptId=?",
            (new_title, _bump_ts(i0, new_ts), _bump_ts(p0, new_ts), new_json, cid),
        ).rowcount

    con.commit()
    chk2 = con.execute("PRAGMA integrity_check").fetchone()[0]
    con.close()
    if chk2 != "ok":
        raise RuntimeError(f"app.db integrity check failed: {chk2}")
    print(f"[ok] app.db patched: rows={rows_updated}, ts={new_ts}, integrity={chk2}")
    return p_app, p_ai


def main() -> None:
    ap = argparse.ArgumentParser(description="Play Machine Y2JB (PPSA01650) aesthetic theme & rename tool")
    ap.add_argument("action", choices=("render", "backup", "apply", "restore", "rename-db", "restore-db"))
    ap.add_argument("--host", default="192.168.1.100")
    ap.add_argument("--port", type=int, default=2121)
    ap.add_argument("--out", type=Path, default=ROOT_DIR / "dist" / "theme-y2jb")
    ap.add_argument("--backup-dir", type=Path, default=DEFAULT_BACKUP)
    ap.add_argument("--db-backup-dir", type=Path, default=DEFAULT_DB_BACKUP)
    ap.add_argument("--old-title", default="YouTube")
    ap.add_argument("--title", default="Play Machine", help="Display title used by rename-db")
    ap.add_argument("--with-text", action="store_true", help="Show 'Play Machine' wordmark under icon on splash")
    args = ap.parse_args()

    if args.action == "render":
        render_theme(args.out, subtle=not args.with_text)
        return

    with ftplib.FTP() as ftp:
        ftp.connect(args.host, args.port, timeout=15)
        ftp.login()

        if args.action == "backup":
            ftp_backup_dir(ftp, REMOTE_META, args.backup_dir)
            return

        if args.action == "restore":
            if not args.backup_dir.is_dir():
                raise SystemExit(f"[err] Backup dir not found: {args.backup_dir}")
            for f in sorted(args.backup_dir.iterdir()):
                if f.is_file():
                    with f.open("rb") as fh:
                        ftp.storbinary(f"STOR {REMOTE_META}/{f.name}", fh, blocksize=65536)
                    print(f"[restore] {f.name} ({f.stat().st_size} B)")
            print("[ok] Original PPSA01650 appmeta restored.")
            return

        if args.action == "restore-db":
            for db in ("app.db", "appinfo.db"):
                src = args.db_backup_dir / db
                if not src.is_file():
                    raise SystemExit(f"[err] DB backup not found: {src}")
                with src.open("rb") as fh:
                    ftp.storbinary(f"STOR {REMOTE_MMS}/{db}", fh, blocksize=65536)
                print(f"[restore-db] {db} ({src.stat().st_size} B)")
            print("[ok] Original app.db & appinfo.db restored. Reboot PS5.")
            return

        if args.action == "rename-db":
            if not (args.db_backup_dir / "app.db").exists() or not (args.db_backup_dir / "appinfo.db").exists():
                ftp_backup_dir(ftp, REMOTE_MMS, args.db_backup_dir, only=("app.db", "appinfo.db"))
            with tempfile.TemporaryDirectory() as td:
                p_app, p_ai = patch_dbs(args.db_backup_dir, Path(td), args.old_title, args.title)
                for path in (p_app, p_ai):
                    with path.open("rb") as fh:
                        ftp.storbinary(f"STOR {REMOTE_MMS}/{path.name}", fh, blocksize=65536)
                    print(f"[ftp] Uploaded {REMOTE_MMS}/{path.name} ({path.stat().st_size} B)")
            print(f"[ok] Renamed '{args.old_title}' -> '{args.title}' (param.json untouched). Reboot PS5.")
            return

        # apply: ALWAYS back up first if backup doesn't exist yet (never overwrites param.json)
        if not (args.backup_dir / "param.json").exists():
            print("[info] Creating safety backup before applying theme...")
            ftp_backup_dir(ftp, REMOTE_META, args.backup_dir)

        files = render_theme(args.out, subtle=not args.with_text)
        for name, path in files.items():
            with path.open("rb") as fh:
                ftp.storbinary(f"STOR {REMOTE_META}/{name}", fh, blocksize=65536)
            print(f"[apply] {REMOTE_META}/{name} ({path.stat().st_size} B)")

        print("[ok] Play Machine Y2JB theme applied (param.json kept untouched). Run 'rename-db' to change visible title, then reboot PS5.")


if __name__ == "__main__":
    main()
