#!/usr/bin/env python3
"""Stage modular Play Machine WebKit app directory for offline AppCache or PC host."""

import argparse
import os
import shutil
import sys

from gen_version import get_version_info

RETIRED_RUNTIME_FILES = (
    "firmware.js", "rop.js", "webkit.js", "socket_test.js",
    "lua-vm.js", "utils/mem.js", "utils/syscalls.js",
)


def copy_tree(src, dst):
    os.makedirs(dst, exist_ok=True)
    for root, dirs, files in os.walk(src):
        dirs.sort()
        for f in sorted(files):
            if f.startswith(".") or f.endswith(".DS_Store"):
                continue
            src_file = os.path.join(root, f)
            rel = os.path.relpath(src_file, src)
            dst_file = os.path.join(dst, rel)
            os.makedirs(os.path.dirname(dst_file), exist_ok=True)
            shutil.copy2(src_file, dst_file)


def copy_file_tree(root, dst, relatives):
    for relative in relatives:
        source = os.path.join(root, relative)
        target = os.path.join(dst, relative)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        shutil.copy2(source, target)


def main():
    parser = argparse.ArgumentParser(description="Build modular Play Machine WebKit directory")
    parser.add_argument("--output-dir", required=True)
    parser.add_argument("--loader-dir", required=True)
    parser.add_argument("--title", default=None)
    parser.add_argument("--version", default=None)
    parser.add_argument("--build-time", default=None)
    parser.add_argument("--elfldr-name", default="elfldr-ps5.elf")
    parser.add_argument("--elfldr-bin", default=None)
    parser.add_argument("--payload-name", default="ps5-linux-loader.elf")
    parser.add_argument("--payload-bin", default=None)
    parser.add_argument("--ui-dir", default=os.path.join("frontend", "launcher"))
    args = parser.parse_args()

    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    output_dir = os.path.abspath(args.output_dir)
    loader_dir = os.path.abspath(args.loader_dir)

    runtime_entry = os.path.join(loader_dir, "vendor", "wobkot", "src", "userland.js")
    if not os.path.isfile(runtime_entry):
        raise SystemExit(
            f"Missing upstream runtime at {loader_dir}; run ./tools/download_deps.sh first."
        )

    version_info = get_version_info()
    version = args.version or version_info["full"]
    build_time = args.build_time or version_info["build_time"]

    if os.path.isdir(output_dir):
        shutil.rmtree(output_dir)
    os.makedirs(os.path.join(output_dir, "src"), exist_ok=True)
    os.makedirs(os.path.join(output_dir, "offsets"), exist_ok=True)
    os.makedirs(os.path.join(output_dir, "shared"), exist_ok=True)
    os.makedirs(os.path.join(output_dir, "payloads"), exist_ok=True)
    os.makedirs(os.path.join(output_dir, "vendor", "wobkot"), exist_ok=True)

    copy_tree(os.path.join(loader_dir, "src"), os.path.join(output_dir, "src"))
    copy_tree(os.path.join(loader_dir, "offsets"), os.path.join(output_dir, "offsets"))
    copy_tree(os.path.join(loader_dir, "shared"), os.path.join(output_dir, "shared"))
    copy_file_tree(
        os.path.join(loader_dir, "vendor", "wobkot"),
        os.path.join(output_dir, "vendor", "wobkot"),
        (
            "LICENSE.txt",
            "src/misc.js",
            "src/userland.js",
            "src/kernel.js",
            "src/ps5/impl.js",
            "src/ps5/relapse.js",
        ),
    )
    for relative in RETIRED_RUNTIME_FILES:
        retired = os.path.join(output_dir, "src", relative)
        if os.path.isfile(retired):
            os.unlink(retired)

    if args.elfldr_bin:
        if not os.path.isfile(args.elfldr_bin):
            raise SystemExit(f"Missing elfldr binary: {args.elfldr_bin}")
        for name in os.listdir(os.path.join(output_dir, "shared")):
            if name.startswith("elfldr-ps5") and name.endswith(".elf"):
                os.unlink(os.path.join(output_dir, "shared", name))
        shutil.copy2(args.elfldr_bin, os.path.join(output_dir, "shared", args.elfldr_name))

    if args.payload_bin:
        if not os.path.isfile(args.payload_bin):
            raise SystemExit(f"Missing payload binary: {args.payload_bin}")
        shutil.copy2(args.payload_bin, os.path.join(output_dir, args.payload_name))

    relapse_src = os.path.join(loader_dir, "payloads", "relapse.js")
    shutil.copy2(relapse_src, os.path.join(output_dir, "payloads", "relapse.js"))
    upstream_payloads = os.path.join(os.path.dirname(loader_dir), "payloads")
    for fname in ("autoload.js", "autoloader.js"):
        local_src = os.path.join(repo_root, "payloads", fname)
        src = local_src if os.path.isfile(local_src) else os.path.join(upstream_payloads, fname)
        if not os.path.isfile(src):
            raise SystemExit(f"Missing payload script {fname}; run ./tools/download_deps.sh first.")
        shutil.copy2(src, os.path.join(output_dir, "payloads", fname))

    ui_dir = args.ui_dir if os.path.isabs(args.ui_dir) else os.path.join(repo_root, args.ui_dir)
    default_ui_dir = os.path.join(repo_root, "frontend", "launcher")
    shutil.copy2(os.path.join(ui_dir, "style.css"), os.path.join(output_dir, "style.css"))
    shutil.copy2(os.path.join(ui_dir, "app.js"), os.path.join(output_dir, "app.js"))

    ui_template = os.path.join(ui_dir, "index.html")
    template_path = ui_template if os.path.isfile(ui_template) else os.path.join(default_ui_dir, "index.html")
    with open(template_path, "r", encoding="utf-8") as f:
        html = f.read()

    html = html.replace("[[VERSION_PLACEHOLDER]]", version)
    html = html.replace("[[BUILD_TIME_PLACEHOLDER]]", build_time)
    html = html.replace("[[ELFLDR_FILENAME]]", args.elfldr_name)
    html = html.replace("[[PAYLOAD_ELF_FILENAME]]", args.payload_name)

    with open(os.path.join(output_dir, "index.html"), "w", encoding="utf-8") as f:
        f.write(html)

    print(f"Staged Play Machine WebKit bundle into {output_dir}")
    print(f"  entry:       index.html ({len(html)} bytes)")
    print(f"  elfldr:      shared/{args.elfldr_name}")
    print(f"  target ELF:  {args.payload_name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
