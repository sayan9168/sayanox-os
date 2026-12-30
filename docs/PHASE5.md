# Phase 5 — Evolution: replace Debian components one at a time

Phase 5 (year 2+) gradually replaces Debian components with
Sayanox-native ones — **one at a time, each with a documented
rollback path**. The locked decisions do not change: Debian 13
base stays until a replacement is proven, packages stay `.deb`,
`ID_LIKE=debian` stays, and the LFS lab (`docs/LFS-LAB.md`) is a
learning sandbox that never ships.

## Replacement rules

1. One component per change; each lands as an opt-in Sayanox
   layer first (tool, service, or branding step).
2. Rollback path written down *before* the change (usually:
   "the Debian component was never removed").
3. The replacement must be written in Sayanox (`.sa`) for
   user-facing tools — zero Python/bash user-facing tools.
4. Kernel and package-manager backends change last, if ever:
   they are load-bearing for the `.deb` + `ID_LIKE=debian`
   decisions.

## Component matrix

| Component    | Debian today            | Sayanox replacement                       | Rollback |
|--------------|-------------------------|-------------------------------------------|----------|
| Init         | systemd                 | stays systemd; Sayanox ships native services (`sayanox-*.service`) | n/a — systemd retained |
| Shell        | bash                    | `sayanox-shell` REPL (Phase 5), `sx shell` | bash untouched; just stop using the Sayanox shell |
| Coreutils    | GNU coreutils           | sysadmin surface already native: `sx fetch/doctor`, `sxpkg`, `sx tui`; utility-by-utility later | coreutils untouched |
| Pkg manager  | dpkg/apt backend        | `sxpkg` frontend (Phase 4); dpkg backend locked by the `.deb` decision | `apt-get` always available |
| Kernel       | Debian `linux-image`    | `linux-image-sayanox` metapackage (Phase 4); own flavor only after community kernel discussion | Debian kernel via the metapackage |
| Installer    | Calamares               | stays Calamares (branding native)         | n/a |
| Display mgr  | SDDM                    | stays SDDM (theme native)                 | n/a |

## Phase 5 deliverables (this milestone)

- `sayanox-shell` — Sayanox REPL with native `cd`/`help`/`clear`
  builtins; other lines run through `/bin/sh` in the tracked
  directory. First command-dispatch layer of a native shell.
- LFS learning lab scaffold (`build/50-lfs-lab.sh`,
  `docs/LFS-LAB.md`, `make lfs-lab`) — plan/check only; the
  actual LFS build is manual, in a VM, per the current book.
- This document: the replacement matrix + rules above.

## Explicit non-goals

- No LFS-based shipping image.
- No removal of systemd, bash, or coreutils from the base.
- No new package format (dpkg/apt remain the backend).
- No own-kernel promises before the community discussion
  (hard constraint from the roadmap).
