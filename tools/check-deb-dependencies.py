#!/usr/bin/env python3
"""Check candidate Debian runtime dependency names against real distro package indexes.

The script downloads the compressed Packages indexes for Debian/Ubuntu releases we intend to
support, then reports whether each candidate package name (or an alternative in a `a | b` group)
exists. No package is installed and no system file is modified.
"""
import lzma
import os
import ssl
import sys
import tempfile
import urllib.request

SUITES = {
    "ubuntu-jammy": [
        "https://archive.ubuntu.com/ubuntu/dists/jammy/main/binary-amd64/Packages.xz",
        "https://archive.ubuntu.com/ubuntu/dists/jammy/universe/binary-amd64/Packages.xz",
    ],
    "ubuntu-noble": [
        "https://archive.ubuntu.com/ubuntu/dists/noble/main/binary-amd64/Packages.xz",
        "https://archive.ubuntu.com/ubuntu/dists/noble/universe/binary-amd64/Packages.xz",
    ],
    "debian-bookworm": [
        "https://deb.debian.org/debian/dists/bookworm/main/binary-amd64/Packages.xz",
    ],
    "debian-trixie": [
        "https://ftp.debian.org/debian/dists/trixie/main/binary-amd64/Packages.xz",
    ],
}
# Each entry is a Debian dependency group: alternatives separated by "|".
CANDIDATES = [
    "libgtk-3-0t64 | libgtk-3-0",
    "libnotify4",
    "libnss3",
    "libxss1",
    "libxtst6",
    "xdg-utils",
    "libatspi2.0-0t64 | libatspi2.0-0",
    "libuuid1",
    "libsecret-1-0",
    "libsecret-1-0t64 | libsecret-1-0",
    "libgbm1",
    "libasound2t64 | libasound2",
    "libcups2t64 | libcups2",
    "libatk1.0-0t64 | libatk1.0-0",
    "libatk-bridge2.0-0t64 | libatk-bridge2.0-0",
    "libcairo2",
    "libpango-1.0-0",
    "libxkbcommon0",
    "libdrm2",
    "libxcomposite1",
    "libxdamage1",
    "libxfixes3",
    "libxrandr2",
    "libnspr4",
    "libdbus-1-3",
    "libglib2.0-0t64 | libglib2.0-0",
]


def fetch(url: str, cache_dir: str) -> str:
    path = os.path.join(cache_dir, url.rsplit("/dists/", 1)[1].replace("/", "_"))
    if not os.path.exists(path):
        print(f"  downloading {url}", file=sys.stderr, flush=True)
        ctx = ssl.create_default_context()
        req = urllib.request.Request(url, headers={"User-Agent": "dsh-linux-deb-dependency-check"})
        with urllib.request.urlopen(req, timeout=180, context=ctx) as response, open(path + ".tmp", "wb") as target:
            while True:
                chunk = response.read(1 << 20)
                if not chunk:
                    break
                target.write(chunk)
        os.replace(path + ".tmp", path)
    return path


def index_for(suite: str, cache_dir: str) -> tuple[set[str], set[str]]:
    names: set[str] = set()
    provides: set[str] = set()
    for url in SUITES[suite]:
        path = fetch(url, cache_dir)
        print(f"  reading {os.path.basename(path)}", file=sys.stderr, flush=True)
        with lzma.open(path, "rt", encoding="utf-8", errors="replace") as stream:
            package = None
            for line in stream:
                if line.startswith("Package: "):
                    package = line.split(":", 1)[1].strip()
                    names.add(package)
                elif line.startswith("Provides: ") and package:
                    for item in line.split(":", 1)[1].split(","):
                        provides.add(item.strip().split(" ", 1)[0])
    return names, provides


def main() -> int:
    cache_dir = os.environ.get("DSH_DEB_INDEX_CACHE", os.path.join(tempfile.gettempdir(), "dsh-deb-indexes"))
    os.makedirs(cache_dir, exist_ok=True)
    indexes = {}
    for suite in SUITES:
        print(f"[index] {suite}", file=sys.stderr, flush=True)
        indexes[suite] = index_for(suite, cache_dir)
    print()
    header = "dependency group".ljust(46) + "".join(s.ljust(18) for s in SUITES)
    print(header)
    print("-" * len(header))
    missing = []
    for group in CANDIDATES:
        alternatives = [part.strip() for part in group.split("|")]
        cells = []
        ok_suites = 0
        for suite in SUITES:
            names, provides = indexes[suite]
            found = next((name for name in alternatives if name in names or name in provides), None)
            cells.append((found or "MISSING").ljust(18))
            if found:
                ok_suites += 1
        if ok_suites < len(SUITES):
            missing.append(group)
        print(group.ljust(46) + "".join(cells))
    print()
    if missing:
        print("Groups missing in at least one suite:")
        for group in missing:
            print("  -", group)
    else:
        print("All groups are available in every checked suite.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
