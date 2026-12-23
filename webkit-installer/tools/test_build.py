#!/usr/bin/env python3
"""Smoke tests for Play Machine WebKit Installer (PMCH00001) build outputs."""

import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def assert_contains(path, needle):
    text = open(path, encoding="utf-8").read()
    assert needle in text, f"Expected {needle!r} in {path}"


def assert_not_contains(path, needle):
    text = open(path, encoding="utf-8").read()
    assert needle not in text, f"Unexpected {needle!r} in {path}"


def main():
    # 1. param.json.template isolation checks
    param = json.loads(open(os.path.join(ROOT, "assets", "param.json.template"), encoding="utf-8").read())
    assert param["titleId"] == "PMCH00001"
    assert param["applicationCategoryType"] == 65536
    assert param["deeplinkUri"] == "http://127.0.0.1:18183/app/index.html"
    for lang in ("en-US", "es-419", "es-ES"):
        assert param["localizedParameters"][lang]["titleName"] == "Play Machine"

    # 2. C header & HTTP server isolation checks
    assert_contains(os.path.join(ROOT, "include", "playmachine.h"), "#define PMCH_PORT 18183")
    assert_contains(os.path.join(ROOT, "include", "playmachine.h"), '#define PMCH_TITLE_ID "PMCH00001"')
    assert_contains(os.path.join(ROOT, "include", "playmachine.h"), '#define PMCH_THREAD_NAME "playmachine.elf"')
    assert_contains(os.path.join(ROOT, "src", "http_server.c"), "confirm=all-webkit-apps")
    assert_not_contains(os.path.join(ROOT, "src", "main.c"), "autoload.txt")
    assert_not_contains(os.path.join(ROOT, "src", "http_server.c"), "autoload.txt")

    # 3. Verify staged AppCache manifest if registry was built
    manifest = os.path.join(ROOT, "frontend", "dist", "cache.appcache")
    if os.path.isfile(manifest):
        assert_contains(manifest, "CACHE MANIFEST")
        assert_contains(manifest, "PMCH00001 :18183")
        assert_contains(manifest, "/app/index.html")
        assert_contains(manifest, "/__complete__")
        assert_contains(manifest, "ps5-linux-loader-")
        assert_not_contains(manifest, "autoload.txt")

    print("All Play Machine WebKit build checks passed!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
