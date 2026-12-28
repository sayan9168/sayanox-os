#!/usr/bin/env python3
"""Sayanox OS repository checks.

Run by ``make check`` locally and by CI (.github/workflows/ci.yml).
Validates things ``bash -n`` cannot: empty/corrupt placeholder files,
PNG headers, XML well-formedness, desktop entries, systemd unit
basics, the generated man page, and required-file presence.

Exit code 0 means every check passed.
"""

import configparser
import gzip
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {".git", "rootfs", "image", "node_modules", "__pycache__", ".venv"}
# Generated build artifacts are gitignored; never count them as failures.
ARTIFACT_SUFFIXES = {".iso", ".img", ".deb", ".qcow2", ".vmdk", ".buildinfo", ".changes"}

REQUIRED = [
    "build/00-debootstrap.sh",
    "build/10-branding.sh",
    "build/20-iso.sh",
    "build/check.py",
    "Makefile",
    "LICENSE",
    "README.md",
    "overlay/etc/os-release",
    "overlay/etc/issue",
    "overlay/usr/share/mime/packages/sayanox-sa.xml",
    "overlay/usr/share/sddm/themes/sayanox/Main.qml",
    "overlay/usr/share/sddm/themes/sayanox/theme.conf",
    "overlay/usr/share/sddm/themes/sayanox/metadata.desktop",
    "sayanox/man/sx.8",
    "overlay/usr/share/man/man8/sx.8.gz",
    "sayanox/tools/sx.sa",
]

failures = []


def fail(msg):
    failures.append(msg)
    print(f"FAIL: {msg}")


def iter_files():
    for p in sorted(ROOT.rglob("*")):
        if not p.is_file():
            continue
        if any(part in SKIP_DIRS for part in p.relative_to(ROOT).parts):
            continue
        yield p


def main():
    files = list(iter_files())

    # 1. No empty files (catches truncated placeholders like 0-byte .gz/.png).
    for p in files:
        if p.suffix.lower() in ARTIFACT_SUFFIXES:
            continue
        if p.stat().st_size == 0:
            fail(f"empty file: {p.relative_to(ROOT)}")

    # 2. Every .png must start with the PNG magic bytes.
    for p in files:
        if p.suffix.lower() == ".png" and p.stat().st_size > 0:
            if p.read_bytes()[:8] != b"\x89PNG\r\n\x1a\n":
                fail(f"invalid PNG header: {p.relative_to(ROOT)}")

    # 3. Generated man page must be valid gzip and match its source.
    gz_path = ROOT / "overlay/usr/share/man/man8/sx.8.gz"
    src_path = ROOT / "sayanox/man/sx.8"
    if gz_path.is_file() and gz_path.stat().st_size > 0 and src_path.is_file():
        try:
            data = gzip.decompress(gz_path.read_bytes())
        except Exception as exc:  # noqa: BLE001 - report any gzip error
            fail(f"sx.8.gz is not valid gzip: {exc}")
        else:
            if data != src_path.read_bytes():
                fail("sx.8.gz is stale - regenerate with 'make manpages'")

    # 4. Every XML file must be well-formed.
    for p in files:
        if p.suffix.lower() == ".xml":
            try:
                ET.parse(p)
            except Exception as exc:  # noqa: BLE001 - report any parse error
                fail(f"invalid XML {p.relative_to(ROOT)}: {exc}")

    # 5. Desktop entries must have a [Desktop Entry] section with Name=.
    for p in files:
        if p.suffix.lower() != ".desktop":
            continue
        cp = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            cp.read(p, encoding="utf-8")
        except Exception as exc:  # noqa: BLE001 - report any parse error
            fail(f"unparsable desktop entry {p.relative_to(ROOT)}: {exc}")
            continue
        if not cp.has_section("Desktop Entry") or not cp.has_option("Desktop Entry", "Name"):
            fail(f"desktop entry missing [Desktop Entry] Name=: {p.relative_to(ROOT)}")

    # 6. Systemd units must at least have [Unit] and Description=.
    units_dir = ROOT / "overlay/usr/lib/systemd/system"
    if units_dir.is_dir():
        for p in sorted(units_dir.glob("*")):
            if not p.is_file():
                continue
            text = p.read_text(encoding="utf-8", errors="ignore")
            if "[Unit]" not in text or "Description=" not in text:
                fail(f"systemd unit missing [Unit]/Description=: {p.name}")

    # 7. Required files must exist.
    for rel in REQUIRED:
        if not (ROOT / rel).is_file():
            fail(f"missing required file: {rel}")

    if failures:
        print(f"\n{len(failures)} check(s) failed")
        return 1
    print("OK: all repository checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
