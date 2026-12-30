#!/usr/bin/env bash
#
# build/30-packages.sh — Sayanox OS Phase 2
# Build the sayanox-* .deb packages from the Sayanox (.sa) tools.
#
# Toolchain (gen2 lane of github.com/sayan9168/sayanox):
#   gen2 compiles .sa -> C, cc compiles C -> /usr/bin/<tool>.
#   The gen2 lane provides the full builtin set the tools use
#   (run_command, exit, numstr, getenv, path_kind, spawn, ...).
#
# Get the compiler once (Debian build host):
#   git clone https://github.com/sayan9168/sayanox.git ~/sayanox-lang
#   (cd ~/sayanox-lang && ./sx target gen2)
#   SAX_LANG_DIR=~/sayanox-lang make packages
#
# Usage:
#   ./build/30-packages.sh build   # build all .deb packages -> build/packages/
#   ./build/30-packages.sh check   # verify compiler + sources (no build)
#
# Environment:
#   SAX_GEN2       Path to the gen2 compiler binary (wins over SAX_LANG_DIR)
#   SAX_LANG_DIR   Sayanox language checkout (gen2: $SAX_LANG_DIR/selfhost/gen2)
#   SAX_CC         C compiler (default: cc)
#   SAX_VERSION    Package version (default: 1.0.0, cf. packages/manifest.txt)
#
# Package layout per tool (sayanox-<name>):
#   /usr/bin/<name>                       compiled binary
#   /usr/lib/sayanox/tools/<name>.sa      the .sa source (self-hosting)
#   /usr/share/man/man8/<name>.8.gz       man page (from overlay/)
#   /usr/share/doc/<name>/copyright       license
# sayanox-sx is the sx.sa dispatcher -> /usr/bin/sx.
# sayanox-stdlib ships sayanox/stdlib/*.sa -> /usr/lib/sayanox/stdlib/.
# sayanox-archive-keyring is built only when the signing keyring exists
# (packages/keyring/README.md).
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
VERSION="${SAX_VERSION:-1.0.0}"
OUT_DIR="$REPO_ROOT/build/packages"
STAGE_DIR="$REPO_ROOT/build/pkg-stage"
CC="${SAX_CC:-cc}"
MAINTAINER="Sayan Mahata <sayan9168@users.noreply.github.com>"

step() { echo "==> $*"; }
err()  { echo "!! $*" >&2; }

find_gen2() {
  if [ -n "${SAX_GEN2:-}" ]; then
    printf '%s' "$SAX_GEN2"
  elif [ -n "${SAX_LANG_DIR:-}" ] && [ -x "$SAX_LANG_DIR/selfhost/gen2" ]; then
    printf '%s' "$SAX_LANG_DIR/selfhost/gen2"
  fi
}

require_build_tools() {
  GEN2_BIN="$(find_gen2)"
  if [ -z "$GEN2_BIN" ] || [ ! -x "$GEN2_BIN" ]; then
    err "gen2 compiler not found. Build it from the Sayanox language repo:"
    err "  git clone https://github.com/sayan9168/sayanox.git ~/sayanox-lang"
    err "  (cd ~/sayanox-lang && ./sx target gen2)"
    err "then run: SAX_LANG_DIR=~/sayanox-lang ./build/30-packages.sh build"
    err "(or set SAX_GEN2=/path/to/gen2)"
    return 1
  fi
  command -v "$CC" >/dev/null 2>&1 || { err "C compiler not found: $CC (set SAX_CC)"; return 1; }
  command -v dpkg-deb >/dev/null 2>&1 || { err "dpkg-deb not found (Debian/Ubuntu: dpkg-dev)"; return 1; }
}

write_control() {
  # $1 stage dir, $2 package, $3 section, $4 depends (may be empty),
  # $5 one-line description, $6 long description (no leading space)
  local dir="$1" pkg="$2" section="$3" depends="$4" desc="$5" long="$6"
  {
    echo "Package: $pkg"
    echo "Version: $VERSION"
    echo "Section: $section"
    echo "Priority: optional"
    echo "Architecture: amd64"
    echo "Maintainer: $MAINTAINER"
    if [ -n "$depends" ]; then echo "Depends: $depends"; fi
    echo "Description: $desc"
    echo " $long"
  } > "$dir/DEBIAN/control"
}

tool_desc() {
  case "$1" in
    fetch)   echo "System information fetcher" ;;
    welcome) echo "First-boot welcome screen" ;;
    install) echo "Package/system install helper" ;;
    update)  echo "System update helper" ;;
    doctor)  echo "System diagnostics / self-check" ;;
    backup)  echo "System backup/restore helper" ;;
    driver)  echo "Hardware driver management" ;;
    dev)     echo "Developer toolchain toggle" ;;
    tui)     echo "Interactive text console" ;;
    dict)    echo "Offline English-Bengali dictionary" ;;
    wiki)    echo "Offline Bengali-first mini-encyclopedia" ;;
    notes)   echo "Simple offline personal notes" ;;
    calc)    echo "Arithmetic expression calculator" ;;
    about)   echo "About Sayanox OS (GUI window)" ;;
    shell)   echo "Sayanox shell (interactive REPL)" ;;
  esac
}

tool_long() {
  case "$1" in
    fetch)   echo "Prints OS, kernel, uptime, memory, CPU, packages, user, shell and locale. Written in Sayanox (.sa)." ;;
    welcome) echo "Prints the Sayanox OS welcome text; run by sayanox-welcome.service on first boot." ;;
    install) echo "Installs .deb packages with apt-get. Only .deb format -- never a new package format." ;;
    update)  echo "Runs apt-get update and apt-get -y upgrade." ;;
    doctor)  echo "Checks OS identity (ID_LIKE=debian), Sayanox installation, locale, hostname, GRUB theme, network and privileges." ;;
    backup)  echo "Creates and restores tar.gz backups of /etc, /usr/lib/sayanox and /var/lib/dpkg." ;;
    driver)  echo "Lists loaded modules and firmware; installs/removes driver packages with apt-get." ;;
    dev)     echo "Toggles the developer toolchain (build-essential + git) via apt-get: on, off, status. Phase 3." ;;
    tui)     echo "Interactive text console over fetch/doctor/update/backup/dev. Written in Sayanox (.sa). Phase 4." ;;
    dict)    echo "Offline English-Bengali dictionary lookup against /usr/share/sayanox/dict/bn-en.txt. Written in Sayanox (.sa). Phase 4." ;;
    wiki)    echo "Offline Bengali-first mini-encyclopedia; articles in /usr/share/sayanox/wiki/bn.txt. Written in Sayanox (.sa)." ;;
    notes)   echo "Simple offline personal notes in ~/.sayanox/notes (add/list/read/search/del). Written in Sayanox (.sa)." ;;
    calc)    echo "Arithmetic expression calculator (+ - * / % parentheses, decimals). Written in Sayanox (.sa)." ;;
    about)   echo "Graphical About window (Qt6 QML generated by the tool, run with qmlscene6). Written in Sayanox (.sa). Phase 4." ;;
    shell)   echo "Interactive Sayanox shell: native cd/help/clear/exit builtins, other lines run through /bin/sh. Written in Sayanox (.sa). Phase 5." ;;
  esac
}

build_tool_pkg() {
  # $1 package, $2 source base (sayanox/tools/$2.sa), $3 installed binary
  # name, $4 section, $5 depends, $6 description, $7 long description
  local pkg="$1" src="$2" bin="$3"
  local stage="$STAGE_DIR/$pkg"
  rm -rf "$stage"
  mkdir -p "$stage/DEBIAN" "$stage/usr/bin" "$stage/usr/lib/sayanox/tools" \
           "$stage/usr/share/man/man8" "$stage/usr/share/doc/$pkg"

  step "Building $pkg $VERSION"
  ( cd "$REPO_ROOT" && "$GEN2_BIN" "sayanox/tools/$src.sa" "$stage/$pkg.c" )
  "$CC" -std=gnu11 -O2 -o "$stage/usr/bin/$bin" "$stage/$pkg.c" -lm
  rm -f "$stage/$pkg.c"
  if command -v strip >/dev/null 2>&1; then strip "$stage/usr/bin/$bin"; fi

  cp "$REPO_ROOT/sayanox/tools/$src.sa" "$stage/usr/lib/sayanox/tools/$src.sa"
  cp "$REPO_ROOT/overlay/usr/share/man/man8/$bin.8.gz" "$stage/usr/share/man/man8/$bin.8.gz"
  cp "$REPO_ROOT/LICENSE" "$stage/usr/share/doc/$pkg/copyright"
  # Optional $8: extra file "path/in/repo:/dest/in/package" (e.g. dict data).
  if [ -n "${8:-}" ]; then
    local extra_src="${8%%:*}"
    local extra_dst="${8##*:}"
    mkdir -p "$stage$(dirname "$extra_dst")"
    cp "$REPO_ROOT/$extra_src" "$stage$extra_dst"
  fi
  write_control "$stage" "$pkg" "$4" "$5" "$6" "$7"
  dpkg-deb --build --root-owner-group "$stage" "$OUT_DIR/${pkg}_${VERSION}_amd64.deb"
}

build_stdlib_pkg() {
  local stage="$STAGE_DIR/sayanox-stdlib"
  rm -rf "$stage"
  mkdir -p "$stage/DEBIAN" "$stage/usr/lib/sayanox/stdlib" "$stage/usr/share/doc/sayanox-stdlib"
  step "Building sayanox-stdlib $VERSION"
  cp "$REPO_ROOT"/sayanox/stdlib/*.sa "$stage/usr/lib/sayanox/stdlib/"
  cp "$REPO_ROOT/LICENSE" "$stage/usr/share/doc/sayanox-stdlib/copyright"
  write_control "$stage" sayanox-stdlib libs "" \
    "Sayanox standard library (/usr/lib/sayanox/stdlib)" \
    "Shared Sayanox (.sa) helpers spliced into the sayanox-* tools with use: text, proc, sysinfo."
  dpkg-deb --build --root-owner-group "$stage" "$OUT_DIR/sayanox-stdlib_${VERSION}_amd64.deb"
}

build_keyring_pkg() {
  local key="$REPO_ROOT/packages/keyring/usr/share/keyrings/sayanox-archive-keyring.gpg"
  if [ ! -f "$key" ]; then
    step "Skipping sayanox-archive-keyring (no signing key yet -- see packages/keyring/README.md)"
    return 0
  fi
  local stage="$STAGE_DIR/sayanox-archive-keyring"
  rm -rf "$stage"
  mkdir -p "$stage/DEBIAN" "$stage/usr/share/doc/sayanox-archive-keyring"
  step "Building sayanox-archive-keyring $VERSION"
  cp -a "$REPO_ROOT/packages/keyring/usr/." "$stage/usr/"
  cp "$REPO_ROOT/LICENSE" "$stage/usr/share/doc/sayanox-archive-keyring/copyright"
  write_control "$stage" sayanox-archive-keyring misc "" \
    "Sayanox OS APT repository signing keyring" \
    "Installs /usr/share/keyrings/sayanox-archive-keyring.gpg for deb.sayanox.org."
  dpkg-deb --build --root-owner-group "$stage" "$OUT_DIR/sayanox-archive-keyring_${VERSION}_amd64.deb"
}

build_kernel_meta_pkg() {
  # Phase 4: linux-image-sayanox metapackage. The kernel itself stays
  # Debian's (no-fork constraint); this pulls it in under the Sayanox
  # name. A Sayanox-built kernel flavor is Phase 5 work.
  local stage="$STAGE_DIR/linux-image-sayanox"
  rm -rf "$stage"
  mkdir -p "$stage/DEBIAN" "$stage/usr/share/doc/linux-image-sayanox" \
           "$stage/usr/lib/sayanox/kernel"
  step "Building linux-image-sayanox $VERSION (metapackage)"
  cp "$REPO_ROOT/LICENSE" "$stage/usr/share/doc/linux-image-sayanox/copyright"
  cat > "$stage/usr/lib/sayanox/kernel/README.txt" <<'EOF'
linux-image-sayanox is a metapackage: it depends on Debian's
linux-image-amd64 and linux-headers-amd64. The kernel binary is
Debian's until a Sayanox-built kernel flavor lands (Phase 5);
per the no-fork constraint the Debian archives stay untouched.
EOF
  write_control "$stage" linux-image-sayanox kernel "linux-image-amd64, linux-headers-amd64" \
    "Sayanox OS kernel metapackage" \
    "Pulls in Debian's current amd64 kernel and headers under the Sayanox name (Phase 4). The kernel itself stays Debian's per the no-fork constraint; a Sayanox-built flavor is Phase 5 work."
  dpkg-deb --build --root-owner-group "$stage" "$OUT_DIR/linux-image-sayanox_${VERSION}_amd64.deb"
}

cmd_build() {
  require_build_tools
  mkdir -p "$OUT_DIR" "$STAGE_DIR"

  build_stdlib_pkg

  local tool_dep="libc6 (>= 2.36), sayanox-stdlib (= $VERSION)"
  local sx_dep="libc6 (>= 2.36), sayanox-stdlib (= $VERSION)"
  local t
  for t in fetch welcome install update doctor backup driver dev tui dict wiki notes calc about shell; do
    sx_dep="$sx_dep, sayanox-$t (= $VERSION)"
  done
  sx_dep="$sx_dep, sayanox-sxpkg (= $VERSION)"
  build_tool_pkg sayanox-sx sx sx utils "$sx_dep" \
    "Sayanox OS main CLI entrypoint (/usr/bin/sx)" \
    "Dispatches to the sayanox-* tools: fetch, welcome, install, update, doctor, backup, driver, dev, tui, dict, about, shell; pkg runs /usr/bin/sxpkg. Written in Sayanox (.sa)."

  for t in fetch welcome install update doctor backup driver dev tui notes calc about shell; do
    build_tool_pkg "sayanox-$t" "sayanox-$t" "sayanox-$t" utils "$tool_dep" \
      "$(tool_desc "$t")" "$(tool_long "$t")"
  done

  # Phase 4: sxpkg (top-level binary name like sx) and dict (ships data).
  build_tool_pkg sayanox-sxpkg sxpkg sxpkg utils "$tool_dep" \
    "Sayanox OS package manager frontend (/usr/bin/sxpkg)" \
    "Friendly apt front end: search, info, install, remove, list. Written in Sayanox (.sa). Phase 4."
  build_tool_pkg sayanox-dict sayanox-dict sayanox-dict utils "$tool_dep" \
    "$(tool_desc dict)" "$(tool_long dict)" \
    "overlay/usr/share/sayanox/dict/bn-en.txt:/usr/share/sayanox/dict/bn-en.txt"
  build_tool_pkg sayanox-wiki sayanox-wiki sayanox-wiki utils "$tool_dep" \
    "$(tool_desc wiki)" "$(tool_long wiki)" \
    "overlay/usr/share/sayanox/wiki/bn.txt:/usr/share/sayanox/wiki/bn.txt"

  build_kernel_meta_pkg

  build_keyring_pkg

  step "Packages ready in $OUT_DIR:"
  ls -1 "$OUT_DIR"
}

cmd_check() {
  echo "==> Sayanox OS Phase 2 package environment check"
  local missing=0
  local gen2_bin
  gen2_bin="$(find_gen2)"
  if [ -n "$gen2_bin" ] && [ -x "$gen2_bin" ]; then
    echo "   [ok] gen2 compiler: $gen2_bin"
  else
    echo "   [miss] gen2 compiler (set SAX_GEN2 or SAX_LANG_DIR -- see script header)"
    missing=1
  fi
  for c in "$CC" dpkg-deb; do
    if command -v "$c" >/dev/null 2>&1; then echo "   [ok] $c"; else echo "   [miss] $c"; missing=1; fi
  done
  local t
  for t in sx sxpkg sayanox-fetch sayanox-welcome sayanox-install sayanox-update sayanox-doctor sayanox-backup sayanox-driver sayanox-dev sayanox-tui sayanox-dict sayanox-wiki sayanox-notes sayanox-calc sayanox-about sayanox-shell; do
    if [ ! -f "$REPO_ROOT/sayanox/tools/$t.sa" ]; then
      echo "   [miss] sayanox/tools/$t.sa"
      missing=1
    fi
  done
  for f in "$REPO_ROOT"/sayanox/stdlib/*.sa; do
    if [ ! -f "$f" ]; then
      echo "   [miss] sayanox/stdlib/*.sa"
      missing=1
    fi
  done
  if [ "$missing" -eq 0 ]; then echo "==> All tools present"; fi
  return "$missing"
}

usage() {
  cat <<EOF
Usage: $0 {build|check}
  build - Build all sayanox-* .deb packages into build/packages/
  check - Verify gen2 compiler, cc and tool sources
Environment: SAX_GEN2, SAX_LANG_DIR, SAX_CC, SAX_VERSION
EOF
}

main() {
  case "${1:-}" in
    build) cmd_build ;;
    check) cmd_check ;;
    *)     usage; exit 1 ;;
  esac
}

main "$@"
