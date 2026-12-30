#!/usr/bin/env bash
#
# build/50-lfs-lab.sh — Sayanox OS Phase 5: LFS learning lab scaffold
#
# This is a LEARNING lab only. It never feeds the shipping ISO:
# the shipping base stays Debian 13 trixie per the locked decisions
# (docs/ROADMAP.md). Building a full LFS system takes hours and
# many GB; this script checks the host prerequisites and prints
# the lab stage plan. Follow docs/LFS-LAB.md for the actual build,
# inside a spare partition or VM -- never on a production install.
#
# Usage:
#   ./build/50-lfs-lab.sh check   # verify host build prerequisites
#   ./build/50-lfs-lab.sh plan    # print the lab stage plan
#
# Environment:
#   SAX_LFS_ROOT   Lab work directory (default: ~/lfs-lab)
#   SAX_LFS_DISK   Block device image/path for the lab (doc only)
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LFS_ROOT="${SAX_LFS_ROOT:-$HOME/lfs-lab}"

step() { echo "==> $*"; }
err()  { echo "!! $*" >&2; }

cmd_check() {
  echo "==> Sayanox OS Phase 5 LFS lab — host prerequisite check"
  echo "    lab root: $LFS_ROOT (learning only, never the shipping ISO)"
  local missing=0
  # Host tools the LFS book requires on the build machine.
  for c in gcc g++ make bash patch sed tar xz gzip bison yacc awk grep find perl python3; do
    if command -v "$c" >/dev/null 2>&1; then
      echo "   [ok] $c ($("$c" --version 2>/dev/null | head -1))"
    else
      echo "   [miss] $c"
      missing=1
    fi
  done
  if [ "$(id -u)" -eq 0 ]; then
    echo "   [warn] running as root -- LFS builds must run as a non-root user"
  else
    echo "   [ok] non-root user ($(id -un))"
  fi
  local free_kb
  free_kb="$(df -Pk "${HOME:-/}" 2>/dev/null | awk 'NR==2 {print $4}')"
  if [ -n "$free_kb" ] && [ "$free_kb" -gt 10485760 ]; then
    echo "   [ok] home filesystem space (${free_kb}K free; lab needs ~10G+)"
  else
    echo "   [warn] home filesystem may be tight for a lab build (need ~10G+)"
  fi
  echo "    sources: download from the current LFS stable book"
  echo "             (https://www.linuxfromscratch.org/lfs/) at build time;"
  echo "             record exact versions in your lab notes."
  if [ "$missing" -ne 0 ]; then
    err "Missing host tools -- see docs/LFS-LAB.md (host preparation)"
    return 1
  fi
  echo "==> Host prerequisites satisfied (see docs/LFS-LAB.md to proceed)"
}

cmd_plan() {
  cat <<EOF
Sayanox OS LFS learning lab — stage plan (docs/LFS-LAB.md has the text)
Lab root: $LFS_ROOT

  stage 0  Host preparation (build/50-lfs-lab.sh check)
  stage 1  Create $LFS_ROOT, set LFSDIR, workspace layout
  stage 2  Download LFS stable book sources (record versions)
  stage 3  Cross toolchain (binutils/gcc pass 1, kernel headers, glibc)
  stage 4  Temporary tools in chroot (book order)
  stage 5  Entering chroot, second toolchain pass
  stage 6  Building the minimal system (book order)
  stage 7  System configuration (users, hosts, locale en_US.UTF-8)
  stage 8  Boot setup in the LAB image/VM only (GRUB/fstab)
  stage 9  Lab verification: boot the LAB system in its VM

Hard rules:
- The lab NEVER becomes the shipping base (locked decision).
- Nothing from the lab enters build/00-debootstrap.sh or the ISO.
- Findings worth shipping are ported back as normal features
  (e.g. a .sa tool or a branding step), reviewed like any change.
EOF
}

usage() {
  cat <<EOF
Usage: $0 {check|plan}
  check - Verify host prerequisites for the LFS learning lab
  plan  - Print the lab stage plan (docs/LFS-LAB.md)
Environment: SAX_LFS_ROOT (default: ~/lfs-lab)
This lab never produces the shipping ISO.
EOF
}

main() {
  case "${1:-}" in
    check) cmd_check ;;
    plan)  cmd_plan ;;
    *)     usage; exit 1 ;;
  esac
}

main "$@"
