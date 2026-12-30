# sayanox/ — Sayanox language tools (Phases 2-5)

This directory holds the `sayanox-*` system tools written in the
Sayanox language (`.sa`). Per the project's locked decisions:

- Every `sayanox-*` user-facing tool is written in `.sa` — zero
  Python/bash user-facing tools.
- Installed as compiled binaries at `/usr/bin/sx`,
  `/usr/bin/sayanox-*` (.deb packages, `packages/manifest.txt`);
  the `.sa` sources ship alongside at `/usr/lib/sayanox/tools/`
  for self-hosting.
- Stdlib lives at `/usr/lib/sayanox/stdlib` (`sayanox/stdlib/*.sa`).

## Tools (all implemented)

| Tool               | Purpose                          | Source                       |
|--------------------|----------------------------------|------------------------------|
| `sx`               | Main Sayanox CLI entrypoint      | `tools/sx.sa`                |
| `sayanox-fetch`    | System information fetcher       | `tools/sayanox-fetch.sa`     |
| `sayanox-welcome`  | First-boot welcome screen        | `tools/sayanox-welcome.sa`   |
| `sayanox-install`  | Package/system installer helper  | `tools/sayanox-install.sa`   |
| `sayanox-update`   | System update helper             | `tools/sayanox-update.sa`    |
| `sayanox-doctor`   | System diagnostics / self-check  | `tools/sayanox-doctor.sa`    |
| `sayanox-backup`   | System backup/restore helper     | `tools/sayanox-backup.sa`    |
| `sayanox-driver`   | Hardware driver management       | `tools/sayanox-driver.sa`    |
| `sayanox-dev`      | Developer toolchain toggle (Phase 3) | `tools/sayanox-dev.sa`   |
| `sxpkg`            | Package manager frontend (Phase 4) | `tools/sxpkg.sa`         |
| `sayanox-tui`      | Interactive text console (Phase 4) | `tools/sayanox-tui.sa`   |
| `sayanox-dict`     | Offline English-Bengali dictionary (Phase 4) | `tools/sayanox-dict.sa` |
| `sayanox-about`    | About Sayanox OS GUI window (Phase 4) | `tools/sayanox-about.sa` |
| `sayanox-shell`    | Sayanox shell REPL (Phase 5) | `tools/sayanox-shell.sa` |

## Stdlib (`stdlib/`)

Shared helpers, spliced into the tools with textual `use` under
explicit `tx_`/`pr_`/`si_` prefixes (the language module contract):

- `text.sa` — slicing, trimming, searching, field parsing, and
  validation of command words that reach `/bin/sh -c`
- `proc.sa` — `run_command` wrapper, output capture, spawn-and-read
- `sysinfo.sa` — os-release, kernel, uptime, memory, CPU, dpkg count

## Man pages (`man/`)

Section-8 sources `*.8` for `sx`, `sxpkg` and all twelve `sayanox-*` tools. Run
`make manpages` to regenerate `overlay/usr/share/man/man8/*.gz`
(see `docs/MAN_PAGES.md`).

## Build (gen2 lane)

The tools target the **gen2 lane** of the Sayanox compiler
(`sayan9168/sayanox`, `selfhost/gen2`): it compiles `.sa` to C and
provides the full builtin set the tools use (`run_command`,
`exit`, `numstr`, `getenv`, `path_kind`, `spawn`, ...). The
checked-in native anchor (`sxc_native.bin`) implements only the
core builtins, which cannot drive apt/tar.

```bash
git clone https://github.com/sayan9168/sayanox.git ~/sayanox-lang
(cd ~/sayanox-lang && ./sx target gen2)
SAX_LANG_DIR=~/sayanox-lang make packages   # -> build/packages/*.deb
```

`build/30-packages.sh` runs gen2 from the repository root so the
`use "sayanox/stdlib/..."` splice paths resolve, then `cc` builds
the native binaries. `make branding` installs the built `.deb`
packages into the rootfs when they exist.
