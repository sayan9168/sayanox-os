# installer/calamares/ — Calamares configuration (Phase 3)

All Sayanox-specific Calamares configuration lives here and is
installed by `build/10-branding.sh` (step 8b) when
`SAX_INSTALLER=calamares`:

| Source in repo | Installed to |
|----------------|--------------|
| `settings.conf` | `/etc/calamares/settings.conf` |
| `branding/` | `/usr/share/calamares/branding/sayanox/` |
| `modules/*.conf` | `/etc/calamares/modules/` |

Only module configs that differ from Calamares defaults are
shipped; every other module uses its upstream default
(`/usr/lib/calamares/modules/<name>/<name>.conf`). No custom
Calamares modules (Python/job code) — the squashfs already
contains the enabled services, so no `services` or `packages`
module config is needed for 0.2.

Branding: `branding.desc` uses the "branding" welcome style
(`welcome.png` + product fields). Palette matches the Plymouth /
GRUB / SDDM themes (`#1E2A38` dark blue-gray background).

Hard constraints (from the roadmap):

- Calamares + Sayanox branding — done (this directory)
- LUKS encryption support — partition module offers it when
  `cryptsetup` is installed (live rootfs ships it)
- UEFI + Secure Boot using Debian's signed shim — ISO side in
  `build/20-iso.sh` (`SAX_SECURE_BOOT=1`); installed system via
  Calamares' bootloader module
