# packages/sxpkg/ — sxpkg package manager frontend (Phase 4, complete)

sxpkg is implemented in Sayanox at `sayanox/tools/sxpkg.sa` and built
into the `sayanox-sxpkg` .deb by `build/30-packages.sh` (installed as
`/usr/bin/sxpkg`, also reachable as `sx pkg`). The old placeholder
stub that used to live here was removed once the real implementation
landed in `sayanox/tools/`.

sxpkg consumes Debian repositories (.deb format only — no new package
format) and never touches the Debian archives configuration.

Hard constraints:
- .deb only — never a new package format
- Never fork Debian's repos; upstream archives stay intact
- ID_LIKE=debian mandatory — third-party .deb repositories keep working

See `sayanox/tools/sxpkg.sa`, `sayanox/man/sxpkg.8` and
`docs/ROADMAP.md` Phase 4.
