#!/usr/bin/env bash
#
# build/70-qemu-smoke.sh — Sayanox OS Phase 6: automated QEMU boot tests
#
# Boots an ISO in QEMU and requires the serial console to reach a
# boot target (multi-user/graphical) or a login prompt. Used by the
# Build ISO workflow (.github/workflows/iso.yml) and runnable on a
# host with qemu-system-x86_64 (+ xorriso; OVMF for uefi/secureboot).
#
# Modes:
#   direct      ISO kernel+initrd via -kernel/-initrd (fast smoke)
#   safe        direct boot with nomodeset appended (safe-graphics)
#   text        direct boot with systemd.unit=multi-user.target
#   bios        SeaBIOS -> GRUB on the ISO (firmware GRUB path)
#   uefi        OVMF       -> GRUB on the ISO (firmware GRUB path)
#   secureboot  OVMF-with-keys -> signed shim chain (SAX_SECURE_BOOT ISO);
#               also verifies BOOTX64.EFI with sbverify when present
#
# Usage:
#   ./build/70-qemu-smoke.sh <mode> <iso> <workdir>
#
# Environment:
#   SAX_QEMU_TIMEOUT   Seconds to poll for success (default 600)
#   SAX_QEMU_MEMORY    VM RAM in MiB (default 3072)
#   SAX_QEMU_SMP       vCPUs (default 2)
#   SAX_OVMF_CODE / SAX_OVMF_VARS   Explicit firmware paths (override)
#   SAX_QEMU_SCREENDUMP=1           Also grab <mode>.ppm via the QEMU
#                                   monitor once boot succeeds
#
# Logs land in <workdir>/<mode>.log (+ ANSI-stripped <mode>.plain.log).

set -uo pipefail

MODE="${1:-}"
ISO="${2:-}"
WORKDIR="${3:-qemu-logs}"
TIMEOUT="${SAX_QEMU_TIMEOUT:-600}"
MEMORY="${SAX_QEMU_MEMORY:-3072}"
SMP="${SAX_QEMU_SMP:-2}"

step() { echo "==> qemu-smoke[$MODE]: $*"; }
err()  { echo "!! qemu-smoke[$MODE]: $*" >&2; }

usage() {
  echo "Usage: $0 <direct|safe|text|bios|uefi|secureboot> <iso> <workdir>" >&2
  exit 2
}

case "$MODE" in
  direct|safe|text|bios|uefi|secureboot) ;;
  *) usage ;;
esac
[ -n "$ISO" ] && [ -f "$ISO" ] || { err "ISO not found: ${ISO:-<unset>}"; exit 2; }
command -v qemu-system-x86_64 >/dev/null 2>&1 || { err "qemu-system-x86_64 not found"; exit 2; }

mkdir -p "$WORKDIR"
RAW_LOG="$WORKDIR/$MODE.log"
PLAIN_LOG="$WORKDIR/$MODE.plain.log"
rm -f "$RAW_LOG" "$PLAIN_LOG"

# ---------------------------------------------------------------- helpers
strip_log() {
  sed 's/\x1b\[[0-9;]*m//g' "$1" 2>/dev/null || true
}

boot_reached() {
  strip_log "$RAW_LOG" | grep -q "Reached target multi-user.target" && return 0
  strip_log "$RAW_LOG" | grep -q "Reached target graphical.target" && return 0
  strip_log "$RAW_LOG" | grep -q "login:" && return 0
  return 1
}

find_fw() {
  local f
  for f in "$@"; do
    if [ -f "$f" ]; then printf '%s' "$f"; return 0; fi
  done
  return 1
}

stop_vm() {
  local pid="$1" i
  kill "$pid" 2>/dev/null || true
  for i in $(seq 1 10); do
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
  done
  kill -9 "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
}

run_vm() {
  # $@ = extra qemu args; uses the globals MODE/ISO/RAW_LOG.
  # SAX_QEMU_SCREENDUMP=1: expose a human-monitor unix socket and,
  # once the boot signal is seen, grab a PPM screendump of the VGA
  # console to $WORKDIR/<mode>.ppm (best effort; never fails boot).
  local mon_args="-monitor none" mon_sock="" shot_file=""
  if [ -n "${SAX_QEMU_SCREENDUMP:-}" ]; then
    mon_sock="$WORKDIR/.monitor-$MODE.sock"
    mon_args="-monitor unix:$mon_sock,server,nowait"
    shot_file="$(cd "$WORKDIR" && pwd)/$MODE.ppm"
    rm -f "$mon_sock" "$shot_file"
  fi
  step "starting QEMU (timeout ${TIMEOUT}s, log: $RAW_LOG)"
  qemu-system-x86_64 \
    -m "$MEMORY" -smp "$SMP" -cpu max \
    -display none -serial "file:$RAW_LOG" $mon_args -no-reboot \
    "$@" &
  local qpid=$!
  local waited=0 boot_ok=0
  while [ "$waited" -lt "$TIMEOUT" ]; do
    if boot_reached; then
      step "boot signal seen after ~${waited}s"
      boot_ok=1
      break
    fi
    if ! kill -0 "$qpid" 2>/dev/null; then
      step "guest exited after ~${waited}s"
      break
    fi
    sleep 5
    waited=$((waited + 5))
  done
  if [ "$boot_ok" = "1" ] && [ -n "$shot_file" ]; then
    python3 - "$mon_sock" "$shot_file" <<'PYEOF' || step "[warn] screendump failed (continuing)"
import socket, sys, time
sock_path, out_path = sys.argv[1], sys.argv[2]
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(10)
s.connect(sock_path)
time.sleep(0.5)
try:
    s.recv(65536)
except Exception:
    pass
s.sendall(f"screendump {out_path}\n".encode())
time.sleep(2.0)
s.close()
PYEOF
    [ -s "$shot_file" ] && step "screendump: $shot_file" || step "[warn] no screendump produced (continuing)"
  fi
  stop_vm "$qpid"
  strip_log "$RAW_LOG" > "$PLAIN_LOG" || true
  echo "----- $PLAIN_LOG (head) -----"
  head -30 "$PLAIN_LOG" 2>/dev/null || true
  echo "----- $PLAIN_LOG (tail) -----"
  tail -40 "$PLAIN_LOG" 2>/dev/null || true
  if grep -q "Reached target multi-user.target" "$PLAIN_LOG" 2>/dev/null; then
    step "BOOT OK: multi-user target reached"; return 0
  fi
  if grep -q "Reached target graphical.target" "$PLAIN_LOG" 2>/dev/null; then
    step "BOOT OK: graphical target reached"; return 0
  fi
  if grep -q "login:" "$PLAIN_LOG" 2>/dev/null; then
    step "BOOT OK: login prompt reached"; return 0
  fi
  err "BOOT FAILED: no boot target or login prompt in $PLAIN_LOG"
  return 1
}

# ------------------------------------------------------------------- modes
case "$MODE" in
  direct|safe|text)
    command -v xorriso >/dev/null 2>&1 || { err "xorriso needed for direct modes"; exit 2; }
    EXTRACT="$WORKDIR/extract-$MODE"
    mkdir -p "$EXTRACT"
    xorriso -osirrox on -indev "$ISO" -extract /live/vmlinuz "$EXTRACT/vmlinuz" >/dev/null
    xorriso -osirrox on -indev "$ISO" -extract /live/initrd.img "$EXTRACT/initrd.img" >/dev/null
    APPEND="boot=live components username=sayanox hostname=sayanox console=tty0 console=ttyS0,115200n8"
    case "$MODE" in
      safe) APPEND="$APPEND nomodeset" ;;
      text) APPEND="$APPEND systemd.unit=multi-user.target" ;;
    esac
    run_vm -machine accel=kvm:tcg \
      -kernel "$EXTRACT/vmlinuz" -initrd "$EXTRACT/initrd.img" \
      -append "$APPEND" \
      -cdrom "$ISO" -boot order=d
    ;;
  bios)
    run_vm -machine accel=kvm:tcg \
      -cdrom "$ISO" -boot order=d
    ;;
  uefi|secureboot)
    if [ "$MODE" = "secureboot" ]; then
      CODE="${SAX_OVMF_CODE:-$(find_fw \
        /usr/share/OVMF/OVMF_CODE_4M.secboot.fd \
        /usr/share/OVMF/OVMF_CODE.secboot.fd \
        /usr/share/OVMF/OVMF_CODE_4M.ms.fd \
        /usr/share/edk2-ovmf/x64/OVMF_CODE.secboot.fd || true)}"
      VARS_TMPL="${SAX_OVMF_VARS:-$(find_fw \
        /usr/share/OVMF/OVMF_VARS_4M.secboot.fd \
        /usr/share/OVMF/OVMF_VARS.secboot.fd \
        /usr/share/OVMF/OVMF_VARS_4M.ms.fd \
        /usr/share/edk2-ovmf/x64/OVMF_VARS.secboot.fd || true)}"
      if [ -z "$CODE" ] || [ -z "$VARS_TMPL" ]; then
        err "Secure Boot OVMF firmware (with enrolled keys) not found -- install the ovmf package"
        exit 2
      fi
      # Verify the ISO's EFI bootloader carries a Microsoft signature
      # (Debian's signed shim) when sbverify is available. The shim
      # lives inside the FAT efi.img on the ISO, so extract the image
      # first and copy BOOTX64.EFI out with mtools.
      if command -v xorriso >/dev/null 2>&1 && command -v sbverify >/dev/null 2>&1 \
         && command -v mcopy >/dev/null 2>&1; then
        EFI_DIR="$WORKDIR/efi-check"
        mkdir -p "$EFI_DIR"
        if xorriso -osirrox on -indev "$ISO" \
             -extract /efi.img "$EFI_DIR/efi.img" >/dev/null 2>&1 \
           && mcopy -i "$EFI_DIR/efi.img" ::/EFI/BOOT/BOOTX64.EFI \
                "$EFI_DIR/BOOTX64.EFI" >/dev/null 2>&1 \
           && [ -s "$EFI_DIR/BOOTX64.EFI" ]; then
          step "sbverify --list on ISO BOOTX64.EFI:"
          sbverify --list "$EFI_DIR/BOOTX64.EFI" > "$EFI_DIR/sbverify.txt" 2>&1 || true
          cat "$EFI_DIR/sbverify.txt"
          if grep -qi "microsoft" "$EFI_DIR/sbverify.txt"; then
            step "BOOTX64.EFI carries a Microsoft signature"
          else
            err "BOOTX64.EFI has no Microsoft signature in sbverify output"
            exit 1
          fi
        else
          err "No EFI/BOOT/BOOTX64.EFI inside ISO efi.img (build with SAX_SECURE_BOOT=1)"
          exit 1
        fi
      fi
    else
      CODE="${SAX_OVMF_CODE:-$(find_fw \
        /usr/share/OVMF/OVMF_CODE_4M.fd \
        /usr/share/OVMF/OVMF_CODE.fd \
        /usr/share/edk2-ovmf/x64/OVMF_CODE.fd || true)}"
      VARS_TMPL="${SAX_OVMF_VARS:-$(find_fw \
        /usr/share/OVMF/OVMF_VARS_4M.fd \
        /usr/share/OVMF/OVMF_VARS.fd \
        /usr/share/edk2-ovmf/x64/OVMF_VARS.fd || true)}"
      if [ -z "$CODE" ] || [ -z "$VARS_TMPL" ]; then
        err "OVMF firmware not found -- install the ovmf package"
        exit 2
      fi
    fi
    VARS_COPY="$WORKDIR/OVMF_VARS-$MODE.fd"
    cp "$VARS_TMPL" "$VARS_COPY"
    step "firmware CODE=$CODE VARS=$VARS_TMPL"
    run_vm -machine q35,accel=kvm:tcg \
      -drive "if=pflash,format=raw,readonly=on,file=$CODE" \
      -drive "if=pflash,format=raw,file=$VARS_COPY" \
      -cdrom "$ISO" -boot order=d
    ;;
esac
