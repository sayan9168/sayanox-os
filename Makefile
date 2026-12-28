# Sayanox OS — Makefile (build orchestrator)
#
# Targets mirror the build/ scripts. Run on a Debian 13 build host with root/sudo.
#
#   make phase1      # Phase 0+1 end to end: bootstrap + branding + iso
#   make bootstrap   # Phase 0 — trixie minbase rootfs (mmdebstrap)
#   make branding    # Phase 1 — kernel, live-boot, plymouth, GRUB, SDDM, live user
#   make iso         # Phase 1 — squashfs + GRUB -> sayanox-0.0.1.iso (+ .sha256)
#   make image       # Phase 0 — raw disk image for QEMU (needs kernel/branding)
#   make manpages    # Regenerate overlay sx(8).gz from sayanox/man/sx.8
#   make check       # Validate scripts + repository files (no root needed)
#   make clean       # Remove generated build artifacts
#

.PHONY: phase1 bootstrap branding iso image manpages check clean help

SAX_ROOTFS ?= $(CURDIR)/rootfs

help:
	@echo "Sayanox OS build targets:"
	@echo "  phase1     - Phase 0+1 end to end: bootstrap + branding + iso"
	@echo "  bootstrap  - Phase 0: trixie minbase rootfs (build/00-debootstrap.sh)"
	@echo "  branding   - Phase 1: kernel, live-boot, plymouth, GRUB, SDDM, live user (build/10-branding.sh)"
	@echo "  iso        - Phase 1: squashfs + GRUB -> sayanox-0.0.1.iso + .sha256 (build/20-iso.sh)"
	@echo "  image      - Phase 0: raw QEMU disk image (build/00-debootstrap.sh image)"
	@echo "  manpages   - Regenerate sx(8) .gz from sayanox/man/sx.8"
	@echo "  check      - Validate shell syntax + repository files (build/check.py)"
	@echo "  clean      - Remove generated build artifacts"

phase1: bootstrap branding iso

bootstrap:
	sudo SAX_ROOTFS=$(SAX_ROOTFS) ./build/00-debootstrap.sh bootstrap

branding:
	sudo SAX_ROOTFS=$(SAX_ROOTFS) ./build/10-branding.sh apply

iso:
	sudo SAX_ROOTFS=$(SAX_ROOTFS) ./build/20-iso.sh iso

image:
	sudo SAX_ROOTFS=$(SAX_ROOTFS) ./build/00-debootstrap.sh image

manpages:
	gzip -n -c sayanox/man/sx.8 > overlay/usr/share/man/man8/sx.8.gz
	@echo "OK: overlay/usr/share/man/man8/sx.8.gz regenerated from sayanox/man/sx.8"

check:
	@bash -n build/00-debootstrap.sh && echo "OK: build/00-debootstrap.sh"
	@bash -n build/10-branding.sh && echo "OK: build/10-branding.sh"
	@bash -n build/20-iso.sh && echo "OK: build/20-iso.sh"
	@python3 build/check.py

clean:
	rm -rf rootfs image sayanox-0.0.1.iso sayanox-0.0.1.iso.sha256 sayanox-0.0.1.img
