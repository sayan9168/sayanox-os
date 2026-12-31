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

## GitHub Actions publish (maintainer-run)

`.github/workflows/repo.yml` (manual dispatch) builds the packages,
refreshes the public keyring from the `SAX_REPO_GPG_PRIVATE_KEY`
secret, signs with aptly, and pushes the published tree to the
orphan `apt-repo` branch, served at
`https://raw.githubusercontent.com/sayan9168/sayanox-os/apt-repo`
(append `dists/trixie/InRelease` etc. as usual). A custom domain
such as `deb.sayanox.org` can later front the same aptly output —
point its web root at the published tree and update the `URIs:`
line in `overlay/etc/apt/sources.list.d/sayanox.sources`.

## Hard constraints

- Only `.deb` packages — never a new package format
- Never fork Debian's repos; upstream archives stay intact. This
  repository only adds `sayanox-*` packages on top, and
  `ID_LIKE=debian` keeps third-party repositories working.
- x86_64 (`amd64`) only for now (never ship amd64+arm64 together)

See `docs/ROADMAP.md` Phase 2 for the full plan.
