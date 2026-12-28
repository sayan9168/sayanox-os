# packages/repo/ — Sayanox APT repository (Phase 2)

The project's own APT repository for `sayanox-*` packages:
`deb.sayanox.org`, managed with aptly + gpg by `build/40-repo.sh`.
Configuration is in `aptly.conf` (aptly data under
`packages/repo/aptly-root/`; publish output in its `public/`).

## Publish (maintainer)

```bash
make packages                                # .deb files in build/packages/
SAX_GPG_KEYID=<id> ./build/40-repo.sh init   # once (packages/keyring/README.md)
SAX_GPG_KEYID=<id> ./build/40-repo.sh publish
# serve packages/repo/aptly-root/public at https://deb.sayanox.org/
```

Clients receive `/etc/apt/sources.list.d/sayanox.sources` from the
live image (shipped disabled until publishing) and the
`sayanox-archive-keyring` package for `Signed-By` verification.
After publishing, flip the sources entry to `Enabled: yes`.

## Hard constraints

- Only `.deb` packages — never a new package format
- Never fork Debian's repos; upstream archives stay intact. This
  repository only adds `sayanox-*` packages on top, and
  `ID_LIKE=debian` keeps third-party repositories working.
- x86_64 (`amd64`) only for now (never ship amd64+arm64 together)

See `docs/ROADMAP.md` Phase 2 for the full plan.
