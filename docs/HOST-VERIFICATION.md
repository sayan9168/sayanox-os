# Host Verification — 1.0.0 release gate (Phase 6)

All six development phases (0–5) are code-complete and CI-green.
What remains before calling anything a release is verification
on a **real Debian 13 host + hardware**. This document is the
checklist; `build/60-verify.sh` (`make verify`) checks the host
prerequisites and runs the local validations.

Record results in the sign-off table at the end (one row-set per
attempt: date, tester, commit, ISO sha256).

## A. Host preparation

- Debian 13 (trixie) x86_64, ~10 GB free disk, network access.
- Tools: `mmdebstrap squashfs-tools xorriso grub-pc-bin
  grub-efi-amd64-bin qemu-system-x86` (+ `build-essential git`
  if you also build the gen2 compiler locally).
- `./build/60-verify.sh check` reports `[ok]` across the board
  (`[info]` lines for gen2 / Secure Boot chain are acceptable
  unless you plan those steps).

## B. Build the ISO

On the host, or let CI do it: the **Build ISO** workflow
(`.github/workflows/iso.yml`) builds gen2 + packages + the ISO
on a GitHub runner and uploads it as a workflow artifact (and
as a Release asset on `v*` tags / manual dispatch with
`publish_release`). Sections C–F still run locally/hardware.

First successful CI build: run 52737978947 (2026-12-30) produced
`sayanox-1.0.0.iso` (1,461,471,232 bytes, sha256-verified in the
workflow) and published it as the `v1.0.0` Release asset together
with `sayanox-1.0.0.iso.sha256`. The post-1.1 rebuild (run
52775319760) refreshed the Release assets (1,461,508,096 bytes)
including the `sx wiki/notes/calc` tools and passed the QEMU
direct-kernel boot smoke test. Automated boot coverage now lives
in `build/70-qemu-smoke.sh`, driven by the Build ISO workflow:
direct, safe-graphics and text-mode kernel boots, the BIOS and
UEFI GRUB firmware paths, and a Secure Boot ISO variant booted
under OVMF with enrolled keys. Installing that ISO (Calamares,
LUKS) and its on-hardware boot remain sections D–F.

```bash
make phase1            # bootstrap + branding + iso -> sayanox-1.0.0.iso (+ .sha256)
sha256sum -c sayanox-1.0.0.iso.sha256
```

- `make phase1` = `build/00-debootstrap.sh` (mmdebstrap trixie
  rootfs with kernel + live-boot), `build/10-branding.sh`
  (overlay, live user, Plasma/SDDM, Calamares step 8b, .deb
  install step 8 when `build/packages/*.deb` exist), then
  `build/20-iso.sh`.
- Optional .deb inclusion: `SAX_LANG_DIR=~/sayanox-lang make
  packages` first, so the ISO ships the Sayanox tools.
- Env-flagged variants run the scripts directly (sudo strips
  make's environment otherwise):
  `sudo SAX_BENGALI=1 ./build/10-branding.sh apply`,
  `sudo SAX_PROFILE=low ./build/10-branding.sh apply`,
  `sudo SAX_SECURE_BOOT=1 ./build/20-iso.sh iso`.

## C. QEMU boot tests

Automated in CI by `build/70-qemu-smoke.sh` (Build ISO workflow);
run the same script locally against a built ISO:

```bash
./build/70-qemu-smoke.sh bios       sayanox-1.0.0.iso qemu-logs
./build/70-qemu-smoke.sh uefi       sayanox-1.0.0.iso qemu-logs
./build/70-qemu-smoke.sh safe       sayanox-1.0.0.iso qemu-logs
./build/70-qemu-smoke.sh text       sayanox-1.0.0.iso qemu-logs
qemu-system-x86_64 -cdrom sayanox-1.0.0.iso -m 2048            # manual BIOS boot
# UEFI: use OVMF firmware (OVMF_CODE.fd / OVMF_VARS.fd) via your
# hypervisor UI or qemu -machine q35 with pflash drives.
```

- [ ] BIOS: GRUB menu (Sayanox theme) → Live entry boots →
  Plasma desktop (SDDM autologin as `sayanox`).
- [ ] UEFI: same via the firmware boot path.
- [ ] "safe graphics" entry boots (nomodeset).
- [ ] "text mode" entry boots to a login prompt (multi-user).

## D. Calamares install test

Boot the ISO, let the installer autostart (or launch
*Install Sayanox OS* from the desktop menu):

- [ ] Automatic partitioning install completes; reboot into the
  installed system (remove the ISO); new user logs in at SDDM
  (no autologin for the installed user); Plasma works.
- [ ] Manual partitioning install completes.
- [ ] **LUKS**: encrypted install (partition page checkbox) —
  passphrase prompt at boot unlocks root; `lsblk` shows the
  crypt device; system boots normally after unlock.
- [ ] Installed system: `sx doctor` shows no [FAIL];
  `sx fetch` shows Sayanox OS 1.0.0.

## E. Secure Boot verification

Prerequisites on the build host: `shim-signed`,
`grub-efi-amd64-signed`, `mtools` (see `./build/60-verify.sh
check` output). Build:

```bash
sudo SAX_SECURE_BOOT=1 ./build/20-iso.sh iso
```

- [ ] ISO boots on hardware/VM with Secure Boot **enabled**
  (signed shim chain; no unsigned-GRUB security violation).
- [ ] `sbverify --list` on the ISO's BOOTX64.EFI shows the
  Microsoft signature when available; `mokutil --sb-state`
  inside the live system reports SecureBoot enabled.

## F. Installed-system smoke test

On the installed system from step D:

- [ ] `sx fetch`, `sx doctor`, `sx tui` (then `q`), `sx dev status`
- [ ] `sx dict water` and a Bengali-script lookup
- [ ] `sx about` opens the About window (qmlscene6 present)
- [ ] `sx shell`: `pwd`, `cd /tmp`, `pwd`, `exit`
- [ ] `sxpkg list` shows the installed Sayanox packages
- [ ] Bengali variant (optional): rebuild branding with
  `SAX_BENGALI=1`, check `fcitx5` input method + `espeak-ng -v bn`
- [ ] Low-spec variant (optional): `SAX_PROFILE=low` branding →
  text-mode boot, no Plasma services spinning

## G. APT repository publish (maintainer)

Needs a domain and the maintainer GPG key
(`packages/keyring/README.md`):

- [ ] `deb.sayanox.org` DNS + TLS in place
- [ ] `SAX_GPG_KEYID=<id> ./build/40-repo.sh publish`
- [ ] `sayanox-archive-keyring` .deb built and published;
  overlay `sayanox.sources` flipped `Enabled: yes` in lockstep
- [ ] Fresh install: `apt update` + `sxpkg install sayanox-fetch`
  work against the published repo

## H. Website + DistroWatch

- [ ] Repo Settings → Pages → Source: GitHub Actions (the
      `pages.yml` workflow deploys `website/`)
- [ ] Screenshots from steps C/D/F for the listing
- [ ] Submit with `docs/DISTROWATCH.md` (checklist included)

## Sign-off

| Attempt | Date | Tester | Commit | ISO sha256 (short) | B | C | D | E | F | G | H |
|---------|------|--------|--------|--------------------|---|---|---|---|---|---|---|
| 1 | | | | | | | | | | | |

Release rule: all of B–F pass on the tagged commit before
`sayanox-1.0.0` is announced; G/H may follow immediately after.
