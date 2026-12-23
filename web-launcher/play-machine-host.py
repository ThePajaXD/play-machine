#!/usr/bin/env python3
"""Play Machine — Offline Local/LAN Host (MIT)

Author: @ThePajaXD
Zero-dependency HTTP server mirroring play-machine.elf (port 18282) so you can
preview or host the Play Machine web launcher from a PC, Mac, or PS5 browser.
"""

from __future__ import annotations

import argparse
import json
import mimetypes
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

VERSION = "0.2.0"
TITLE_ID = "PPSA99100"
ROOT_DIR = Path(__file__).resolve().parent.parent


class PlayMachineHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args) -> None:
        print(f"[play-machine] {self.address_string()} - {format % args}")

    def _send_bytes(self, status: int, ctype: str, data: bytes) -> None:
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def _send_file(self, path: Path) -> None:
        if not path.is_file():
            self._send_bytes(404, "text/plain; charset=utf-8", b"Not Found\n")
            return
        ctype, _ = mimetypes.guess_type(path.name)
        if path.suffix == ".svg":
            ctype = "image/svg+xml"
        elif path.suffix == ".js":
            ctype = "application/javascript; charset=utf-8"
        self._send_bytes(200, ctype or "application/octet-stream", path.read_bytes())

    def do_GET(self) -> None:
        route = urlparse(self.path).path
        port = self.server.server_port

        if route == "/api/status":
            payload = {
                "project": "Play Machine",
                "version": VERSION,
                "titleId": TITLE_ID,
                "port": port,
                "author": "@ThePajaXD",
                "status": "ok",
            }
            self._send_bytes(200, "application/json; charset=utf-8", (json.dumps(payload) + "\n").encode("utf-8"))
            return

        routes = {
            "/": ROOT_DIR / "web-launcher" / "index.html",
            "/index.html": ROOT_DIR / "web-launcher" / "index.html",
            "/style.css": ROOT_DIR / "web-launcher" / "style.css",
            "/app.js": ROOT_DIR / "web-launcher" / "app.js",
            "/upstream/manifest.json": ROOT_DIR / "web-launcher" / "upstream" / "manifest.json",
            "/assets/icon.svg": ROOT_DIR / "assets" / "icon.svg",
            "/assets/icon-dark.svg": ROOT_DIR / "assets" / "icon-dark.svg",
            "/assets/icon.png": ROOT_DIR / "assets" / "icon.png",
        }
        target = routes.get(route)
        if target is not None:
            self._send_file(target)
        else:
            self._send_bytes(404, "text/plain; charset=utf-8", b"Not Found\n")


def main() -> None:
    parser = argparse.ArgumentParser(description="Play Machine local/LAN HTTP launcher host")
    parser.add_argument("--host", default="127.0.0.1", help="Bind address (use 0.0.0.0 for LAN/PS5)")
    parser.add_argument("--port", type=int, default=18282, help="TCP port (default: 18282)")
    args = parser.parse_args()

    srv = ThreadingHTTPServer((args.host, args.port), PlayMachineHandler)
    print(f"[play-machine] v{VERSION} serving http://{args.host}:{args.port} (Ctrl+C to stop)")
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        print("\n[play-machine] Stopped.")
    finally:
        srv.server_close()


if __name__ == "__main__":
    main()
