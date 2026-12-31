# DistroWatch submission draft (Phase 3)

Text prepared for a new-distribution submission to DistroWatch.
Submission is a **host step**: it needs (1) the built
`sayanox-1.0.0.iso`, (2) screenshots of the live/installer/desktop,
and (3) should be filed only once the 1.0.0 milestone ISO exists.
Delete this header before submitting.

---

## Submission fields

- **Name:** Sayanox OS
- **Version:** 1.0.0
- **OS Type:** Linux
- **Based on:** Debian (trixie)
- **Origin:** India
- **Architecture:** x86_64
- **Desktop:** KDE Plasma 6
- **Category:** Desktop
- **Status:** Active
- **Unsupported architectures:** arm64 (later)

## Short description

Sayanox OS is a Linux-based operating system built on Debian 13
"trixie" with KDE Plasma 6, where the Sayanox programming
language is a first-class citizen: the system tools (`sx fetch`,
`sx doctor`, `sx install`, `sx backup`, ...) are written in
Sayanox (.sa) and compiled with the self-hosted gen2 compiler.
It uses only .deb packages, keeps `ID_LIKE=debian`, and never
forks Debian's repositories. The Calamares installer offers UEFI,
LUKS encryption and optional Secure Boot. Default boot locale is
en_US.UTF-8; Bengali support is an optional add-on.

## Details

- **Initial release:** 2026
- **Home page:** https://github.com/sayan9168/sayanox-os
- **Source repository:** https://github.com/sayan9168/sayanox-os (OS),
  https://github.com/sayan9168/sayanox (language/compiler)
- **Latest release:** 1.0.0 (milestone; ISO produced by
  `make phase1` on a Debian 13 host)
- **License:** MIT
- **Maintainer:** Sayan Mahata (sayan9168)
- **Package format:** .deb (Debian package manager)
- **Installer:** Calamares (live ISO, squashfs copy; SDDM autologin
  in live session)
- **Boot:** GRUB (BIOS + UEFI; Secure Boot chain available via the
  signed Debian shim when built with `SAX_SECURE_BOOT=1`)

## Checklist before submitting

- [ ] Build `sayanox-1.0.0.iso` on a Debian 13 host (`make phase1`)
- [ ] Boot test in QEMU (live session reaches Plasma)
- [ ] Installer test (Calamares install → reboot into installed system)
- [ ] Screenshots: live desktop, installer welcome, `sx doctor`
- [x] Website live: https://sayanox-os.vercel.app (deployed from
      `website/` on Vercel, 2026-12-31; GitHub Pages mirror optional)
- [ ] Submit at https://distrowatch.com/newdistro.php
