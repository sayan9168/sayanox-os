# packages/keyring/ — Sayanox archive signing key

The `sayanox-archive-keyring` package installs the public key that
signs the Sayanox APT repository (`deb.sayanox.org`). Clients verify
packages against `/usr/share/keyrings/sayanox-archive-keyring.gpg`
(the `Signed-By` path in
`overlay/etc/apt/sources.list.d/sayanox.sources`).

## Generate the key (maintainer, once)

Use a dedicated archive-signing key (never a personal key):

```bash
gpg --quick-generate-key \
  "Sayanox OS Archive <sayan9168@users.noreply.github.com>" \
  ed25519 sign never
# note the key id from the listing, then:
export SAX_GPG_KEYID=<KEY_ID>
```

## Export the public keyring (safe to commit)

```bash
mkdir -p packages/keyring/usr/share/keyrings
gpg --export "$SAX_GPG_KEYID" \
  > packages/keyring/usr/share/keyrings/sayanox-archive-keyring.gpg
make packages   # builds sayanox-archive-keyring.deb once the .gpg exists
```

The binary public keyring may be committed to git. The **secret key
must never be committed** — keep it on the maintainer's publishing
host (or an offline backup) only. `gpg --batch --pinentry-mode loopback`
in `packages/repo/aptly.conf` lets aptly sign non-interactively when
the agent holds the key.

## Publish flow

```bash
SAX_GPG_KEYID=<KEY_ID> ./build/40-repo.sh init      # once
make packages                                       # .deb files
SAX_GPG_KEYID=<KEY_ID> ./build/40-repo.sh publish   # sign + publish
```

After `https://deb.sayanox.org/` serves the repository: flip
`Enabled: yes` in
`overlay/etc/apt/sources.list.d/sayanox.sources`, install the
`sayanox-archive-keyring` package on clients, and run
`sudo apt update` to verify.

## Status

No key has been generated yet (this is a maintainer secret step and
cannot be done for you). Until then `build/30-packages.sh` skips the
keyring package and the overlay sources entry stays `Enabled: no`.
