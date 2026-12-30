#!/usr/bin/env bash
#
# build/60-verify.sh — Sayanox OS Phase 6: host verification kit
#
# Everything code-side is done (Phases 0-5); the 1.0.0 release is
# gated on verification on a real Debian 13 host + hardware.
# This script checks the host prerequisites and runs the local
# validations; the manual steps (ISO build, QEMU, install,
# Secure Boot) live in docs/HOST-VERIFICATION.md.
#
# Usage:
#   ./build/60-verify.sh check   # host prerequisites (tools, OS, gen2)
#   ./build/60-verify.sh run     # local validations + guided checklist
#
# Environment:
#   SAX_GEN2       Path to the gen2 compiler (for the packages check)
#   SAX_LANG_DIR   Sayanox language checkout (gen2 under selfhost/)
#
# Nothing here is destructive: no ISO build, no installs, no sudo
# side effects. The expensive/host steps are manual by design.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

step() { echo "==> $*"; }
err()  { echo "!! $*" >&2; }

probe_gen2() {
  if [ -n "${SAX_GEN2:-}" ] && [ -x "${SAX_GEN2:-}" ]; then
    printf '%s' "$SAX_GEN2"
  elif [ -n "${SAX_LANG_DIR:-}" ] && [ -x "${SAX_LANG_DIR:-}/selfhost/gen2" ]; then
    printf '%s' "${SAX_LANG_DIR}/selfhost/gen2"
  elif [ -x "$HOME/sayanox-lang/selfhost/gen2" ]; then
    printf '%s' "$HOME/sayanox-lang/selfhost/gen2"
  fi
}

cmd_check() {
  echo "==> Sayanox OS host verification — prerequisite check"
  local missing=0

  step "Host tools for make phase1 + QEMU tests"
  for c in mmdebstrap mksquashfs xorriso grub-mkrescue qemu-system-x86_64 dpkg-deb cc git; do
    if command -v "$c" >/dev/null 2>&1; then
      echo "   [ok] $c"
    else
      echo "   [miss] $c"
      missing=1
    fi
  done

  step "Host OS (want Debian 13 trixie)"
  if [ -r /etc/os-release ]; then
    local vid
    vid="$(. /etc/os-release 2>/dev/null; printf '%s' "${VERSION_ID:-unknown}")"
    if [ "$vid" = "13" ]; then
      echo "   [ok] Debian VERSION_ID=13"
    else
      echo "   [warn] VERSION_ID=$vid (build host should be Debian 13)"
    fi
  else
    echo "   [warn] /etc/os-release unreadable"
  fi

  step "Privileges for the build scripts (sudo/root)"
  if [ "$(id -u)" -eq 0 ]; then
    echo "   [ok] running as root"
  elif command -v sudo >/dev/null 2>&1; then
    echo "   [ok] sudo present (make targets use it)"
  else
    echo "   [miss] neither root nor sudo"
    missing=1
  fi

  step "gen2 compiler (optional locally; CI builds it too)"
  local gen2_bin
  gen2_bin="$(probe_gen2)"
  if [ -n "$gen2_bin" ]; then
    echo "   [ok] gen2: $gen2_bin"
  else
    echo "   [info] gen2 not found -- clone sayan9168/sayanox + './sx target gen2',"
    echo "          or set SAX_GEN2 / SAX_LANG_DIR (packages check skipped offline)"
  fi

  step "Secure Boot build chain (optional; needed for SAX_SECURE_BOOT=1)"
  local sb=0
  for f in /usr/lib/shim/shimx64.efi.signed /usr/lib/grub/x86_64-efi-signed/grubx64.efi.signed; do
    if [ -f "$f" ]; then echo "   [ok] $f"; sb=1; else echo "   [info] missing $f (install shim-signed / grub-efi-amd64-signed)"; fi
  done
  if [ "$sb" -eq 0 ]; then
    echo "   [info] Secure Boot ISO build unavailable until the signed packages are installed"
  fi

  if [ "$missing" -ne 0 ]; then
    err "Prerequisites missing -- see docs/HOST-VERIFICATION.md section A"
    return 1
  fi
  echo "==> Prerequisites OK (manual steps: docs/HOST-VERIFICATION.md)"
}

cmd_run() {
  echo "==> Sayanox OS host verification — local validations"
  local fail=0

  step "make check (repository validation)"
  if make -C "$REPO_ROOT" check >/tmp/sayanox-verify-check.log 2>&1; then
    echo "   [ok] make check passed"
  else
    echo "   [FAIL] make check failed -- see /tmp/sayanox-verify-check.log"
    fail=1
  fi

  step "Package sources + toolchain (build/30-packages.sh check)"
  if [ -n "$(probe_gen2)" ]; then
    if SAX_GEN2="$(probe_gen2)" "$REPO_ROOT/build/30-packages.sh" check >/tmp/sayanox-verify-pkg.log 2>&1; then
      echo "   [ok] package check passed"
    else
      echo "   [FAIL] package check failed -- see /tmp/sayanox-verify-pkg.log"
      fail=1
    fi
  else
    echo "   [skip] gen2 not found (CI covers this build)"
  fi

  step "Host prerequisites (informational during run)"
  cmd_check || echo "   [warn] prerequisites incomplete -- fix before the manual steps"

  cat <<'EOF'
==> Manual verification steps (docs/HOST-VERIFICATION.md)
   B  Build the ISO:        make phase1   (Debian 13 host, several GB/minutes)
   C  QEMU boot tests:      BIOS + UEFI entries from the GRUB menu
   D  Calamares install:    automatic, manual-partition, LUKS; reboot in
   E  Secure Boot:          SAX_SECURE_BOOT=1 build + hardware boot test
   F  Installed-system smoke: sx doctor/fetch/tui/dict/about/shell, sxpkg list
   G  Repo publish:         domain + GPG key, build/40-repo.sh publish
   H  Website + DistroWatch: enable Pages, screenshots, submit

Fill the sign-off table in docs/HOST-VERIFICATION.md per run.
EOF

  if [ "$fail" -ne 0 ]; then
    err "Local validations failed -- fix before proceeding to manual steps"
    return 1
  fi
  echo "==> Local validations passed (manual steps pending: see above)"
}

usage() {
  cat <<EOF
Usage: $0 {check|run}
  check - Host prerequisites for 1.0.0 verification
  run   - Local validations (make check, packages) + manual checklist
Environment: SAX_GEN2, SAX_LANG_DIR
Full procedure: docs/HOST-VERIFICATION.md
EOF
}

main() {
  case "${1:-}" in
    check) cmd_check ;;
    run)   cmd_run ;;
    *)     usage; exit 1 ;;
  esac
}

main "$@"
