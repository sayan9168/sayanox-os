# installer/ — Calamares installer (Phase 3)

Graphical installer for the live ISO, based on Calamares (Debian
package `calamares` from trixie). `build/10-branding.sh` installs
it into the live rootfs when `SAX_INSTALLER=calamares` (the
default for the Plasma live session; `SAX_INSTALLER=none` builds
an installer-less ISO).

## Contents

- `calamares/settings.conf` — module sequence (welcome → locale →
  keyboard → partition → users; then partition → mount → unpack →
  networkcfg → users → displaymanager → services; then finished).
- `calamares/branding/sayanox/` — branding component: `branding.desc`,
  `logo.svg`, `welcome.png` (the Sayanox wallpaper), `show.qml`
  slideshow.
- `calamares/modules/` — only the module configs that differ from
  Calamares defaults: `partition` (EFI dir), `users` (groups +
  password length), `unpackfs` (copy the live squashfs),
  `displaymanager` (SDDM). Everything else uses upstream defaults.
- `sayanox-installer.desktop` — live-session autostart entry.
  Calamares launches automatically only when booted from live
  media (the squashfs path `/run/live/medium/live/filesystem.squashfs`
  exists); on an installed system the entry is inert.

## Installation model

Calamares copies the live squashfs to the target as-is, so the
installed system inherits the Phase 1/2 identity: enabled
`sayanox-*` services, SDDM autologin for the live user (the new
user created during install gets no autologin — see
`calamares/modules/users.conf`), the disabled Sayanox APT source
and the `sayanox-*` tools.

- **UEFI**: partition module EPS at `/boot/efi`; GRUB is installed
  by Calamares' bootloader module.
- **LUKS**: root encryption is offered by the partition page when
  `cryptsetup` is present — `build/10-branding.sh` installs it
  with Calamares. Verify the encrypted layout on a host install.
- **Secure Boot**: the *installed* system's GRUB is Calamares' own
  (Debian-signed when the host packages are present); the *ISO's*
  signed boot chain is handled by `build/20-iso.sh`
  (`SAX_SECURE_BOOT=1`).

Host testing still pending: full install on a Debian 13 host +
QEMU install test (images, LUKS passphrase flow, reboot into the
installed system).
