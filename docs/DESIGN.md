# Sayanox OS — Design Document

This document captures the design decisions and build philosophy for Sayanox OS.
It complements `docs/ARCHITECTURE.md` (high-level layers) and `docs/ROADMAP.md` (phase plan).

## 1. Goals

- **Language-first userspace**: Sayanox (`.sa`) is the primary language for system tools and services.
- **Debian-compatible base**: Debian 13 "trixie" minbase via mmdebstrap — glibc, FHS, apt/dpkg as the reproducible foundation.
- **x86_64 first**: arm64 considered later, never shipped simultaneously.
- **`.deb` only**: sxpkg consumes Debian repositories; no new package format.
- **`ID_LIKE=debian` mandatory**: third-party `.deb` repositories keep working.
- **No Debian trademarks**: "Sayanox OS" is its own identity; never implies Debian endorsement.

## 2. Non-Goals (Phase 0–1)

- No from-scratch kernel — Linux is the kernel.
- No Python/bash user-facing tools — every `sayanox-*` tool is written in `.sa`.
- No fork of Debian's repositories; upstream archives stay intact.
- No own-kernel Firefox promises before community discussion.

## 3. Build Pipeline

```
rootfs/                 Phase 0 — mmdebstrap trixie minbase (build/00-debootstrap.sh)
overlay/                Files copied on top of rootfs (branding, config, services)
branding/               Wallpaper, themes, visual identity
build/00-debootstrap.sh Phase 0 — rootfs + QEMU image
build/10-branding.sh    Phase 1 — locales, plymouth, GRUB theme, SDDM, fonts
build/20-iso.sh         Phase 1 — squashfs + GRUB → sayanox-0.0.1.iso (+ .sha256)
build/check.py          Repository validation used by `make check` and CI
sayanox/man/sx.8        sx(8) man page source (`make manpages` → overlay sx.8.gz)
Makefile                Build orchestrator (phase1, bootstrap, branding, iso, image, manpages, check, clean)
.github/workflows/ci.yml CI — make check + Bengali-free text check
```

Each `build/*.sh` script takes a single subcommand and requires a Debian 13 host with root/sudo. They are build definitions, not sandbox-executable.

## 4. Overlay Model

`overlay/` mirrors the target rootfs. `build/00-debootstrap.sh` copies `overlay/` onto the minbase rootfs after bootstrap. Phase 1 branding (os-release, issue, hostname, locale, plymouth, GRUB theme, SDDM) is delivered entirely through overlay files so the rootfs stays reproducible.

## 5. Localization

- `en_US.UTF-8` — system default (`LANG`); everything in English at boot
- `bn_IN.UTF-8` — available but not default (Bangla kept only as an optional locale)
- Font: `fonts-lohit-beng-bengali` (installed, not forced)

## 6. Boot & Branding

- GRUB theme: `boot/grub/themes/sayanox/` (theme.txt + wallpaper.png)
- Plymouth theme: `usr/share/plymouth/themes/sayanox/`
- SDDM theme config: `etc/sddm.conf.d/sayanox.conf`; theme at `usr/share/sddm/themes/sayanox/`
- Live user `sayanox` (password `sayanox`, SDDM autologin with the detected Plasma session; created by build/10-branding.sh)
- KDE Plasma 6 global theme: Phase 2 (Phase 1 installs the stock Plasma session)
- MOTD: `etc/motd` — English welcome message at login
- Issue: `etc/issue` / `etc/issue.net` — pre-login banner

## 7. Systemd Services

All Sayanox services are systemd units installed under `usr/lib/systemd/system/`:

- `sayanox.target` — aliases `multi-user.target`
- `sayanox-fetch.service` — oneshot, runs `/usr/bin/sayanox-fetch`
- `sayanox-update.service` — oneshot, runs `/usr/bin/sayanox-update`
- `sayanox-doctor.service` — oneshot, runs `/usr/bin/sayanox-doctor`
- `sayanox-welcome.service` — oneshot, first-boot only (guarded by `/run/sayanox/first-boot`)

## 8. APT Repository (Phase 2)

`packages/repo/` — placeholder for `deb.sayanox.org` (aptly + gpg).
Only `.deb` packages; never forks Debian repos.


## 9. Toolchain, Packaging and Repository (Phase 2)

- **Compiler lane**: the `sayanox-*` tools are compiled with the **gen2** lane of `sayan9168/sayanox` (`selfhost/gen2`: .sa -> C -> `cc`). Only gen2 provides the full builtin set the tools need (`run_command`, `exit`, `numstr`, `getenv`, `path_kind`, `spawn`, ...); the checked-in native anchor implements core builtins only and cannot drive apt/tar.
- **Stdlib**: `sayanox/stdlib/*.sa` (`text`, `proc`, `sysinfo`) is spliced into each tool with textual `use` under explicit `tx_`/`pr_`/`si_` prefixes, and shipped by the `sayanox-stdlib` package to `/usr/lib/sayanox/stdlib`.
- **Packages**: `build/30-packages.sh` builds one .deb per tool (`/usr/bin/<tool>` binary + `/usr/lib/sayanox/tools/<tool>.sa` source + man page), plus `sayanox-sx` (the dispatcher, depends on all tools) and `sayanox-stdlib`. The `.deb`-only and `ID_LIKE=debian` constraints are unchanged.
- **APT repository**: `build/40-repo.sh` + `packages/repo/aptly.conf` publish `deb.sayanox.org` (aptly + gpg). The overlay ships the sources entry disabled until publishing; the `sayanox-archive-keyring` package installs the signing key (see `packages/keyring/README.md` — key generation is a maintainer secret step).
- **Editors**: VS Code TextMate grammar vendored from `sayan9168/sayanox` (`grammars/`) plus a Vim syntax file (`editors/`); the `.sa` MIME type already shipped in Phase 1.
- **Plasma identity**: colorscheme (`Sayanox.colors`), wallpaper package and icon theme in the overlay (palette matches Plymouth/GRUB/SDDM). Cursor theme (`SayanoxCursors`, Xcursor images in `overlay/usr/share/icons/sayanox-cursors/`) and sound theme (`sayanox`, freedesktop WAV cues in `overlay/usr/share/sounds/sayanox/`) ship in the overlay and are seeded for new users via `/etc/skel` (`kcminputrc`/`kdeglobals`); the live user gets the same defaults from `build/10-branding.sh`.

## 10. Installer, Secure Boot and Developer Toggle (Phase 3)

- **Installer**: Calamares branding + settings in `installer/calamares/` (`branding/sayanox`, module configs for partition/users/unpackfs/displaymanager), installed into the live rootfs by `build/10-branding.sh` when `SAX_INSTALLER=calamares` (default for the Plasma live session; `SAX_INSTALLER=none` builds an installer-less ISO). The live desktop autostarts Calamares only when booted from live media. Installation copies the live squashfs (`/run/live/medium/live/filesystem.squashfs`); the enabled `sayanox-*` services and SDDM autologin carry over to the installed system.
- **LUKS**: root encryption is offered by the Calamares partition module; the live rootfs ships `cryptsetup` for it. Layout/passphrase flow must be verified on a host install.
- **UEFI + Secure Boot**: `build/20-iso.sh` embeds the host's unsigned GRUB EFI image via `grub-mkrescue` by default. With `SAX_SECURE_BOOT=1` on a host that has Debian's signed chain (`shim-signed` + `grub-efi-amd64-signed`, Microsoft-signed via Debian), the ISO instead carries `EFI/BOOT/BOOTX64.EFI` (shim) + signed GRUB + `grub.cfg` for the signed boot path. Secure Boot verification on real hardware is a host step.
- **Developer toggle**: `sx dev on|off|status` (`sayanox-dev`) installs/removes `build-essential` + `git` via apt-get — the host tools needed to build the Sayanox compiler itself.
- **Website**: static site in `website/` deployed to GitHub Pages by `.github/workflows/pages.yml` (enable Pages in repo settings; custom domain `sayanox.org` is a DNS step). DistroWatch submission text prepared in `docs/DISTROWATCH.md` (submission needs host screenshots + the built ISO).

## 11. Differentiation (Phase 4)

- **sxpkg**: package manager frontend (`sayanox-sxpkg`, `/usr/bin/sxpkg`, also `sx pkg`) over apt-cache/apt-get/dpkg-query. Still .deb only; validates package names before they reach the shell.
- **Kernel metapackage**: `linux-image-sayanox` depends on Debian's `linux-image-amd64` + `linux-headers-amd64`. The kernel binary stays Debian's (no-fork constraint); a Sayanox-built kernel flavor is Phase 5.
- **TUI**: `sayanox-tui` (`sx tui`) — interactive line console over the sysinfo stdlib and the other tools; EOF-safe for pipes.
- **First GUI app**: `sayanox-about` (`sx about`) generates a Qt 6 QML window from sysinfo data and runs it via qmlscene6/qmlscene. No FFI bindings yet — GUI = spawn-based QML embedding; native bindings are future work.
- **Bengali-first features** (still optional; default locale stays en_US.UTF-8): offline dictionary `sx dict` with data at `/usr/share/sayanox/dict/bn-en.txt` (CI Bengali scan exempts that one data directory — content, not boot/UI text); IME/TTS via `SAX_BENGALI=1` in branding (fcitx5-bengali + espeak-ng + bn_IN.UTF-8 locale); `sx doctor` gains two warning-only Bengali checks. Offline Wikipedia deferred (needs a content pipeline).
- **Low-spec profile**: `SAX_PROFILE=low` makes branding default to text mode (no desktop, no installer) unless SAX_DESKTOP/SAX_INSTALLER are set explicitly.
- **Versioning**: OS and packages move to 1.0.0 at this milestone (the alpha package versioning ends).

## 12. Evolution (Phase 5)

- **LFS lab**: `docs/LFS-LAB.md` + `build/50-lfs-lab.sh` (`check`/`plan`, `make lfs-lab`) — a learning sandbox in a VM following the current LFS book. Explicitly **not** a shipping base; nothing from the lab enters the ISO pipeline. Port-worthy findings return as ordinary reviewed features.
- **Component replacement**: one at a time, opt-in first, rollback path documented before the change (`docs/PHASE5.md` matrix: init/shell/coreutils/pkgmgr/kernel). systemd, bash and coreutils stay in the base; the kernel stays Debian's behind the `linux-image-sayanox` metapackage.
- **Sayanox shell**: `sayanox-shell` (`sx shell`) is the first native shell layer — a `.sa` REPL with native `cd`/`help`/`clear`/`exit` builtins that runs other lines through `/bin/sh` in the tracked directory. Rollback: bash was never removed.
- **Versioning**: Phase 5 stays on the 1.0.0 line (no bump; exploration on top of the 1.0 milestone).
- **Post-1.0 features**: shell gains `history` and session `export` builtins; the TUI gains a `dict` entry (word prompt; a nested shell was tried and dropped -- buffered stdin cannot be shared with a child REPL under a pipe); doctor gains Calamares-presence and EFI-interface checks (both warning-only); `sxpkg search` caps output at 100 lines; stdlib argument validation now accepts UTF-8 bytes (≥128), so Bengali words pass the `sx` dispatcher instead of being rejected as invalid — ASCII shell metacharacters stay rejected.

## 13. Versioning

- `sayanox-0.0.1` — Phase 0/1 development bootable (rootfs + ISO)
- `sayanox-0.1-alpha` — Phase 2 milestone (Sayanox toolchain in `.sa`, own APT repo)
- `sayanox-0.2` — Phase 3 (Calamares, UEFI + Secure Boot)
- `sayanox-1.0` — Phase 4 (sxpkg, `.sa` GUI app, Bengali-first features)

## 14. Release verification (Phase 6)

Phases 0–5 are code-complete; the 1.0.0 release is gated on host
verification. `build/60-verify.sh` (`make verify`) checks host
prerequisites (Debian 13, ISO/QEMU tooling, gen2, Secure Boot
chain) and runs the local validations (`make check`, package
check). The manual gate — ISO build, QEMU BIOS/UEFI boot,
Calamares install incl. LUKS, Secure Boot on hardware, and the
installed-system smoke test — is checklist `docs/HOST-VERIFICATION.md`
with a per-attempt sign-off table. Release rule: sections B–F
pass on the tagged commit before announcing `sayanox-1.0.0`;
repo publishing (domain + maintainer GPG key) and the
DistroWatch submission follow immediately after.

## 15. Constraints (hard, from roadmap)

- Do not fork Debian repos.
- Do not ship x86_64 and arm64 together.
- No own-kernel Firefox promises pre-discussion.
- Every `sayanox-*` user-facing tool in `.sa`, zero Python/bash.
