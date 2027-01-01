#!/usr/bin/env bash
#
# build/20-iso.sh — Sayanox OS Phase 1
# squashfs + GRUB -> sayanox-1.0.0.iso (live ISO, bootable, + .sha256)
#
# Requirements (build host): root/sudo, mksquashfs, grub-mkrescue, xorriso
#   grub-efi-amd64-bin on the host makes grub-mkrescue also embed a
#   UEFI boot image (unsigned; Secure Boot support is Phase 3).
#   The rootfs must already contain a kernel + live-boot
#   (build/10-branding.sh installs linux-image-amd64 + live-boot).
#
# Usage:
#   sudo ./build/20-iso.sh iso      # build sayanox-1.0.0.iso (+ .sha256)
#   sudo ./build/20-iso.sh check    # check tools
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOTFS_DIR="${SAX_ROOTFS:-$REPO_ROOT/rootfs}"
ISO_DIR="$REPO_ROOT/image"
ISO_FILE="${SAX_ISO:-$REPO_ROOT/sayanox-1.0.0.iso}"
SHA_FILE="${ISO_FILE}.sha256"
OVERLAY_DIR="$REPO_ROOT/overlay"
BRANDING_DIR="$REPO_ROOT/branding"

LIVE_USER="${SAX_LIVE_USER:-sayanox}"

step() { echo "==> $*"; }
err()  { echo "!! $*" >&2; }

require_root() {
  [ "$(id -u)" -eq 0 ] || { err "This step requires root (run with sudo)"; return 1; }
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || { err "Required command not found: $1"; return 1; }
}

# Print the newest (sort -V) file matching <dir>/<pattern>, or nothing.
# $2 is intentionally unquoted so the glob expands.
pick_latest_in() {
  { ls -1 "$1"/$2 2>/dev/null || true; } | sort -V | tail -n 1
}

cmd_check() {
  echo "==> Sayanox OS Phase 1 (ISO) environment check"
  local missing=0
  for c in mksquashfs grub-mkrescue xorriso; do
    if command -v "$c" >/dev/null 2>&1; then echo "   [ok] $c"; else echo "   [miss] $c"; missing=1; fi
  done
  if [ -d /usr/lib/grub/x86_64-efi ]; then
    echo "   [ok] grub EFI modules on host (UEFI boot image will be embedded)"
  else
    echo "   [warn] no /usr/lib/grub/x86_64-efi - BIOS boot only (install grub-efi-amd64-bin on the host for UEFI)"
  fi
  echo "   rootfs: $ROOTFS_DIR"
  if [ "$missing" -ne 0 ]; then return 1; fi
  echo "==> All tools present"
}

cmd_iso() {
  require_root

  if [ ! -d "$ROOTFS_DIR" ] || [ -z "$(ls -A "$ROOTFS_DIR")" ]; then
    err "Rootfs missing/empty — run build/00-debootstrap.sh bootstrap first"
    return 1
  fi
  require_cmd mksquashfs
  require_cmd grub-mkrescue
  require_cmd xorriso

  # Fail fast: the live system needs a kernel + initrd in the rootfs.
  step "1. Locate kernel + initrd in rootfs/boot"
  local VMLINUZ INITRD
  VMLINUZ="$(pick_latest_in "$ROOTFS_DIR/boot" "vmlinuz-*")"
  INITRD="$(pick_latest_in "$ROOTFS_DIR/boot" "initrd.img-*")"
  if [ -z "$VMLINUZ" ] || [ -z "$INITRD" ]; then
    err "Kernel/initrd not found (rootfs/boot/) — run build/10-branding.sh apply (installs linux-image-amd64) first"
    return 1
  fi
  step "   kernel: $(basename "$VMLINUZ")  initrd: $(basename "$INITRD")"

  step "2. Prepare temporary ISO directory ($ISO_DIR)"
  if [ -z "$ISO_DIR" ] || [ "$ISO_DIR" = "/" ]; then
    err "Refusing to rm -rf unsafe ISO_DIR: '$ISO_DIR'"
    return 1
  fi
  rm -rf "$ISO_DIR"
  mkdir -p "$ISO_DIR/live" "$ISO_DIR/boot/grub/themes/sayanox"

  step "3. Build squashfs from rootfs ($ISO_DIR/live/filesystem.squashfs)"
  # Exclude live runtime/API directories' contents; keep the
  # (empty) mountpoint directories themselves.
  mksquashfs "$ROOTFS_DIR" "$ISO_DIR/live/filesystem.squashfs" -comp xz -wildcards \
    -e "proc/*" -e "sys/*" -e "dev/*" -e "run/*" -e "tmp/*"
  if [ ! -s "$ISO_DIR/live/filesystem.squashfs" ]; then
    err "squashfs build produced an empty file"
    return 1
  fi

  step "4. Copy kernel + initrd (rootfs/boot -> iso/live)"
  cp "$VMLINUZ" "$ISO_DIR/live/vmlinuz"
  cp "$INITRD" "$ISO_DIR/live/initrd.img"

  step "5. GRUB theme on the ISO itself (boot/grub/themes/sayanox)"
  cp -a "$OVERLAY_DIR/boot/grub/themes/sayanox/theme.txt" "$ISO_DIR/boot/grub/themes/sayanox/theme.txt"
  local wallpaper=""
  for cand in \
    "$ROOTFS_DIR/boot/grub/themes/sayanox/wallpaper.png" \
    "$OVERLAY_DIR/boot/grub/themes/sayanox/wallpaper.png" \
    "$BRANDING_DIR/sayanox-wallpaper.png"; do
    if [ -f "$cand" ]; then wallpaper="$cand"; break; fi
  done
  if [ -n "$wallpaper" ]; then
    cp -a "$wallpaper" "$ISO_DIR/boot/grub/themes/sayanox/wallpaper.png"
  else
    err "No GRUB wallpaper found (rootfs, overlay, branding/) — ISO theme will be text-only"
  fi

  step "6. GRUB configuration (iso/boot/grub/grub.cfg)"
  cat > "$ISO_DIR/boot/grub/grub.cfg" <<EOF
set default=0
set timeout=5
insmod gfxterm
insmod png
insmod jpeg
set theme=(\$root)/boot/grub/themes/sayanox/theme.txt
export theme

menuentry "Sayanox OS (Live)" {
  set gfxpayload=keep
  linux   /live/vmlinuz boot=live components username=$LIVE_USER hostname=sayanox slab_nomerge page_alloc.shuffle=1 quiet splash console=tty0 console=ttyS0,115200n8
  initrd  /live/initrd.img
}

menuentry "Sayanox OS (Live, safe graphics)" {
  linux   /live/vmlinuz boot=live components username=$LIVE_USER hostname=sayanox slab_nomerge page_alloc.shuffle=1 nomodeset console=tty0 console=ttyS0,115200n8
  initrd  /live/initrd.img
}

menuentry "Sayanox OS (Live, text mode)" {
  linux   /live/vmlinuz boot=live components username=$LIVE_USER hostname=sayanox slab_nomerge page_alloc.shuffle=1 systemd.unit=multi-user.target console=tty0 console=ttyS0,115200n8
  initrd  /live/initrd.img
}
EOF

  step "7. Build ISO with GRUB + xorriso ($ISO_FILE)"
  grub-mkrescue -o "$ISO_FILE" "$ISO_DIR"
  if [ -d /usr/lib/grub/x86_64-efi ]; then
    step "   host has grub EFI modules - UEFI boot image embedded (unsigned GRUB)"
  else
    step "   BIOS boot only - install grub-efi-amd64-bin on the host and rebuild for UEFI"
  fi

  # --- Phase 3: Secure Boot chain (opt-in, Debian-signed host packages) ---
  # SAX_SECURE_BOOT=1 rebuilds the ISO so its EFI boot image is a FAT
  # image carrying Debian's Microsoft-signed shim + signed GRUB
  # (host packages: shim-signed + grub-efi-amd64-signed + mtools).
  # grub-mkrescue (step 7) embeds an *unsigned* EFI image, so this
  # replaces it: extract grub-mkrescue's BIOS eltorito.img, build a
  # signed FAT image with mtools, and rebuild the ISO with xorriso
  # directly (BIOS El Torito + EFI alternative boot, hybrid GPT).
  # Any failure aborts the build (set -e) — never silently ship the
  # unsigned ISO as if it were Secure Boot capable.
  if [ "${SAX_SECURE_BOOT:-0}" = "1" ]; then
    # Paths overridable via SAX_SHIM_EFI / SAX_SGRUB_EFI (CI uses
    # Debian's signed chain even on an Ubuntu runner, whose shim
    # does not trust the Debian kernel signing cert).
    SHIM="${SAX_SHIM_EFI:-/usr/lib/shim/shimx64.efi.signed}"
    SGRUB="${SAX_SGRUB_EFI:-/usr/lib/grub/x86_64-efi-signed/grubx64.efi.signed}"
    if [ ! -f "$SHIM" ] || [ ! -f "$SGRUB" ]; then
      err "SAX_SECURE_BOOT=1 needs shim-signed + grub-efi-amd64-signed on the build host"
      return 1
    fi
    require_cmd mformat
    require_cmd mmd
    require_cmd mcopy

    step "7b. Secure Boot EFI chain (Debian signed shim + GRUB)"

    # 1. Extract the BIOS boot image grub-mkrescue embedded.
    mkdir -p "$ISO_DIR/boot/grub/i386-pc"
    xorriso -osirrox on -indev "$ISO_FILE" \
      -extract /boot/grub/i386-pc/eltorito.img \
      "$ISO_DIR/boot/grub/i386-pc/eltorito.img" >/dev/null

    # 2. FAT image: shim as BOOTX64.EFI (firmware entry), signed GRUB,
    #    and a grub.cfg that finds the ISO9660 filesystem by its
    #    kernel file, then chains to the real config on the ISO.
    EFI_IMG="$ISO_DIR/efi.img"
    dd if=/dev/zero of="$EFI_IMG" bs=512 count=20480 status=none
    mformat -i "$EFI_IMG" ::
    mmd -i "$EFI_IMG" ::/EFI
    mmd -i "$EFI_IMG" ::/EFI/BOOT
    mcopy -i "$EFI_IMG" "$SHIM" ::/EFI/BOOT/BOOTX64.EFI
    mcopy -i "$EFI_IMG" "$SGRUB" ::/EFI/BOOT/grubx64.efi
    # Self-contained config for the signed GRUB: chaining into the
    # main grub.cfg would run its insmod/theme lines, which the
    # Secure Boot lockdown refuses (unsigned modules) and drops to
    # an interactive grub> prompt (seen in CI run 52799245880).
    # The signed core image has linux/initrd/search built in, so
    # define the menuentries here directly.
    cat > "$ISO_DIR/efi-boot-grub.cfg" <<EOF
serial --unit=0 --speed=115200
terminal_input serial console
terminal_output serial console
set default=0
set timeout=5
search --no-floppy --file /live/vmlinuz --set=root

menuentry "Sayanox OS (Live)" {
  linuxefi   (\$root)/live/vmlinuz boot=live components username=$LIVE_USER hostname=sayanox slab_nomerge page_alloc.shuffle=1 quiet splash console=tty0 console=ttyS0,115200n8
  initrd     (\$root)/live/initrd.img
}

menuentry "Sayanox OS (Live, safe graphics)" {
  linuxefi   (\$root)/live/vmlinuz boot=live components username=$LIVE_USER hostname=sayanox slab_nomerge page_alloc.shuffle=1 nomodeset console=tty0 console=ttyS0,115200n8
  initrd     (\$root)/live/initrd.img
}

menuentry "Sayanox OS (Live, text mode)" {
  linuxefi   (\$root)/live/vmlinuz boot=live components username=$LIVE_USER hostname=sayanox slab_nomerge page_alloc.shuffle=1 systemd.unit=multi-user.target console=tty0 console=ttyS0,115200n8
  initrd     (\$root)/live/initrd.img
}
EOF
    mcopy -i "$EFI_IMG" "$ISO_DIR/efi-boot-grub.cfg" ::/EFI/BOOT/grub.cfg
    # Also place the EFI tree in the ISO9660 filesystem itself: the
    # signed GRUB looks for grub.cfg under its prefix on the CD
    # (/EFI/BOOT/grub.cfg), not inside efi.img -- without it GRUB
    # drops to an interactive prompt (CI runs 52799245880 /
    # 52809903629; xorriso warns "no directory /EFI/BOOT").
    mkdir -p "$ISO_DIR/EFI/BOOT"
    cp "$SHIM" "$ISO_DIR/EFI/BOOT/BOOTX64.EFI"
    cp "$SGRUB" "$ISO_DIR/EFI/BOOT/grubx64.efi"
    cp "$ISO_DIR/efi-boot-grub.cfg" "$ISO_DIR/EFI/BOOT/grub.cfg"
    rm -f "$ISO_DIR/efi-boot-grub.cfg"

    # 3. Rebuild the ISO: BIOS El Torito + signed EFI alternative boot.
    xorriso -as mkisofs -o "$ISO_FILE" \
      -iso-level 3 -R -J -V "Sayanox OS" \
      -b boot/grub/i386-pc/eltorito.img -no-emul-boot -boot-load-size 4 -boot-info-table \
      -eltorito-alt-boot -e efi.img -no-emul-boot \
      --protective-msdos-label -isohybrid-gpt-basdat \
      "$ISO_DIR"
    step "   Secure Boot ISO ready (signed shim + GRUB; verify on hardware)"
  fi

  step "8. SHA256 checksum ($SHA_FILE)"
  ( cd "$(dirname "$ISO_FILE")" && sha256sum "$(basename "$ISO_FILE")" > "$(basename "$SHA_FILE")" )

  step "ISO ready: $ISO_FILE"
  echo "   Verify:  sha256sum -c $SHA_FILE"
  echo "   Test in QEMU: qemu-system-x86_64 -cdrom $ISO_FILE -m 2048"
  echo "   Live login: $LIVE_USER (password: $LIVE_USER, autologin when Plasma is installed)"
}

usage() {
  cat <<EOF
Usage: $0 {iso|check}
  iso   - build sayanox-1.0.0.iso (squashfs + GRUB) + .sha256 sidecar
  check - check build environment
Environment: SAX_ROOTFS, SAX_ISO, SAX_LIVE_USER
EOF
}

main() {
  case "${1:-}" in
    iso)   cmd_iso ;;
    check) cmd_check ;;
    *)     usage; exit 1 ;;
  esac
}

main "$@"
