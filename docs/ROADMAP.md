# Sayanox OS Roadmap (Plan of Record)

**Decisions (do not change):**
- Base: Debian 13 "trixie" (LFS deferred to year 2+)
- Bootstrap tool: mmdebstrap (not debootstrap)
- Architecture: x86_64 first, arm64 later
- Desktop: KDE Plasma 6
- Installer: Calamares (+ custom branding module)
- Package format: .deb only (no new format)
- ID_LIKE=debian is mandatory
- Sayanox tools (.sa) only — no Python/bash user-facing tools

---

## Phase 0 (Weeks 1–2) — Completed (merged on arena/f8d691f5-sayanox-os)

[x] Repo layout: build/, overlay/, docs/
[x] build/00-debootstrap.sh — trixie minbase rootfs via mmdebstrap (x86_64)
[ ] Rootfs boot test in QEMU → sayanox-0.0.1-bootable (must be run on build host)

## Phase 1 (Weeks 2–4) — Branding + Live ISO (in progress)

[x] /etc/os-release, /etc/issue (Sayanox OS, ID_LIKE=debian) — overlay/etc/
[x] Locale en_US.UTF-8 (all-English default at boot), display manager (sddm) — overlay/etc/, build/10-branding.sh
[x] GRUB theme + Plymouth splash, Bengali font (fonts-noto-bengali) — overlay + branding/
[x] Kernel + live-boot/live-config, live user (sayanox) with SDDM autologin, SDDM theme — build/10-branding.sh
[x] squashfs + GRUB (themed menu; BIOS + UEFI when host has grub-efi-amd64-bin) → sayanox-0.0.1.iso + .sha256 — build/20-iso.sh
[ ] Host build + QEMU boot test (Debian 13 build host) — `make phase1`
[ ] Milestone: sayanox-0.0.1-iso (pending host build)

## Phase 2 (Months 1–2) — Identity Layer (highest priority) — COMPLETE

Merged via PR #4 (commits 1e6cb19 + 3a50bea); CI builds gen2 and
smoke-tests the tools. Host steps remain: ISO rebuild including
the debs, aptly publish (domain + signing key).

[x] sx as .deb at /usr/bin/sx + stdlib at /usr/lib/sayanox/stdlib
[x] .sa MIME type (text/x-sayanox), editor grammar, man pages (8)
[x] 7 sayanox-* tools in .sa (fetch, welcome, install, update, doctor, backup, driver)
[x] Own APT repo scaffold (deb.sayanox.org, aptly + gpg, sayanox-archive-keyring) — build/40-repo.sh; publish pending domain/key
[x] Plasma global theme, wallpaper, icons (cursor + sounds pending)
[x] Milestone: sayanox-0.1-alpha (packages versioned 0.1.0-alpha)

## Phase 3 (Months 2–4) — Installer + Security (code-complete)

[x] Calamares + branding (installer/calamares/, SAX_INSTALLER=calamares), LUKS via partition module (cryptsetup in live rootfs)
[x] UEFI + Secure Boot (Debian signed shim): SAX_SECURE_BOOT=1 in build/20-iso.sh
[x] Developer toolchain toggle (sx dev / sayanox-dev, build-essential + git)
[x] Website (website/, GitHub Pages) + DistroWatch submission text (docs/DISTROWATCH.md)
[ ] Host verification: install + LUKS + Secure Boot on hardware, ISO QEMU boot
[ ] Milestone: sayanox-0.2.0 (pending host verification)

## Phase 4 (Months 4–8) — Differentiation

[ ] sxpkg (package manager frontend)
[ ] linux-image-sayanox kernel flavor
[ ] TUI apps in .sa, GTK4/Qt bindings, first GUI app in .sa
[ ] Bengali-first features (IME, TTS, offline dictionary/Wikipedia), low-spec profile
[ ] Milestone: sayanox-1.0

## Phase 5 (Year 2+) — Evolution

[ ] LFS VM learning project (not a shipping base)
[ ] Replace Debian components one at a time (init, shell, coreutils, package manager) with rollback paths

---

## Hard Constraints

- Do not fork Debian repos; keep upstream archives intact
- Do not ship x86_64 and arm64 together
- No Firefox-on-own-kernel promises before community discussion

---

## Supporting artifacts (added)

- `.gitignore` — build artifacts excluded from Git
- `Makefile` — build orchestrator (bootstrap, branding, iso, image, check, clean)
- `.github/workflows/ci.yml` — CI: shell syntax validation + Bengali-free text check
- `overlay/usr/lib/systemd/system/*.service` — Sayanox systemd service stubs
- `overlay/etc/motd`, `overlay/etc/issue.net` — English boot/banner messages
- `packages/repo/` — Phase 2 APT repo placeholder (`deb.sayanox.org`)
- `build/check.py` — repository validation (`make check`: empty files, PNG/XML/desktop/units, man page freshness)
- `sayanox/man/sx.8` — sx(8) man page source (`make manpages` → `overlay/usr/share/man/man8/sx.8.gz`)
- `overlay/usr/share/sddm/themes/sayanox/` — Phase 1 SDDM login theme
- `build/30-packages.sh` — Phase 2 .deb packaging (gen2 compiles .sa -> C -> binaries; sources ship in /usr/lib/sayanox/tools/)
- `build/40-repo.sh` + `packages/repo/aptly.conf` — Phase 2 APT repo tooling (deb.sayanox.org; publish needs maintainer key)
- `sayanox/stdlib/` — shared .sa stdlib (text, proc, sysinfo) spliced with `use`
- `editors/` — .sa editor grammars (VS Code TextMate vendored from sayan9168/sayanox + Vim)
- `overlay/usr/share/color-schemes/` + `wallpapers/Sayanox/` + `icons/sayanox/` — Phase 2 Plasma identity files
