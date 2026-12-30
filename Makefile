# Sayanox OS — Makefile (build orchestrator)
#
# Targets mirror the build/ scripts. Run on a Debian 13 build host with root/sudo.
#
#   make phase1      # Phase 0+1 end to end: bootstrap + branding + iso
#   make bootstrap   # Phase 0 — trixie minbase rootfs (mmdebstrap)
#   make branding    # Phase 1 — kernel, live-boot, plymouth, GRUB, SDDM, live user
#   make iso         # Phase 1 — squashfs + GRUB -> sayanox-1.0.0.iso (+ .sha256)
#   make image       # Phase 0 — raw disk image for QEMU (needs kernel/branding)
#   make phase2      # Phase 2 — validate + build the sayanox-* .deb packages
#   make packages    # Phase 2 — gen2-compile the .sa tools -> build/packages/*.deb
#   make repo        # Phase 2 — publish packages to deb.sayanox.org (aptly, needs SAX_GPG_KEYID)
#   make lfs-lab     # Phase 5 — LFS learning-lab host check + plan (never ships)
#   make verify      # Phase 6 — host verification (prereqs + local checks)
#   make manpages    # Regenerate overlay man .gz files from sayanox/man/*.8
#   make check       # Validate scripts + repository files (no root needed)
#   make clean       # Remove generated build artifacts
#

.PHONY: phase1 bootstrap branding iso image phase2 packages repo manpages check clean help lfs-lab verify

SAX_ROOTFS ?= $(CURDIR)/rootfs

help:
	@echo "Sayanox OS build targets:"
	@echo "  phase1     - Phase 0+1 end to end: bootstrap + branding + iso"
	@echo "  bootstrap  - Phase 0: trixie minbase rootfs (build/00-debootstrap.sh)"
	@echo "  branding   - Phase 1: kernel, live-boot, plymouth, GRUB, SDDM, live user (build/10-branding.sh)"
	@echo "  iso        - Phase 1: squashfs + GRUB -> sayanox-1.0.0.iso + .sha256 (build/20-iso.sh)"
	@echo "  image      - Phase 0: raw QEMU disk image (build/00-debootstrap.sh image)"
	@echo "  phase2     - Phase 2 end to end: check + packages"
	@echo "  packages   - Phase 2: build sayanox-* .deb packages (build/30-packages.sh; needs gen2, see SAX_LANG_DIR)"
	@echo "  repo       - Phase 2: publish to deb.sayanox.org via aptly (build/40-repo.sh; needs SAX_GPG_KEYID)"
	@echo "  lfs-lab    - Phase 5: LFS learning-lab prerequisite check + plan (build/50-lfs-lab.sh)"
	@echo "  verify     - Phase 6: host verification (prereqs + local checks; docs/HOST-VERIFICATION.md)"
	@echo "  manpages   - Regenerate overlay man .gz files from sayanox/man/*.8"
	@echo "  check      - Validate shell syntax + repository files (build/check.py)"
	@echo "  clean      - Remove generated build artifacts"

phase1: bootstrap branding iso

bootstrap:
	sudo env SAX_ROOTFS=$(SAX_ROOTFS) ./build/00-debootstrap.sh bootstrap

branding:
	sudo env SAX_ROOTFS=$(SAX_ROOTFS) ./build/10-branding.sh apply

iso:
	sudo env SAX_ROOTFS=$(SAX_ROOTFS) ./build/20-iso.sh iso

image:
	sudo env SAX_ROOTFS=$(SAX_ROOTFS) ./build/00-debootstrap.sh image

phase2: check packages

packages:
	./build/30-packages.sh build

repo:
	./build/40-repo.sh publish

verify:
	./build/60-verify.sh run

manpages:
	@for f in sayanox/man/*.8; do gzip -n -c "$$f" > "overlay/usr/share/man/man8/$$(basename "$$f").gz"; done
	@echo "OK: man pages regenerated in overlay/usr/share/man/man8/"

check:
	@bash -n build/00-debootstrap.sh && echo "OK: build/00-debootstrap.sh"
	@bash -n build/10-branding.sh && echo "OK: build/10-branding.sh"
	@bash -n build/20-iso.sh && echo "OK: build/20-iso.sh"
	@bash -n build/30-packages.sh && echo "OK: build/30-packages.sh"
	@bash -n build/40-repo.sh && echo "OK: build/40-repo.sh"
	@bash -n build/50-lfs-lab.sh && echo "OK: build/50-lfs-lab.sh"
	@bash -n build/60-verify.sh && echo "OK: build/60-verify.sh"
	@bash -n build/70-qemu-smoke.sh && echo "OK: build/70-qemu-smoke.sh"
	@python3 build/check.py

clean:
	rm -rf rootfs image sayanox-1.0.0.iso sayanox-1.0.0.iso.sha256 sayanox-1.0.0.img build/packages build/pkg-stage
