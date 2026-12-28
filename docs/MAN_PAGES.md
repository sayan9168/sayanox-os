# Man Pages

Section 8 (system administration) man pages for the `sayanox-*` tools.
`make check` verifies the generated page below is valid and up to date.

Available:
- sx(8) — Sayanox OS main CLI entrypoint — source `sayanox/man/sx.8`,
  generated `overlay/usr/share/man/man8/sx.8.gz` (regenerate: `make manpages`)

Planned with the Phase 2 tools:
- sayanox-fetch(8) — system information fetcher
- sayanox-welcome(8) — first-boot welcome screen
- sayanox-install(8) — package/system install helper
- sayanox-update(8) — system update helper
- sayanox-doctor(8) — system diagnostics / self-check
- sayanox-backup(8) — system backup/restore helper
- sayanox-driver(8) — hardware driver management

Each man page documents:
- NAME — one-line description
- SYNOPSIS — usage syntax
- DESCRIPTION — detailed behavior
- OPTIONS — command-line flags
- FILES — config/data files used
- SEE ALSO — related tools
- BUGS — known issues

All man pages written in English (all-English boot default).
