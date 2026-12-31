# Sayanox OS

**Sayanox OS** is a Linux kernel-based operating system that makes the [Sayanox programming language](https://github.com/sayan9168/sayanox) a first-class citizen.

> Minimal. Powerful. Language-first. Reproducible.

## Vision

- **Kernel**: Linux
- **Base**: Minimal Debian 13 "trixie" (mmdebstrap bootstrap)
- **Soul**: Sayanox language deeply integrated into userspace
- **Identity**: Not just another distro — a system where Sayanox is the primary way to build and control the OS

## Core Goals

1. Sayanox as the primary systems language of the OS
2. `sxpkg` evolving into the main package management experience
3. Strong reproducibility and self-hosting philosophy
4. Ability to run normal Linux applications and browsers (via Flatpak/AppImage + native libs)
5. Clean, unique identity and branding

## Architecture Overview

```
┌─────────────────────────────────────┐
│           Applications              │
│     (Flatpak / AppImage / Native)   │
├─────────────────────────────────────┤
│         Sayanox Userspace           │
│  (tools, services, shell helpers)   │
├─────────────────────────────────────┤
│     Minimal Debian Base + glibc     │
├─────────────────────────────────────┤
│           Linux Kernel              │
└─────────────────────────────────────┘
```

## Current Status

- [x] Repository created
- [x] Phase 0: mmdebstrap minbase Trixie rootfs + QEMU boot (build/00-debootstrap.sh) — merged on `arena/f8d691f5-sayanox-os`
- [x] Phase 1 code-complete: kernel + live-boot, live user/autologin, SDDM theme, GRUB/Plymouth branding, squashfs ISO + sha256 (`overlay/`, `build/10-branding.sh`, `build/20-iso.sh`)
- [x] Phase 1 host build: `make phase1` on a Debian 13 host → `sayanox-1.0.0.iso` + QEMU boot test — CI equivalent green (run 52848840865: build + direct/safe/text/BIOS/UEFI QEMU boots + Secure Boot signature gate; Release asset refreshed)
- [x] Phase 2 code-complete: all 7 `sayanox-*` tools + `sx` implemented in Sayanox (`.sa`), shared stdlib, 8 man pages, editor grammars, `.deb` packaging + APT repo scaffold (`sayanox/`, `build/30-packages.sh`, `build/40-repo.sh`, `editors/`); merged via PR #4, CI gen2 build green
- [ ] Phase 2 host steps: publish `deb.sayanox.org` (needs domain + signing key) + ISO rebuild including the debs
- [x] Phase 3 code-complete: Calamares installer + branding (`installer/calamares/`), LUKS via partition module, Secure Boot ISO chain (`SAX_SECURE_BOOT=1`), `sx dev` toggle, website (`website/`, GitHub Pages), DistroWatch text (`docs/DISTROWATCH.md`)
- [ ] Phase 3 host steps: full install test on Debian 13/QEMU, Secure Boot verification on hardware, website screenshots → `sayanox-0.2.0` milestone
- [x] Phase 4 code-complete: `sxpkg` package frontend, `sx tui` text console, `sx dict` offline Bengali dictionary, `sx about` first GUI app (Qt6 QML), `linux-image-sayanox` metapackage, Bengali IME/TTS opt-in (`SAX_BENGALI=1`), low-spec profile (`SAX_PROFILE=low`)
- [ ] Phase 4 host steps: 1.0 hardware verification (install, Secure Boot, GUI on Plasma) → `sayanox-1.0.0` milestone
- [x] Phase 5 code-complete scaffold: `sx shell` (Sayanox REPL), LFS learning lab (`docs/LFS-LAB.md`, `build/50-lfs-lab.sh`, `make lfs-lab` — never the shipping base), component-replacement matrix with rollback paths (`docs/PHASE5.md`); stays on the 1.0.0 line
- [x] Phase 6 verification kit code-complete: `build/60-verify.sh` + `make verify` + `docs/HOST-VERIFICATION.md` sign-off checklist (ISO build → QEMU → install+LUKS → Secure Boot → smoke → publish)
- [ ] Execute verification on a Debian 13 host + hardware → `sayanox-1.0.0` release
- [x] Post-1.0 feature batch: shell `history`/`export` builtins, TUI `dict` entry, doctor Calamares/EFI checks, sxpkg search cap, UTF-8-safe argument validation (Bengali words work through the `sx` dispatcher)
- [x] Post-1.1 feature batch: `sx wiki` offline Bengali-first encyclopedia (50 articles), `sx notes` offline notes, `sx calc` arithmetic calculator, doctor checks 13–15 (disk/memory/route), TUI `wiki`/`notes`/`calc` entries, ISO workflow QEMU boot-smoke test

## Roadmap (plan of record, 6 phases)

- **Phase 0** — Foundation: mmdebstrap Debian 13 "trixie" minbase rootfs (x86_64), boot in QEMU. (`build/00-debootstrap.sh`)
- **Phase 1** — Branding + live ISO: `/etc/os-release` (`ID_LIKE=debian`), GRUB theme, Plymouth, `fonts-lohit-beng-bengali`, locale `en_US.UTF-8` (all-English default at boot), display manager, squashfs + GRUB → `sayanox-1.0.0.iso` (built by the **Build ISO** GitHub workflow; attached to the [v1.0.0 Release](https://github.com/sayan9168/sayanox-os/releases/tag/v1.0.0); QEMU boot paths — direct kernel, BIOS/UEFI GRUB, safe-graphics, text mode, plus a Secure Boot variant under OVMF — are tested in CI by `build/70-qemu-smoke.sh`; on-hardware install verification still pending — see `docs/HOST-VERIFICATION.md`).
- **Phase 2** — Identity layer: `sx` as `.deb` at `/usr/bin/sx` + stdlib at `/usr/lib/sayanox/stdlib`, `.sa` MIME `text/x-sayanox`, editor grammar, man pages, all 7 `sayanox-*` tools in `.sa`, own APT repo (`deb.sayanox.org`, aptly+gpg+`sayanox-archive-keyring`), full visual identity. → `sayanox-0.1-alpha`
- **Phase 3** — Calamares installer + branding, LUKS, UEFI+Secure Boot (Debian signed shim), website, DistroWatch → `sayanox-0.2`
- **Phase 4** — Differentiation: `sxpkg`, `linux-image-sayanox`, TUI apps in `.sa`, GTK4/Qt bindings, first GUI app in `.sa`, Bengali-first features (IME/TTS/offline dictionary), low-spec profile → `sayanox-1.0`
- **Phase 5** (year 2+) — Evolution: LFS learning lab in a VM (never the shipping base); replace Debian components one at a time with rollback paths (`sx shell` first). See `docs/PHASE5.md`.
- **Phase 6** — Release verification: execute `docs/HOST-VERIFICATION.md` on a Debian 13 host + hardware (ISO, QEMU, install/LUKS, Secure Boot, publish) → `sayanox-1.0.0`.

## Locked decisions

Base Debian 13 "trixie" (not LFS, not Arch) · mmdebstrap (not debootstrap) · x86_64 only first · KDE Plasma 6 · Calamares · `.deb` only, never a new package format · `ID_LIKE=debian` mandatory · never fork Debian's repos · no Debian trademarks · every `sayanox-*` user-facing tool written in `.sa`, zero Python/bash.

## Build the live ISO (Phase 1)

On a Debian 13 host with root/sudo:

```bash
sudo apt install mmdebstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin qemu-system-x86
make phase1      # bootstrap + branding + iso (sayanox-1.0.0.iso + .sha256)
# or step by step:  make bootstrap && make branding && make iso
qemu-system-x86_64 -cdrom sayanox-1.0.0.iso -m 2048
make check       # validate scripts + repo files (no root needed)
make manpages    # regenerate sx(8) .gz from sayanox/man/sx.8
```

Live login: user `sayanox`, password `sayanox` (autologin by default when Plasma is installed). `SAX_DESKTOP=none make branding` builds a text-mode ISO without the desktop.

## Repository Structure

```
sayanox-os/
├── README.md
├── docs/
│   ├── ARCHITECTURE.md
│   ├── DESIGN.md
│   ├── MAN_PAGES.md
│   ├── DISTROWATCH.md      # Phase 3 — DistroWatch submission draft
│   ├── LFS-LAB.md          # Phase 5 — LFS learning lab (never ships)
│   ├── PHASE5.md           # Phase 5 — component replacement matrix
│   ├── HOST-VERIFICATION.md # Phase 6 — 1.0.0 release-gate checklist
│   └── ROADMAP.md
├── build/
│   ├── 00-debootstrap.sh   # Phase 0 — mmdebstrap rootfs
│   ├── 10-branding.sh      # Phase 1 — branding (kernel, live user, plymouth, GRUB, SDDM); Phase 3 Calamares (8b)
│   ├── 20-iso.sh           # Phase 1 — squashfs + GRUB → ISO (+ sha256); Phase 3 Secure Boot (7b)
│   ├── 30-packages.sh      # Phase 2 — gen2-compile .sa tools → .deb packages
│   ├── 40-repo.sh          # Phase 2 — publish debs to deb.sayanox.org (aptly)
│   ├── 50-lfs-lab.sh       # Phase 5 — LFS lab host check/plan (learning only)
│   ├── 60-verify.sh        # Phase 6 — host verification kit (make verify)
│   └── check.py            # repo validation (make check)
├── overlay/
│   ├── etc/...             # rootfs overlay (os-release, issue, hostname, locale, …)
│   ├── boot/grub/themes/sayanox/   # GRUB theme + wallpaper
│   ├── usr/share/plymouth/themes/sayanox/   # Plymouth splash
│   └── usr/share/sddm/themes/sayanox/       # SDDM login theme
├── branding/
│   └── sayanox-wallpaper.png
├── packages/               # Phase 2+ (.deb lists for sayanox-* tools)
│   └── manifest.txt
├── sayanox/                # Phase 2 (sayanox-* tools written in .sa)
│   ├── README.md
│   ├── man/sx.8            # sx(8) man page source (make manpages)
│   └── tools/
│       ├── sx.sa
│       ├── sayanox-fetch.sa
│       ├── sayanox-welcome.sa
│       ├── sayanox-install.sa
│       ├── sayanox-update.sa
│       ├── sayanox-doctor.sa
│       ├── sayanox-backup.sa
│       ├── sayanox-driver.sa
│       ├── sayanox-dev.sa        # Phase 3 — developer toolchain toggle
│       ├── sxpkg.sa              # Phase 4 — package manager frontend
│       ├── sayanox-tui.sa        # Phase 4 — text console
│       ├── sayanox-dict.sa       # Phase 4 — offline dictionary
│       ├── sayanox-wiki.sa       # Post-1.1 — offline encyclopedia (Bengali-first)
│       ├── sayanox-notes.sa      # Post-1.1 — offline personal notes
│       ├── sayanox-calc.sa       # Post-1.1 — arithmetic calculator
│       ├── sayanox-about.sa      # Phase 4 — GUI About window
│       └── sayanox-shell.sa      # Phase 5 — Sayanox shell REPL
├── installer/              # Phase 3 — Calamares installer + branding
│   ├── README.md
│   ├── sayanox-installer.desktop   # live-session autostart (live media only)
│   └── calamares/          # settings.conf, branding/sayanox, modules/
├── packages/repo/          # Phase 2 APT repo placeholder (deb.sayanox.org)
│   └── README.md
├── website/                # Phase 3 — project website (GitHub Pages; live: sayanox-os.vercel.app)
│   ├── index.html
│   └── logo.svg
├── .github/workflows/ci.yml    # CI: checks + gen2 build + smoke test
├── .github/workflows/pages.yml # CI: deploy website/ to GitHub Pages
├── .github/workflows/iso.yml   # CI: build + upload sayanox-1.0.0.iso
├── Makefile                    # Build orchestrator
├── .gitignore                  # Build artifacts excluded
├── LICENSE                     # MIT
└── CONTRIBUTING.md
```

## Related Projects

- [Sayanox Language](https://github.com/sayan9168/sayanox) — The programming language powering this OS

## Author

**Sayan Mahata** (Sayan The Researcher)  
GitHub: [sayan9168](https://github.com/sayan9168)

---

Built with focus on systems thinking, language design, and long-term vision.
