# Local Kyanite pacman repository

`kyanite.conf` is a pacman drop-in for the Kyanite-owned local repository.
It points at `file:///var/cache/kyanite-repo/$arch`, which mkosi binds to
`packages/repo` from this checkout.

## Trust boundary

`SigLevel = Optional TrustAll` means pacman does not verify package
signatures for this repository. That is intentional only because the
repository is local and populated by this repository's own build scripts:
no remote mirror or third-party content is served through it. Do not reuse
this drop-in for a network-hosted repository, and do not place untrusted
packages in `packages/repo`. Repositories built here are unsigned by design.

## Version pins

Renovate owns version pins in the vendored PKGBUILDs. Keep `pkgver` and
`_commit` comment formats intact so Renovate can update them; do not bump
versions by hand. Checksums for Renovate-managed source recipes are refreshed
by `scripts/packages/update-checksums.sh`. Binary recipes are excluded via
`scripts/packages/no-updpkgsums` because their sums come from upstream signed
release manifests instead of generic `updpkgsums`.
