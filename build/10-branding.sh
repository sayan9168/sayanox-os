#!/usr/bin/env bash
#
# build/10-branding.sh — Sayanox OS Phase 1
# Apply branding to the rootfs: kernel, live-boot, locales, plymouth,
# GRUB theme, SDDM + Plasma session, live user, display manager.
#
# Requirements (build host): root/sudo access, Debian bookworm/trixie, network
#
# Usage:
#   sudo ./build/10-branding.sh apply   # Apply Phase 1 branding to rootfs (chroot-based)
#   sudo ./build/10-branding.sh check   # Check required host tools
#
# Environment:
#   SAX_DESKTOP=plasma   Install KDE Plasma 6 + SDDM (default)
#   SAX_DESKTOP=none     Text-mode live system only (no desktop, no SDDM)
#   SAX_LIVE_USER        Live user name (default: sayanox)
#   SAX_LIVE_PASSWORD    Live user password (default: same as SAX_LIVE_USER)
#   SAX_INSTALLER        calamares (default, Plasma only) or none (Phase 3)
#                        Live ISO only — the installer (Phase 3) sets real
#                        credentials on the installed system.
#   SAX_PROFILE          standard (default) or low (Phase 4 low-spec:
#                        text-mode defaults unless SAX_DESKTOP/SAX_INSTALLER
#                        are set explicitly)
#   SAX_BENGALI=1        Also install the Bengali TTS (espeak-ng). The
#                        Bengali IME (IBus+m17n), bn_IN.UTF-8 locale and
#                        fonts are part of the default Plasma/language
#                        support since the hardening+language batch.
#                        Default locale stays en_US.UTF-8 either way.
#   SAX_PACKAGES_DIR     Directory with built sayanox-* .deb packages
#                        (default: build/packages; Phase 2, optional)
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOTFS_DIR="${SAX_ROOTFS:-$REPO_ROOT/rootfs}"
OVERLAY_DIR="$REPO_ROOT/overlay"
BRANDING_DIR="$REPO_ROOT/branding"

DESKTOP="${SAX_DESKTOP:-plasma}"
INSTALLER="${SAX_INSTALLER:-calamares}"
PROFILE="${SAX_PROFILE:-standard}"
BENGALI="${SAX_BENGALI:-0}"
case "$PROFILE" in
  standard|low) ;;
  *) echo "!! SAX_PROFILE must be 'standard' or 'low' (got: $PROFILE)" >&2; exit 1 ;;
esac
case "$BENGALI" in
  0|1) ;;
  *) echo "!! SAX_BENGALI must be 0 or 1 (got: $BENGALI)" >&2; exit 1 ;;
esac
# Phase 4 low-spec profile: text-mode defaults (explicit SAX_DESKTOP /
# SAX_INSTALLER still win).
if [ "$PROFILE" = "low" ] && [ -z "${SAX_DESKTOP:-}" ]; then DESKTOP="none"; fi
if [ "$PROFILE" = "low" ] && [ -z "${SAX_INSTALLER:-}" ]; then INSTALLER="none"; fi
LIVE_USER="${SAX_LIVE_USER:-sayanox}"
LIVE_PASSWORD="${SAX_LIVE_PASSWORD:-$LIVE_USER}"

# Base Phase 1 packages (installed with apt inside the chroot).
# linux-image-amd64 + live-boot/live-config are what make the ISO
# produced by build/20-iso.sh actually bootable as a live system.
PHASE1_PKGS=(
  linux-image-amd64
  linux-headers-amd64
  live-boot
  live-config
  sudo
  plymouth
  plymouth-themes
  fonts-lohit-beng-bengali
  grub-pc
  grub-pc-bin
  locales
  console-setup
  keyboard-configuration
)

if [ "$DESKTOP" = "plasma" ]; then
  PHASE1_PKGS+=(sddm kde-plasma-desktop)
elif [ "$DESKTOP" != "none" ]; then
  echo "!! SAX_DESKTOP must be 'plasma' or 'none' (got: $DESKTOP)" >&2
  exit 1
fi

step() { echo "==> $*"; }
err()  { echo "!! $*" >&2; }

require_root() {
  [ "$(id -u)" -eq 0 ] || { err "This step requires root (run with sudo)"; return 1; }
}

cmd_check() {
  echo "==> Sayanox OS Phase 1 environment check"
  local missing=0
  # Packages are installed inside the chroot, so the host only needs
  # chroot itself (locale-gen, grub-mkconfig, ... run in the rootfs).
  for c in chroot; do
    if command -v "$c" >/dev/null 2>&1; then echo "   [ok] $c"; else echo "   [miss] $c"; missing=1; fi
  done
  echo "   rootfs: $ROOTFS_DIR"
  echo "   desktop: $DESKTOP, live user: $LIVE_USER"
  if [ ! -d "$ROOTFS_DIR" ] || [ -z "$(ls -A "$ROOTFS_DIR" 2>/dev/null)" ]; then
    echo "   [warn] rootfs missing/empty - run build/00-debootstrap.sh bootstrap first"
  fi
  if [ "$missing" -ne 0 ]; then return 1; fi
  echo "==> All host tools present"
}

# Print the Plasma session name (desktop-file basename) installed in
# the rootfs, preferring a *plasma* session; empty if none found.
detect_session() {
  local d f n session=""
  for d in "$ROOTFS_DIR/usr/share/wayland-sessions" "$ROOTFS_DIR/usr/share/xsessions"; do
    [ -d "$d" ] || continue
    for f in "$d"/*.desktop; do
      [ -e "$f" ] || continue
      n="$(basename "$f" .desktop)"
      case "$n" in
        *plasma*) session="$n"; break 2 ;;
        *) [ -n "$session" ] || session="$n" ;;
      esac
    done
  done
  printf '%s' "$session"
}

cmd_apply() {
  require_root

  if [ ! -d "$ROOTFS_DIR" ] || [ -z "$(ls -A "$ROOTFS_DIR")" ]; then
    err "Rootfs missing/empty — run build/00-debootstrap.sh bootstrap first"
    return 1
  fi

  # Bind-mount the virtual filesystems for the chrooted apt/dpkg
  # operations below: maintainer scripts routinely need /proc (and
  # /sys, /dev); a bare chroot makes them fail. Cleaned up on EXIT.
  step "Mounting /proc, /sys, /dev into the rootfs for chroot operations"
  mkdir -p "$ROOTFS_DIR/proc" "$ROOTFS_DIR/sys" "$ROOTFS_DIR/dev/pts"
  mount --bind /proc "$ROOTFS_DIR/proc"
  mount --bind /sys "$ROOTFS_DIR/sys"
  mount --bind /dev "$ROOTFS_DIR/dev"
  mount -t devpts devpts "$ROOTFS_DIR/dev/pts" 2>/dev/null || true
  cleanup_mounts() {
    umount "$ROOTFS_DIR/dev/pts" 2>/dev/null || true
    umount "$ROOTFS_DIR/dev" 2>/dev/null || true
    umount "$ROOTFS_DIR/sys" 2>/dev/null || true
    umount "$ROOTFS_DIR/proc" 2>/dev/null || true
  }
  trap cleanup_mounts EXIT

  step "1. Copy overlay files to rootfs ($OVERLAY_DIR -> $ROOTFS_DIR)"
  cp -a "$OVERLAY_DIR/." "$ROOTFS_DIR/"

  step "2. Install Phase 1 packages (apt inside chroot)"
  # Network + DNS are needed inside the chroot for apt. mmdebstrap
  # normally copies resolv.conf; refresh it from the host if present.
  if [ -f /etc/resolv.conf ]; then
    cp -L /etc/resolv.conf "$ROOTFS_DIR/etc/resolv.conf" || true
  fi
  chroot "$ROOTFS_DIR" apt-get update
  # A single reset connection mid-download aborts the whole apt run
  # (observed: "Connection reset by peer" fetching one .deb of 852).
  # apt keeps already-downloaded packages in its cache, so retrying
  # the install a few times is cheap and converges.
  local attempt
  for attempt in 1 2 3; do
    if chroot "$ROOTFS_DIR" apt-get install -y --no-install-recommends "${PHASE1_PKGS[@]}"; then
      break
    fi
    if [ "$attempt" = "3" ]; then
      err "apt-get install failed after 3 attempts"
      return 1
    fi
    step "   apt-get install failed (attempt $attempt/3) -- retrying"
    chroot "$ROOTFS_DIR" apt-get update || true
  done

  step "3. Locale setup (English default: en_US.UTF-8 — everything in English at boot)"
  chroot "$ROOTFS_DIR" locale-gen en_US.UTF-8
  chroot "$ROOTFS_DIR" update-locale LANG=en_US.UTF-8 LC_NUMERIC=en_US.UTF-8 LC_TIME=en_US.UTF-8 LC_MONETARY=en_US.UTF-8 LC_PAPER=en_US.UTF-8 LC_MEASUREMENT=en_US.UTF-8

  step "4. Live user '$LIVE_USER' (sudo, password: '$LIVE_PASSWORD' — live ISO only)"
  if chroot "$ROOTFS_DIR" id "$LIVE_USER" >/dev/null 2>&1; then
    step "   user already exists, keeping it"
  else
    # A minbase rootfs may lack some stock groups (trixie's has no
    # netdev); useradd fails with exit 6 if a -G group is missing,
    # so create any absent ones first (groupadd -f is a no-op when
    # the group already exists).
    local grp
    for grp in sudo adm audio video plugdev netdev; do
      chroot "$ROOTFS_DIR" groupadd -f "$grp" || true
    done
    chroot "$ROOTFS_DIR" useradd -m -s /bin/bash -G sudo,adm,audio,video,plugdev,netdev -c "Sayanox Live" "$LIVE_USER"
  fi
  printf '%s:%s\n' "$LIVE_USER" "$LIVE_PASSWORD" | chroot "$ROOTFS_DIR" chpasswd
  # Passwordless sudo is a live-session convenience only; Phase 3's
  # installer creates the real user on the installed system.
  mkdir -p "$ROOTFS_DIR/etc/sudoers.d"
  cat > "$ROOTFS_DIR/etc/sudoers.d/sayanox-live" <<EOF
# Sayanox OS live session: passwordless sudo (live ISO only).
$LIVE_USER ALL=(ALL) NOPASSWD: ALL
EOF
  chmod 0440 "$ROOTFS_DIR/etc/sudoers.d/sayanox-live"

  # Sayanox cursor + sound defaults for the live user (the overlay
  # /etc/skel copies give the same defaults to users created later,
  # e.g. by the Calamares installer).
  mkdir -p "$ROOTFS_DIR/home/$LIVE_USER/.config"
  cat > "$ROOTFS_DIR/home/$LIVE_USER/.config/kcminputrc" <<EOF
[Mouse]
cursorTheme=SayanoxCursors
cursorSize=48
EOF
  cat > "$ROOTFS_DIR/home/$LIVE_USER/.config/kdeglobals" <<EOF
[General]
SoundThemeName=sayanox
EOF
  chroot "$ROOTFS_DIR" chown -R "$LIVE_USER:$LIVE_USER" "home/$LIVE_USER/.config"

  step "5. GRUB theme + wallpaper (boot/grub/themes/sayanox)"
  mkdir -p "$ROOTFS_DIR/boot/grub/themes/sayanox"
  if [ -f "$BRANDING_DIR/sayanox-wallpaper.png" ]; then
    cp -a "$BRANDING_DIR/sayanox-wallpaper.png" "$ROOTFS_DIR/boot/grub/themes/sayanox/wallpaper.png"
  fi
  cp -a "$OVERLAY_DIR/boot/grub/themes/sayanox/theme.txt" "$ROOTFS_DIR/boot/grub/themes/sayanox/theme.txt"
  chroot "$ROOTFS_DIR" grub-mkconfig -o /boot/grub/grub.cfg

  step "6. Plymouth theme (sayanox) + initramfs rebuild"
  # plymouth-set-default-theme <name> prints nothing on success;
  # the theme name is only printed when queried with no arguments.
  # So: set, then query to verify; if the query disagrees, write
  # /etc/plymouth/plymouthd.conf directly and query once more.
  chroot "$ROOTFS_DIR" plymouth-set-default-theme sayanox || true
  local theme
  theme="$(chroot "$ROOTFS_DIR" plymouth-set-default-theme)"
  if [ "$theme" != "sayanox" ]; then
    mkdir -p "$ROOTFS_DIR/etc/plymouth"
    printf '[Daemon]\nTheme=sayanox\n' > "$ROOTFS_DIR/etc/plymouth/plymouthd.conf"
    theme="$(chroot "$ROOTFS_DIR" plymouth-set-default-theme)"
  fi
  if [ "$theme" != "sayanox" ]; then
    err "Plymouth default theme is '$theme', expected 'sayanox'"
    return 1
  fi
  chroot "$ROOTFS_DIR" update-initramfs -u

  if [ "$DESKTOP" = "plasma" ]; then
    step "7. Display manager (sddm) enable + live autologin"
    # Enable from the host side: deterministic symlinks, no running
    # systemd needed inside the chroot.
    ln -sf /usr/lib/systemd/system/graphical.target "$ROOTFS_DIR/etc/systemd/system/default.target"
    mkdir -p "$ROOTFS_DIR/etc/systemd/system/graphical.target.wants"
    ln -sf /usr/lib/systemd/system/sddm.service "$ROOTFS_DIR/etc/systemd/system/graphical.target.wants/sddm.service"

    local session
    session="$(detect_session)"
    if [ -n "$session" ]; then
      mkdir -p "$ROOTFS_DIR/etc/sddm.conf.d"
      cat > "$ROOTFS_DIR/etc/sddm.conf.d/10-sayanox-autologin.conf" <<EOF
# Sayanox OS live session autologin (generated by build/10-branding.sh).
# Session name detected from the installed Plasma session files.
[Autologin]
User=$LIVE_USER
Session=$session
Relogin=false
EOF
      step "   autologin: user=$LIVE_USER session=$session"
    else
      step "   [warn] no desktop session found in rootfs - autologin skipped, log in manually as '$LIVE_USER'"
    fi
  else
    step "7. Desktop disabled (SAX_DESKTOP=none) - text-mode live session, default target graphical via multi-user"
    ln -sf /usr/lib/systemd/system/multi-user.target "$ROOTFS_DIR/etc/systemd/system/default.target"
  fi

  step "7b. Security services (nftables firewall + AppArmor) enable"
  # Deterministic symlinks like sddm above; package maintainer
  # scripts also enable these, the links make it explicit.
  mkdir -p "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants" \
           "$ROOTFS_DIR/etc/systemd/system/sysinit.target.wants"
  ln -sf /usr/lib/systemd/system/nftables.service \
    "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/nftables.service"
  ln -sf /usr/lib/systemd/system/apparmor.service \
    "$ROOTFS_DIR/etc/systemd/system/sysinit.target.wants/apparmor.service"

  step "8. Sayanox packages (Phase 2 .sa tools, if built with: make packages)"
  local pkgdir="${SAX_PACKAGES_DIR:-$REPO_ROOT/build/packages}"
  if ls "$pkgdir"/*.deb >/dev/null 2>&1; then
    mkdir -p "$ROOTFS_DIR/tmp/sayanox-debs"
    cp "$pkgdir"/*.deb "$ROOTFS_DIR/tmp/sayanox-debs/"
    chroot "$ROOTFS_DIR" /bin/sh -c 'dpkg -i /tmp/sayanox-debs/*.deb'
    rm -rf "$ROOTFS_DIR/tmp/sayanox-debs"
    step "   installed Sayanox .deb packages; enabling sayanox-* services"
    mkdir -p "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants"
    local unit
    for unit in sayanox-fetch sayanox-welcome sayanox-doctor sayanox-update; do
      ln -sf "/usr/lib/systemd/system/$unit.service" \
        "$ROOTFS_DIR/etc/systemd/system/multi-user.target.wants/$unit.service"
    done
  else
    step "   no .deb packages in $pkgdir -- skipped (build with: make packages)"
    step "   sayanox-* services intentionally NOT enabled without the binaries"
  fi
  # --- Phase 3: Calamares installer (live session only) ---
  if [ "$INSTALLER" = "calamares" ]; then
    case "$DESKTOP" in
      plasma) ;;
      *) err "SAX_INSTALLER=calamares needs SAX_DESKTOP=plasma (got: $DESKTOP)"; return 1 ;;
    esac
    step "8b. Calamares installer (Phase 3)"

    # Calamares' binary + Qt/QML modules come from Debian trixie
    # (calamares is in the archive since bookworm). Network access
    # is needed for this step, as for the desktop packages above.
    if ! chroot "$ROOTFS_DIR" /bin/sh -c 'apt-get install -y -qq calamares cryptsetup'; then
      err "Failed to install calamares/cryptsetup in chroot"
      return 1
    fi

    mkdir -p "$ROOTFS_DIR/etc/calamares/modules"
    cp "$REPO_ROOT/installer/calamares/settings.conf" "$ROOTFS_DIR/etc/calamares/settings.conf"
    chroot "$ROOTFS_DIR" install -d /usr/share/calamares/branding/sayanox
    cp -a "$REPO_ROOT/installer/calamares/branding/." "$ROOTFS_DIR/usr/share/calamares/branding/sayanox/"
    cp -a "$REPO_ROOT/installer/calamares/modules/." "$ROOTFS_DIR/etc/calamares/modules/"
    AUTOSTART_FILE="home/$LIVE_USER/.config/autostart/sayanox-installer.desktop"
    mkdir -p "$ROOTFS_DIR/home/$LIVE_USER/.config/autostart"
    cp "$REPO_ROOT/installer/sayanox-installer.desktop" "$ROOTFS_DIR/$AUTOSTART_FILE"
    chroot "$ROOTFS_DIR" chown "$LIVE_USER:$LIVE_USER" "$AUTOSTART_FILE"
  elif [ "$INSTALLER" = "none" ]; then
    step "8b. Installer skipped (SAX_INSTALLER=none)"
  else
    err "SAX_INSTALLER must be 'calamares' or 'none' (got: $INSTALLER)"
    return 1
  fi

  # --- Phase 4: optional Bengali IME/TTS (default locale stays en_US) ---
  if [ "$BENGALI" = "1" ]; then
    step "8c. Bengali support (fcitx5 IME + espeak-ng TTS, bn_IN.UTF-8)"
    if ! chroot "$ROOTFS_DIR" /bin/sh -c 'apt-get install -y -qq fcitx5 fcitx5-bengali espeak-ng && locale-gen bn_IN.UTF-8'; then
      err "Failed to install Bengali IME/TTS packages or generate bn_IN.UTF-8"
      return 1
    fi
  fi

  step "Branding complete: $ROOTFS_DIR"
  echo "   Live user: $LIVE_USER / password: $LIVE_PASSWORD (autologin on by default with SAX_DESKTOP=plasma)"
  echo "   Next step: sudo ./build/20-iso.sh iso  (squashfs + GRUB -> sayanox-1.0.0.iso)"
  cleanup_mounts
  trap - EXIT
}

usage() {
  cat <<EOF
Usage: $0 {apply|check}
  apply  - Apply Phase 1 branding to rootfs (chroot-based)
  check  - Check build environment
Environment: SAX_DESKTOP=plasma|none, SAX_LIVE_USER, SAX_LIVE_PASSWORD
EOF
}

main() {
  case "${1:-}" in
    apply) cmd_apply ;;
    check) cmd_check ;;
    *)     usage; exit 1 ;;
  esac
}

main "$@"
