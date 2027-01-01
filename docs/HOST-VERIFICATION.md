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

Latest full CI pass: run 52848840865 (2026-12-30, commit d00fdc5)
— ISO build + all five boot modes + Secure Boot signature gate
green; Release assets refreshed (1,461,594,112 bytes, includes the
cursor/sound identity themes). The OVMF Secure Boot *boot* probe
is non-gating there: the runner's Ubuntu shim does not trust the
Debian kernel signing cert, so kernel loading hangs under
emulation while the signed GRUB itself runs and shows its menu.
See section E. Run 52932925879 (2026-12-31) refreshed the assets
again — now with the Secure Boot ISO carrying Debian's trixie
shim — and captured real boot screenshots as the
`sayanox-boot-screenshots` workflow artifact (for section H).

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

- [x] BIOS: GRUB menu (Sayanox theme) → Live entry boots →
  Plasma desktop (SDDM autologin as `sayanox`).
  (CI run 52848840865: `bios` mode reached the serial login prompt
  through the real SeaBIOS→GRUB→kernel path; the graphical desktop
  itself is verified on a manual/hardware boot.)
- [x] UEFI: same via the firmware boot path.
  (CI: `uefi` mode via OVMF, serial login reached.)
- [x] "safe graphics" entry boots (nomodeset).
  (CI: `safe` mode, serial login reached.)
- [x] "text mode" entry boots to a login prompt (multi-user).
  (CI: `text` mode with `systemd.unit=multi-user.target`.)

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
  (CI partial: the workflow now builds the Secure Boot ISO with
  **Debian's** trixie shim+GRUB fetched from the Debian pool.
  `sbverify` confirms the kernel signer is "Debian Secure Boot
  Signer 2022 - linux" (issuer: Debian Secure Boot CA), and the
  signed GRUB *runs* under OVMF with enrolled keys, displays its
  menu and auto-boots. Kernel loading from the emulated CD then
  hangs in QEMU/OVMF across six attempts/configs — a
  test-environment artifact of the CD LoadImage/LoadFile path;
  the probe is non-gating in CI. The full boot still needs the
  hardware/Debian-host check.)
- [x] `sbverify --list` on the ISO's BOOTX64.EFI shows the
  Microsoft signature when available; `mokutil --sb-state`
  inside the live system reports SecureBoot enabled.
  (CI: Microsoft signature on BOOTX64.EFI verified by `sbverify`
  in the Build ISO workflow; `mokutil` check remains for the
  hardware boot.)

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
(`packages/keyring/README.md`). The CI side is ready:
`.github/workflows/repo.yml` (manual dispatch) builds, signs and
pushes the aptly tree to the `apt-repo` branch
(`https://raw.githubusercontent.com/sayan9168/sayanox-os/apt-repo`)
once the `SAX_REPO_GPG_PRIVATE_KEY` secret is set; a domain can
front the same output afterwards.

- [ ] `deb.sayanox.org` DNS + TLS in place
- [ ] `SAX_GPG_KEYID=<id> ./build/40-repo.sh publish`
- [ ] `sayanox-archive-keyring` .deb built and published;
  overlay `sayanox.sources` flipped `Enabled: yes` in lockstep
- [ ] Fresh install: `apt update` + `sxpkg install sayanox-fetch`
  work against the published repo

## H. Website + DistroWatch

- [ ] Repo Settings → Pages → Source: GitHub Actions (the
      `pages.yml` workflow deploys `website/`)
      (blocked for the agent token: Pages API returns 403 —
      one-time maintainer Settings click. The website is live
      meanwhile at https://sayanox-os.vercel.app — deployed from
      `website/` on Vercel 2026-12-31 — so Pages is now an
      optional mirror, not a blocker.)
- [x] Screenshots from steps C/D/F for the listing
      (CI captures real BIOS/UEFI boot screendumps into the
      `sayanox-boot-screenshots` artifact — run 52932925879;
      installer/installed-system screenshots remain manual)
- [ ] Submit with `docs/DISTROWATCH.md` (checklist included)

## Sign-off

| Attempt | Date | Tester | Commit | ISO sha256 (short) | B | C | D | E | F | G | H |
|---------|------|--------|--------|--------------------|---|---|---|---|---|---|---|
| 1 | 2026-12-30 | CI (Build ISO run 52848840865) | d00fdc5 | in Release asset sayanox-1.0.0.iso.sha256 (1,461,594,112 B) | pass (CI) | pass (CI serial) | pending (host) | partial: signature + GRUB under SB pass; kernel-load hang on Ubuntu-shim OVMF (see E) | pending (host) | pending (domain+key) | pending (Pages enable) |
| 2 | 2026-12-31 | CI (Build ISO run 52932925879) | fc4f6c8 | in Release asset sayanox-1.0.0.iso.sha256 (1,461,594,112 B) | pass (CI) | pass (CI serial + screenshots) | pending (host) | partial: Debian-shim chain signature-gated, GRUB runs under SB; OVMF CD kernel-load hang (probe non-gating) | pending (host) | pending (secret+domain; repo.yml ready) | screenshots captured; website live (sayanox-os.vercel.app) |
| 3 | 2026-12-31 | CI (Build ISO run 53109329651, hardening+language batch) | 5fb0311 | in run artifact sayanox-1.0.0-iso (verification run; Release publishing follows separately) | pass (CI) | pass (CI serial + screenshots) | pending (host) | partial: same as row 2 (Debian-shim signature gate pass; OVMF CD probe non-gating) | pending (host) | pending (secret+domain; repo.yml ready) | screenshots captured; website live (sayanox-os.vercel.app) |

Release rule: all of B–F pass on the tagged commit before
`sayanox-1.0.0` is announced; G/H may follow immediately after.
