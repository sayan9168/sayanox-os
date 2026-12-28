# Man Pages (Phase 2–3)

Section 8 (system administration) man pages for `sx` and all eight
`sayanox-*` tools. Sources live in `sayanox/man/*.8`; the generated
`.gz` files ship in `overlay/usr/share/man/man8/` and inside each
tool's `.deb`. Regenerate with `make manpages` — `make check`
fails when a generated page is missing or stale.

| Page               | Tool                    | Source                            |
|--------------------|-------------------------|-----------------------------------|
| sx(8)              | Sayanox OS CLI entrypoint | `sayanox/man/sx.8`              |
| sayanox-fetch(8)   | System information      | `sayanox/man/sayanox-fetch.8`   |
| sayanox-welcome(8) | Welcome screen          | `sayanox/man/sayanox-welcome.8` |
| sayanox-install(8) | Package installer       | `sayanox/man/sayanox-install.8` |
| sayanox-update(8)  | System updater          | `sayanox/man/sayanox-update.8`  |
| sayanox-doctor(8)  | Diagnostics / self-check | `sayanox/man/sayanox-doctor.8`  |
| sayanox-backup(8)  | Backup / restore        | `sayanox/man/sayanox-backup.8`  |
| sayanox-driver(8)  | Driver management       | `sayanox/man/sayanox-driver.8`  |

Each man page documents:
- NAME — one-line description
- SYNOPSIS — usage syntax
- DESCRIPTION — detailed behavior
- OPTIONS — command-line flags
- EXIT STATUS — result codes
- FILES — config/data files used
- SEE ALSO — related tools
- VERSION — Sayanox OS version

All man pages are in English (all-English boot default), ASCII
roff, generated deterministically (`gzip -n`).
