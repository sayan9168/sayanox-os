#!/usr/bin/env bash
#
# build/00-debootstrap.sh — Sayanox OS Phase 0
# Builds the Debian 13 "trixie" minbase rootfs using mmdebstrap.
#
# Requirements (build host):
#   - Debian host (bookworm/trixie), root/sudo access
#   - mmdebstrap, gnupg installed
#   - Network to deb.debian.org (if blocked in the sandbox, the build fails)
#
# Usage:
#   sudo ./build/00-debootstrap.sh bootstrap   # Build the rootfs
#   sudo ./build/00-debootstrap.sh image       # (optional) Build raw disk image for QEMU boot
#   ./build/00-debootstrap.sh check            # Check the environment
#
# Note: Phase 0 stays minbase. The kernel, live-boot, Plymouth, SDDM
# and desktop packages are installed by build/10-branding.sh (Phase 1).
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

ARCH="${SAX_ARCH:-amd64}"
SUITE="${SAX_SUITE:-trixie}"
MIRROR="${SAX_MIRROR:-https://deb.debian.org/debian}"
VARIANT="${SAX_VARIANT:-minbase}"
ROOTFS_DIR="${SAX_ROOTFS:-$REPO_ROOT/rootfs}"
IMAGE_FILE="${SAX_IMAGE:-$REPO_ROOT/sayanox-1.0.0.img}"
IMAGE_SIZE="${SAX_IMAGE_SIZE:-4G}"
OVERLAY_DIR="$REPO_ROOT/overlay"

# Globals for cmd_image cleanup (set only during the image build).
IMAGE_LOOP=""
IMAGE_MNT=""

EXTRA_PKGS=(
  systemd-sysv
  dbus
  ca-certificates
  cron
  locales
  sudo
)

step() { echo "==> $*"; }
err()  { echo "!! $*" >&2; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || { err "Required command not found: $1"; return 1; }
}

require_root() {
  [ "$(id -u)" -eq 0 ] || { err "This step requires root (run with sudo)"; return 1; }
}

# Print the newest (sort -V) file matching <dir>/<pattern>, or nothing.
# $2 is intentionally unquoted so the glob expands.
pick_latest_in() {
  { ls -1 "$1"/$2 2>/dev/null || true; } | sort -V | tail -n 1
}

cleanup_image() {
  if [ -n "$IMAGE_MNT" ] && mountpoint -q "$IMAGE_MNT" 2>/dev/null; then
    umount "$IMAGE_MNT" || true
  fi
  if [ -n "$IMAGE_MNT" ] && [ -d "$IMAGE_MNT" ]; then
    rmdir "$IMAGE_MNT" || true
  fi
  if [ -n "$IMAGE_LOOP" ]; then
    losetup -d "$IMAGE_LOOP" || true
  fi
}

cmd_check() {
  echo "==> Sayanox OS Phase 0 environment check"
  local missing=0
  for c in mmdebstrap gpg qemu-system-x86_64 grub-install mksquashfs xorriso; do
    if command -v "$c" >/dev/null 2>&1; then
      echo "   [ok] $c"
    else
      echo "   [miss] $c"
      missing=1
    fi
  done
  echo "   arch: $(dpkg --print-architecture 2>/dev/null || uname -m)"
  echo "   suite: $SUITE  mirror: $MIRROR  rootfs: $ROOTFS_DIR"
  if [ "$missing" -ne 0 ]; then
    err "Some tools are missing — install them via your package manager (may not be possible if the sandbox blocks network)"
    return 1
  fi
  echo "==> All tools present"
}

cmd_bootstrap() {
  require_cmd mmdebstrap
  require_root

  step "Preparing: mmdebstrap $SUITE ($ARCH) -> $ROOTFS_DIR"
  mkdir -p "$ROOTFS_DIR"

  # Extra packages go through --include=... (comma-separated).
  # Bare positional words after the mirror are taken as further
  # MIRRORs by mmdebstrap ("E: invalid mirror: systemd-sysv").
  local include=""
  local pkg
  for pkg in "${EXTRA_PKGS[@]}"; do
    include+="${include:+,}$pkg"
  done

  # --mode=root: this script runs under sudo (require_root above).
  # (mmdebstrap has no "chroot" mode; valid modes are auto, sudo,
  # root, unshare, fakeroot, fakechroot, chrootless.)
  mmdebstrap \
    --arch="$ARCH" \
    --variant="$VARIANT" \
    --mode=root \
    --include="$include" \
    "$SUITE" "$ROOTFS_DIR" "$MIRROR"

  step "Copying overlay files ($OVERLAY_DIR -> $ROOTFS_DIR)"
  cp -a "$OVERLAY_DIR/." "$ROOTFS_DIR/"

  step "Rootfs ready: $ROOTFS_DIR"
  echo "   Next: sudo ./build/10-branding.sh apply"
  echo "         (kernel, live-boot, Plymouth, GRUB theme, SDDM, live user)"
  echo "   Then: sudo ./build/20-iso.sh iso   (or: ./build/00-debootstrap.sh image)"
}

cmd_image() {
  require_cmd qemu-img || { err "Cannot build image without qemu-img"; return 1; }
  require_cmd grub-install || { err "Cannot build bootable image without grub-install"; return 1; }
  require_root

  if [ ! -d "$ROOTFS_DIR" ] || [ -z "$(ls -A "$ROOTFS_DIR")" ]; then
    err "Rootfs missing/empty — run 'bootstrap' first"
    return 1
  fi

  # Fail fast: a bootable disk image needs a kernel in the rootfs.
  local VMLINUZ INITRD
  VMLINUZ="$(pick_latest_in "$ROOTFS_DIR/boot" "vmlinuz-*")"
  INITRD="$(pick_latest_in "$ROOTFS_DIR/boot" "initrd.img-*")"
  if [ -z "$VMLINUZ" ] || [ -z "$INITRD" ]; then
    err "Kernel/initrd not found (rootfs/boot/) — run 'bootstrap' then build/10-branding.sh apply (installs linux-image-amd64) first"
    return 1
  fi

  trap cleanup_image EXIT

  step "Creating raw disk image: $IMAGE_FILE ($IMAGE_SIZE)"
  qemu-img create -f raw "$IMAGE_FILE" "$IMAGE_SIZE"

  step "Partition + ext4"
  sfdisk "$IMAGE_FILE" <<'EOF'
label: dos
type=83, bootable
EOF
  IMAGE_LOOP="$(losetup -fP --show "$IMAGE_FILE")"
  mkfs.ext4 -q "${IMAGE_LOOP}p1"
  IMAGE_MNT="$(mktemp -d)"
  mount "${IMAGE_LOOP}p1" "$IMAGE_MNT"
  cp -a "$ROOTFS_DIR/." "$IMAGE_MNT/"

  step "Installing GRUB (i386-pc)"
  grub-install --target=i386-pc --boot-directory="$IMAGE_MNT/boot" --modules="part_msdos ext2" "$IMAGE_LOOP"

  step "Writing GRUB config (kernel: $(basename "$VMLINUZ"))"
  cat > "$IMAGE_MNT/boot/grub/grub.cfg" <<EOF
set default=0
set timeout=5
insmod gfxterm
insmod png
insmod ext2
set theme=(\$root)/boot/grub/themes/sayanox/theme.txt
export theme

menuentry "Sayanox OS" {
  linux   /boot/$(basename "$VMLINUZ") root=/dev/sda1 ro quiet splash
  initrd  /boot/$(basename "$INITRD")
}
EOF

  cleanup_image
  trap - EXIT
  step "Image ready: $IMAGE_FILE  (QEMU: qemu-system-x86_64 -hda $IMAGE_FILE -m 2048)"
}

usage() {
  cat <<EOF
Usage: $0 {bootstrap|image|check}
  bootstrap - Build trixie minbase rootfs (mmdebstrap)
  image     - Build bootable raw disk image for QEMU (optional; needs branding/kernel first)
  check     - Check build environment
EOF
}

main() {
  case "${1:-}" in
    bootstrap) cmd_bootstrap ;;
    image)     cmd_image ;;
    check)     cmd_check ;;
    *)         usage; exit 1 ;;
  esac
}

main "$@"
