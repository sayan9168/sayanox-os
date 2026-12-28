#!/usr/bin/env bash
#
# build/20-iso.sh — Sayanox OS Phase 1
# squashfs + GRUB -> sayanox-0.0.1.iso (live ISO, bootable, + .sha256)
#
# Requirements (build host): root/sudo, mksquashfs, grub-mkrescue, xorriso
#   grub-efi-amd64-bin on the host makes grub-mkrescue also embed a
#   UEFI boot image (unsigned; Secure Boot support is Phase 3).
#   The rootfs must already contain a kernel + live-boot
#   (build/10-branding.sh installs linux-image-amd64 + live-boot).
#
# Usage:
#   sudo ./build/20-iso.sh iso      # build sayanox-0.0.1.iso (+ .sha256)
#   sudo ./build/20-iso.sh check    # check tools
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOTFS_DIR="${SAX_ROOTFS:-$REPO_ROOT/rootfs}"
ISO_DIR="$REPO_ROOT/image"
ISO_FILE="${SAX_ISO:-$REPO_ROOT/sayanox-0.0.1.iso}"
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
  linux   /live/vmlinuz boot=live components username=$LIVE_USER hostname=sayanox quiet splash
  initrd  /live/initrd.img
}

menuentry "Sayanox OS (Live, safe graphics)" {
  linux   /live/vmlinuz boot=live components username=$LIVE_USER hostname=sayanox nomodeset
  initrd  /live/initrd.img
}

menuentry "Sayanox OS (Live, text mode)" {
  linux   /live/vmlinuz boot=live components username=$LIVE_USER hostname=sayanox systemd.unit=multi-user.target
  initrd  /live/initrd.img
}
EOF

  step "7. Build ISO with GRUB + xorriso ($ISO_FILE)"
  grub-mkrescue -o "$ISO_FILE" "$ISO_DIR"
  if [ -d /usr/lib/grub/x86_64-efi ]; then
    step "   host has grub EFI modules - UEFI boot image embedded (Secure Boot: Phase 3)"
  else
    step "   BIOS boot only - install grub-efi-amd64-bin on the host and rebuild for UEFI"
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
  iso   - build sayanox-0.0.1.iso (squashfs + GRUB) + .sha256 sidecar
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
