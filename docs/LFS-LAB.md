# LFS Learning Lab (Phase 5)

A Linux From Scratch build, run **purely as a learning lab** on a
spare partition or VM. Per the locked decisions in
`docs/ROADMAP.md`, the shipping base stays **Debian 13 trixie**;
nothing from this lab feeds `build/00-debootstrap.sh` or the ISO.
Findings worth shipping come back as ordinary, reviewed features
(a `.sa` tool, a branding step, packaging) — never as lab artifacts.

Scaffold: `build/50-lfs-lab.sh check|plan` (host prerequisites +
stage plan). `make lfs-lab` runs the check.

## Rules

- Never on a production install. Use a VM or a spare disk image.
- Build as a non-root user (the LFS book requirement).
- Follow the **current LFS stable book**
  (https://www.linuxfromscratch.org/lfs/) at build time instead
  of copying versions from this document; record the exact book
  version and every package version in lab notes.
- Keep the lab root (`SAX_LFS_ROOT`, default `~/lfs-lab`) outside
  the Sayanox OS repository.

## Stages (summary — the book is the manual)

0. **Host preparation** — versions of gcc/g++/make/bash/coreutils
   within the book's ranges; `build/50-lfs-lab.sh check` verifies
   tool presence.
1. **Workspace** — create the lab root, set `LFS`, directories,
   permissions (`chmod -R a+rw`), the `lfs` user.
2. **Sources** — download the book's package list; verify SHA256
   sums from the book's md5sums file; keep downloads outside the
   build tree.
3. **Cross toolchain** — binutils pass 1, kernel headers, gcc
   pass 1, glibc, libstdc++, binutils pass 2, gcc pass 2.
4. **Temporary tools** — enter the chroot; re-build the base
   tools (m4, ncurses, bash, coreutils, ...) in book order.
5. **Second toolchain pass** — adjust toolchain specs, re-check
   sanitizer output.
6. **Minimal system** — build the rest in book order (man-pages,
   iana-etc, glibc, zlib, ..., procps-ng, util-linux, e2fsprogs).
7. **Configuration** — `/etc/passwd`, `hosts`, `fstab`, locale
   (`en_US.UTF-8` default, matching the shipping system's rule),
   log rotation, `systemd` only if following the systemd variant
   of the book.
8. **Boot setup (lab only)** — kernel from the book, GRUB config
   for the lab image/VM.
9. **Verification** — boot the lab system in its VM; run the
   book's final checks; write up notes.

## What "done" means for the lab

- The lab system boots in its VM and passes basic sanity checks
  (login, `uname`, a compiled hello-world).
- Lab notes list: book version, host, disk usage, wall time,
  deviations, and any ideas worth porting to Sayanox OS proper.
- Grade the porting ideas through the normal PR process; the lab
  tree itself is never committed.

## Explicit non-goals

- Shipping, packaging, or updating from the lab (`.deb` only;
  Debian base stays).
- Replacing Debian components *from* the lab (component
  replacement happens in-tree with rollback paths —
  see `docs/PHASE5.md`).
