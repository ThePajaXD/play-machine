#!/usr/bin/env python3
"""Play Machine — fast-transfer (MIT)

Direct Gigabit TCP file transfer (PC -> PS5) with exact byte-offset auto-resume.
Designed to survive brief Ethernet link down/up flaps on the PS5 `mts` driver.

Protocol (binary header over TCP, line-delimited JSON handshake):
  Client -> Server: {"name": "<basename>", "size": <int>, "sha256": "<hex>"}\n
  Server -> Client: {"offset": <int>, "status": "ok"}\n
  Client -> Server: <raw bytes from offset to size>
  Server -> Client: {"status": "done", "bytes": <int>, "sha256_match": <bool>}\n
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import socket
import sys
import time
from pathlib import Path

CHUNK_SIZE = 1024 * 1024  # 1 MiB
SOCKET_TIMEOUT = 15.0


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(CHUNK_SIZE), b""):
            h.update(chunk)
    return h.hexdigest()


def recv_json_line(conn: socket.socket) -> dict:
    buf = bytearray()
    while True:
        ch = conn.recv(1)
        if not ch:
            raise ConnectionError("Connection closed during handshake")
        if ch == b"\n":
            break
        buf.extend(ch)
        if len(buf) > 16384:
            raise ValueError("Handshake header too large")
    return json.loads(buf.decode("utf-8"))


def send_json_line(conn: socket.socket, payload: dict) -> None:
    conn.sendall((json.dumps(payload) + "\n").encode("utf-8"))


def fmt_bytes(n: float) -> str:
    for unit in ("B", "KiB", "MiB", "GiB"):
        if n < 1024.0 or unit == "GiB":
            return f"{n:.1f} {unit}"
        n /= 1024.0
    return f"{n:.1f} GiB"


def run_server(host: str, port: int, dest_dir: Path, verify: bool) -> None:
    dest_dir.mkdir(parents=True, exist_ok=True)
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as srv:
        srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        srv.bind((host, port))
        srv.listen(4)
        print(f"[server] Listening on {host}:{port} -> {dest_dir}")

        while True:
            conn, addr = srv.accept()
            with conn:
                conn.settimeout(SOCKET_TIMEOUT)
                try:
                    meta = recv_json_line(conn)
                    name = Path(meta["name"]).name
                    expected_size = int(meta["size"])
                    expected_sha = meta.get("sha256") or ""

                    target = dest_dir / name
                    part = dest_dir / f".{name}.part"
                    if target.exists() and target.stat().st_size == expected_size:
                        send_json_line(conn, {"status": "exists", "offset": expected_size})
                        print(f"[server] Already complete: {target}")
                        continue

                    offset = part.stat().st_size if part.exists() else 0
                    if offset > expected_size:
                        offset = 0
                        part.unlink(missing_ok=True)

                    send_json_line(conn, {"status": "ok", "offset": offset})
                    print(f"[server] {addr[0]} sending '{name}' ({fmt_bytes(expected_size)}), resume @ {offset}")

                    received = offset
                    t0 = time.monotonic()
                    with part.open("ab" if offset > 0 else "wb") as out:
                        while received < expected_size:
                            to_read = min(CHUNK_SIZE, expected_size - received)
                            data = conn.recv(to_read)
                            if not data:
                                raise ConnectionError(f"Link dropped at byte {received}/{expected_size}")
                            out.write(data)
                            received += len(data)
                    dt = max(time.monotonic() - t0, 1e-6)
                    rate = (received - offset) / dt

                    sha_match = True
                    if verify and expected_sha:
                        sha_match = sha256_file(part) == expected_sha
                    if sha_match:
                        os.replace(part, target)
                        print(f"[server] Complete: {target} ({fmt_bytes(rate)}/s)")
                    else:
                        print(f"[server] SHA-256 mismatch for {part}; keeping .part for inspection")

                    send_json_line(conn, {"status": "done", "bytes": received, "sha256_match": sha_match})
                except Exception as exc:
                    print(f"[server] Session interrupted ({addr[0]}): {exc}")


def run_client(host: str, port: int, src: Path, retries: int, retry_delay: float, verify: bool) -> None:
    if not src.is_file():
        sys.exit(f"[err] File not found: {src}")

    size = src.stat().st_size
    digest = sha256_file(src) if verify else ""
    if verify:
        print(f"[client] SHA-256: {digest}")

    attempt = 0
    while True:
        attempt += 1
        try:
            with socket.create_connection((host, port), timeout=SOCKET_TIMEOUT) as conn:
                conn.settimeout(SOCKET_TIMEOUT)
                send_json_line(conn, {"name": src.name, "size": size, "sha256": digest})
                reply = recv_json_line(conn)
                if reply.get("status") == "exists":
                    print(f"[client] Remote already has complete '{src.name}'.")
                    return

                offset = int(reply.get("offset", 0))
                print(f"[client] Connected to {host}:{port} — resuming at byte {offset}/{size}")

                sent = offset
                t0 = time.monotonic()
                last_print = t0
                with src.open("rb") as f:
                    f.seek(offset)
                    while sent < size:
                        chunk = f.read(CHUNK_SIZE)
                        if not chunk:
                            break
                        conn.sendall(chunk)
                        sent += len(chunk)
                        now = time.monotonic()
                        if now - last_print >= 1.0 or sent == size:
                            pct = (sent / size * 100.0) if size else 100.0
                            rate = (sent - offset) / max(now - t0, 1e-6)
                            print(
                                f"\r[client] {pct:5.1f}%  {fmt_bytes(sent)}/{fmt_bytes(size)}  {fmt_bytes(rate)}/s",
                                end="",
                                flush=True,
                            )
                            last_print = now

                print()
                done = recv_json_line(conn)
                if done.get("status") == "done" and done.get("sha256_match", True):
                    print("[client] Transfer verified and complete.")
                    return
                raise RuntimeError(f"Server reported failure: {done}")
        except Exception as exc:
            if retries > 0 and attempt >= retries:
                sys.exit(f"[err] Giving up after {attempt} attempts: {exc}")
            print(f"\n[warn] Attempt {attempt} interrupted: {exc}. Retrying in {retry_delay:.1f}s...")
            time.sleep(retry_delay)


def main() -> None:
    parser = argparse.ArgumentParser(description="Play Machine Gigabit auto-resume file transfer")
    sub = parser.add_subparsers(dest="mode", required=True)

    srv = sub.add_parser("serve", help="Run receiver on PS5")
    srv.add_argument("--host", default="0.0.0.0")
    srv.add_argument("--port", type=int, default=9191)
    srv.add_argument("--dest", type=Path, required=True)
    srv.add_argument("--no-verify", action="store_true")

    cli = sub.add_parser("send", help="Send file from PC to PS5")
    cli.add_argument("--host", required=True, help="PS5 IP address")
    cli.add_argument("--port", type=int, default=9191)
    cli.add_argument("--file", type=Path, required=True)
    cli.add_argument("--retries", type=int, default=0, help="0 = infinite retries")
    cli.add_argument("--retry-delay", type=float, default=1.5)
    cli.add_argument("--no-verify", action="store_true")

    args = parser.parse_args()
    if args.mode == "serve":
        run_server(args.host, args.port, args.dest, not args.no_verify)
    else:
        run_client(args.host, args.port, args.file, args.retries, args.retry_delay, not args.no_verify)


if __name__ == "__main__":
    main()
