#!/usr/bin/env bash
#
# build/40-repo.sh — Sayanox OS Phase 2
# Own APT repository (deb.sayanox.org), managed with aptly + gpg.
#
# Published layout:
#   https://deb.sayanox.org/dists/trixie/main/binary-amd64/
# aptly keeps the pool and metadata under packages/repo/aptly-root/
# (see packages/repo/aptly.conf); serve its public/ directory at
# https://deb.sayanox.org/ (any static file host / web server).
#
# One-time setup (maintainer host; needs the GPG signing key from
# packages/keyring/README.md):
#   SAX_GPG_KEYID=<id> ./build/40-repo.sh init
# Publish built packages (after: make packages):
#   SAX_GPG_KEYID=<id> ./build/40-repo.sh publish
# Check prerequisites without changing anything:
#   ./build/40-repo.sh check
#
# Environment:
#   SAX_GPG_KEYID   GPG signing key id (required for init/publish)
#   SAX_REPO_DIST   Distribution name (default: trixie)
#   SAX_REPO_NAME   aptly repository name (default: sayanox)
#
# Hard constraints: .deb only; the upstream Debian repositories are
# never forked -- this repo only adds sayanox-* packages on top.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
APTLY_CONF="$REPO_ROOT/packages/repo/aptly.conf"
PKG_DIR="$REPO_ROOT/build/packages"
DIST="${SAX_REPO_DIST:-trixie}"
NAME="${SAX_REPO_NAME:-sayanox}"
KEYRING_FILE="$REPO_ROOT/packages/keyring/usr/share/keyrings/sayanox-archive-keyring.gpg"

step() { echo "==> $*"; }
err()  { echo "!! $*" >&2; }

require_aptly() {
  command -v aptly >/dev/null 2>&1 || {
    err "aptly not found -- install it on the build host: sudo apt install aptly"
    return 1
  }
}

require_keyid() {
  [ -n "${SAX_GPG_KEYID:-}" ] || {
    err "SAX_GPG_KEYID is not set -- create the signing key first (packages/keyring/README.md)"
    return 1
  }
}

cmd_check() {
  echo "==> Sayanox OS APT repository check"
  local missing=0
  if command -v aptly >/dev/null 2>&1; then
    echo "   [ok] aptly: $(aptly version 2>/dev/null | head -n 1)"
  else
    echo "   [miss] aptly (sudo apt install aptly)"
    missing=1
  fi
  if command -v gpg >/dev/null 2>&1; then echo "   [ok] gpg"; else echo "   [miss] gpg"; missing=1; fi
  if [ -n "${SAX_GPG_KEYID:-}" ]; then
    echo "   [ok] SAX_GPG_KEYID is set"
  else
    echo "   [warn] SAX_GPG_KEYID unset (needed for init/publish)"
  fi
  local ndeb=0
  if [ -d "$PKG_DIR" ]; then
    ndeb="$(ls "$PKG_DIR"/*.deb 2>/dev/null | wc -l)"
  fi
  echo "   packages in build/packages: $ndeb .deb file(s) (build with: make packages)"
  if [ -f "$KEYRING_FILE" ]; then
    echo "   [ok] archive keyring present"
  else
    echo "   [warn] no archive keyring yet (packages/keyring/README.md)"
  fi
  echo "   distribution: $DIST  repository: $NAME"
  if [ "$missing" -eq 0 ]; then echo "==> Repository host tools present"; fi
  return "$missing"
}

cmd_init() {
  require_aptly
  require_keyid
  cd "$REPO_ROOT"
  step "Initialising aptly repository '$NAME' (distribution $DIST)"
  aptly -config="$APTLY_CONF" init
  aptly -config="$APTLY_CONF" repo create -distribution="$DIST" -component=main "$NAME" \
    || step "Repository '$NAME' already exists (continuing)"
  step "Repository initialised. Next: make packages, then publish."
}

cmd_publish() {
  require_aptly
  require_keyid
  cd "$REPO_ROOT"

  local debs=()
  local d
  if [ -d "$PKG_DIR" ]; then
    for d in "$PKG_DIR"/*.deb; do
      [ -e "$d" ] && debs+=("$d")
    done
  fi
  if [ "${#debs[@]}" -eq 0 ]; then
    err "No .deb packages in $PKG_DIR -- build them first: make packages"
    return 1
  fi

  step "Adding ${#debs[@]} package(s) to repository '$NAME'"
  aptly -config="$APTLY_CONF" repo add "$NAME" "${debs[@]}"

  step "Publishing distribution '$DIST' (signed with key $SAX_GPG_KEYID)"
  aptly -config="$APTLY_CONF" publish repo \
    -distribution="$DIST" -architectures=amd64 \
    -origin="Sayanox OS" -label="Sayanox OS" \
    -gpg-key="$SAX_GPG_KEYID" "$NAME"

  step "Published. Serve packages/repo/aptly-root/public at https://deb.sayanox.org/"
  step "Then set Enabled: yes in overlay/etc/apt/sources.list.d/sayanox.sources"
  step "and install the sayanox-archive-keyring package on clients."
}

usage() {
  cat <<EOF
Usage: $0 {init|publish|check}
  init    - Create the aptly repository (once, needs SAX_GPG_KEYID)
  publish - Add build/packages/*.deb and (re)publish signed metadata
  check   - Verify aptly/gpg/packages/keyring without changing anything
Environment: SAX_GPG_KEYID, SAX_REPO_DIST (trixie), SAX_REPO_NAME (sayanox)
EOF
}

main() {
  case "${1:-}" in
    init)    cmd_init ;;
    publish) cmd_publish ;;
    check)   cmd_check ;;
    *)       usage; exit 1 ;;
  esac
}

main "$@"
