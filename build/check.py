#!/usr/bin/env python3
"""Sayanox OS repository checks.

Run by ``make check`` locally and by CI (.github/workflows/ci.yml).
Validates things ``bash -n`` cannot: empty/corrupt placeholder files,
PNG headers, XML well-formedness, JSON grammars, desktop entries,
systemd unit basics, generated man page freshness, unimplemented
.sa stubs, manifest/tool consistency, and required-file presence.

Exit code 0 means every check passed.
"""

import configparser
import gzip
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {".git", "rootfs", "image", "node_modules", "__pycache__", ".venv", "pkg-stage", "sayanox-lang"}
# Generated build artifacts are gitignored; never count them as failures.
ARTIFACT_SUFFIXES = {".iso", ".img", ".deb", ".qcow2", ".vmdk", ".buildinfo", ".changes"}

REQUIRED = [
    "build/00-debootstrap.sh",
    "build/10-branding.sh",
    "build/20-iso.sh",
    "build/30-packages.sh",
    "build/40-repo.sh",
    "build/check.py",
    "Makefile",
    "LICENSE",
    "README.md",
    "overlay/etc/os-release",
    "overlay/etc/issue",
    "overlay/etc/apt/sources.list.d/sayanox.sources",
    "overlay/usr/share/mime/packages/sayanox-sa.xml",
    "overlay/usr/share/sddm/themes/sayanox/Main.qml",
    "overlay/usr/share/sddm/themes/sayanox/theme.conf",
    "overlay/usr/share/sddm/themes/sayanox/metadata.desktop",
    "overlay/usr/share/color-schemes/Sayanox.colors",
    "overlay/usr/share/wallpapers/Sayanox/metadata.desktop",
    "sayanox/tools/sx.sa",
    "sayanox/tools/sayanox-fetch.sa",
    "sayanox/tools/sayanox-welcome.sa",
    "sayanox/tools/sayanox-install.sa",
    "sayanox/tools/sayanox-update.sa",
    "sayanox/tools/sayanox-doctor.sa",
    "sayanox/tools/sayanox-backup.sa",
    "sayanox/tools/sayanox-driver.sa",
    "sayanox/tools/sayanox-dev.sa",
    "sayanox/tools/sxpkg.sa",
    "sayanox/tools/sayanox-tui.sa",
    "sayanox/tools/sayanox-dict.sa",
    "sayanox/tools/sayanox-wiki.sa",
    "sayanox/tools/sayanox-notes.sa",
    "sayanox/tools/sayanox-calc.sa",
    "sayanox/tools/sayanox-about.sa",
    "sayanox/tools/sayanox-shell.sa",
    "sayanox/stdlib/text.sa",
    "sayanox/stdlib/proc.sa",
    "sayanox/stdlib/sysinfo.sa",
    "sayanox/man/sx.8",
    "sayanox/man/sayanox-fetch.8",
    "sayanox/man/sayanox-welcome.8",
    "sayanox/man/sayanox-install.8",
    "sayanox/man/sayanox-update.8",
    "sayanox/man/sayanox-doctor.8",
    "sayanox/man/sayanox-backup.8",
    "sayanox/man/sayanox-driver.8",
    "sayanox/man/sayanox-dev.8",
    "sayanox/man/sxpkg.8",
    "sayanox/man/sayanox-tui.8",
    "sayanox/man/sayanox-dict.8",
    "sayanox/man/sayanox-wiki.8",
    "sayanox/man/sayanox-notes.8",
    "sayanox/man/sayanox-calc.8",
    "sayanox/man/sayanox-about.8",
    "sayanox/man/sayanox-shell.8",
    "overlay/usr/share/man/man8/sx.8.gz",
    "overlay/usr/share/man/man8/sayanox-fetch.8.gz",
    "overlay/usr/share/man/man8/sayanox-welcome.8.gz",
    "overlay/usr/share/man/man8/sayanox-install.8.gz",
    "overlay/usr/share/man/man8/sayanox-update.8.gz",
    "overlay/usr/share/man/man8/sayanox-doctor.8.gz",
    "overlay/usr/share/man/man8/sayanox-backup.8.gz",
    "overlay/usr/share/man/man8/sayanox-driver.8.gz",
    "overlay/usr/share/man/man8/sayanox-dev.8.gz",
    "overlay/usr/share/man/man8/sxpkg.8.gz",
    "overlay/usr/share/man/man8/sayanox-tui.8.gz",
    "overlay/usr/share/man/man8/sayanox-dict.8.gz",
    "overlay/usr/share/man/man8/sayanox-wiki.8.gz",
    "overlay/usr/share/man/man8/sayanox-notes.8.gz",
    "overlay/usr/share/man/man8/sayanox-calc.8.gz",
    "overlay/usr/share/man/man8/sayanox-about.8.gz",
    "overlay/usr/share/man/man8/sayanox-shell.8.gz",
    "overlay/usr/share/sayanox/dict/bn-en.txt",
    "overlay/usr/share/sayanox/wiki/bn.txt",
    # Phase 5: LFS lab + evolution docs
    "build/50-lfs-lab.sh",
    "docs/LFS-LAB.md",
    "docs/PHASE5.md",
    # Phase 6: host verification kit + automated QEMU boot tests
    "build/60-verify.sh",
    "build/70-qemu-smoke.sh",
    "docs/HOST-VERIFICATION.md",
    # Phase 2 identity (completed): cursor + sound themes, skel defaults
    "overlay/usr/share/icons/sayanox-cursors/index.theme",
    "overlay/usr/share/icons/sayanox-cursors/cursors/default",
    "overlay/usr/share/icons/sayanox-cursors/cursors/left_ptr",
    "overlay/usr/share/icons/sayanox-cursors/cursors/pointer",
    "overlay/usr/share/sounds/sayanox/index.theme",
    "overlay/usr/share/sounds/sayanox/stereo/desktop-login.wav",
    "overlay/usr/share/sounds/sayanox/stereo/desktop-logout.wav",
    "overlay/etc/skel/.config/kcminputrc",
    "overlay/etc/skel/.config/kdeglobals",
    "editors/vscode/sayanox.tmLanguage.json",
    "editors/vim/syntax/sayanox.vim",
    "packages/repo/aptly.conf",
    # Phase 3: Calamares installer + branding
    "installer/calamares/settings.conf",
    "installer/calamares/branding/branding.desc",
    "installer/calamares/branding/logo.svg",
    "installer/calamares/branding/show.qml",
    "installer/calamares/branding/welcome.png",
    "installer/calamares/modules/partition.conf",
    "installer/calamares/modules/users.conf",
    "installer/calamares/modules/unpackfs.conf",
    "installer/calamares/modules/displaymanager.conf",
    "installer/sayanox-installer.desktop",
    # Phase 3: website + CI + submission draft
    "website/index.html",
    "website/logo.svg",
    ".github/workflows/pages.yml",
    ".github/workflows/iso.yml",
    ".github/workflows/repo.yml",
    "docs/DISTROWATCH.md",
    # Security hardening + all-language support overlays
    "overlay/etc/sysctl.d/99-sayanox-hardening.conf",
    "overlay/etc/sysctl.d/98-sayanox-perf.conf",
    "overlay/etc/modprobe.d/99-sayanox-blacklist.conf",
    "overlay/etc/modules-load.d/sayanox-bbr.conf",
    "overlay/etc/security/pwquality.conf",
    "overlay/etc/sudoers.d/99-sayanox-hardening",
    "overlay/etc/apt/apt.conf.d/20auto-upgrades",
    "overlay/etc/apt/apt.conf.d/50unattended-upgrades",
    "overlay/etc/nftables.conf",
    "overlay/etc/systemd/zram-generator.conf",
    "overlay/etc/systemd/journald.conf.d/99-sayanox.conf",
    "overlay/etc/profile.d/99-sayanox-umask.sh",
    "overlay/etc/xdg/autostart/ibus.desktop",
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

    # 2b. Cursor files must be Xcursor images; sounds must be RIFF/WAVE.
    for p in files:
        if p.suffix.lower() == ".wav" and p.stat().st_size > 0:
            head = p.read_bytes()[:12]
            if len(head) < 12 or head[:4] != b"RIFF" or head[8:12] != b"WAVE":
                fail(f"invalid WAV header: {p.relative_to(ROOT)}")
    cursors_dir = ROOT / "overlay/usr/share/icons/sayanox-cursors/cursors"
    if cursors_dir.is_dir():
        for p in sorted(cursors_dir.iterdir()):
            if p.is_file() and p.stat().st_size > 0 and p.read_bytes()[:4] != b"Xcur":
                fail(f"invalid Xcursor file: {p.relative_to(ROOT)}")
    # Cursor/sound skel defaults must select the Sayanox themes.
    skel_checks = {
        "overlay/etc/skel/.config/kcminputrc": "cursorTheme=SayanoxCursors",
        "overlay/etc/skel/.config/kdeglobals": "SoundThemeName=sayanox",
        "overlay/usr/share/icons/sayanox-cursors/index.theme": "Name=SayanoxCursors",
        "overlay/usr/share/sounds/sayanox/index.theme": "[Sound Theme]",
    }
    for rel, needle in skel_checks.items():
        p = ROOT / rel
        if p.is_file() and needle not in p.read_text(encoding="utf-8", errors="ignore"):
            fail(f"{rel} must contain '{needle}'")

    # 3. Generated man pages must be valid gzip and match their sources.
    man_src = ROOT / "sayanox/man"
    man_dst = ROOT / "overlay/usr/share/man/man8"
    if man_src.is_dir():
        for src in sorted(man_src.glob("*.8")):
            gz = man_dst / (src.name + ".gz")
            rel = gz.relative_to(ROOT)
            if not gz.is_file():
                fail(f"missing generated man page: {rel} (run 'make manpages')")
                continue
            try:
                data = gzip.decompress(gz.read_bytes())
            except Exception as exc:  # noqa: BLE001 - report any gzip error
                fail(f"{rel} is not valid gzip: {exc}")
                continue
            if data != src.read_bytes():
                fail(f"{rel} is stale - regenerate with 'make manpages'")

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

    # 7. Editor grammars must be valid JSON.
    editors_dir = ROOT / "editors"
    if editors_dir.is_dir():
        for p in sorted(editors_dir.rglob("*.json")):
            try:
                json.loads(p.read_text(encoding="utf-8"))
            except Exception as exc:  # noqa: BLE001 - report any parse error
                fail(f"invalid JSON {p.relative_to(ROOT)}: {exc}")

    # 8. No unimplemented Phase 2 stubs may remain in sayanox/tools/.
    tools_dir = ROOT / "sayanox/tools"
    if tools_dir.is_dir():
        for p in sorted(tools_dir.glob("*.sa")):
            text = p.read_text(encoding="utf-8", errors="ignore")
            if "Phase 2 stub" in text:
                fail(f"unimplemented stub remains: {p.relative_to(ROOT)}")

    # 9. packages/manifest.txt and sayanox/tools/ must agree.
    manifest = ROOT / "packages/manifest.txt"
    if manifest.is_file():
        for line in manifest.read_text(encoding="utf-8", errors="ignore").splitlines():
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            name = line.split()[0]
            if name == "sayanox-stdlib":
                stdlib = ROOT / "sayanox/stdlib"
                if not stdlib.is_dir() or not list(stdlib.glob("*.sa")):
                    fail("manifest lists sayanox-stdlib but sayanox/stdlib/*.sa is missing")
                continue
            if name.startswith("sayanox-"):
                if name == "sayanox-sx":
                    base = "sx"
                elif name == "sayanox-sxpkg":
                    base = "sxpkg"
                else:
                    base = name
                if not (ROOT / f"sayanox/tools/{base}.sa").is_file():
                    fail(f"manifest package {name} has no source sayanox/tools/{base}.sa")

    # 9b. Calamares config must select the Sayanox branding and unpack
    #     the live squashfs (Phase 3 install contract).
    calamares = ROOT / "installer/calamares"
    settings = calamares / "settings.conf"
    if settings.is_file():
        text = settings.read_text(encoding="utf-8", errors="ignore")
        if "branding: sayanox" not in text:
            fail("installer/calamares/settings.conf must select 'branding: sayanox'")
    unpack = calamares / "modules/unpackfs.conf"
    if unpack.is_file():
        text = unpack.read_text(encoding="utf-8", errors="ignore")
        if "filesystem.squashfs" not in text:
            fail("installer/calamares/modules/unpackfs.conf must unpack the live squashfs")

    # 10. Required files must exist.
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
