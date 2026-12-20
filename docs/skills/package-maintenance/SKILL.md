---
name: package-maintenance
version: 1.0.0
last_updated: 2026-12-19
one_line_purpose: Maintain vendored PKGBUILDs, dependency pins, and the signed/trusted local package repository.
entry_point: docs/skills/package-maintenance/SKILL.md
category: packages
scope:
  - packages/
  - scripts/packages/
  - repos/
  - containers/builder/
  - renovate.json5
dependencies:
  - docs/SKILL.md
  - docs/packages.md
tags:
  - pacman
  - pkgbuild
  - renovate
  - checksums
description: Repo-specific package inventory, Renovate annotation formats, checksum rules, and local repository build procedure for Kyanite.
---

# Package maintenance skill

Use this skill for PKGBUILD edits, version/checksum updates, local repository builds, the builder container, and `renovate.json5`. Do not edit mkosi profiles or installed system files here.

## Files in this scope

* `packages/arch-bootc-pkgs/{bootc,uupd,shim-signed-bin}/` — bootc host tooling, updater, signed shim.
* `packages/homebrew/{homebrew,brew-proxy}/` — Brew CLI and its proxy helper, with install scripts and preset.
* `packages/umbriel/` — Umbriel pinned by a 40-hex commit.
* `packages/voxtype/{voxtype,voxtype-bin,voxtype-bin-rc,voxtype-git}/` — voxtype packages and channels.
* `packages/{brave-origin-bin,claude-code,opencode-bin}/` — binary CLI/browser packages and their assets.
* `scripts/packages/build-all.sh`, `update-checksums.sh`, `no-updpkgsums` — repository build, checksum refresh, binary exclusion list.
* `containers/builder/{Containerfile,entrypoint.sh}` — reproducible build container.
* `repos/kyanite.conf` — pacman repository definition used by the image build.
* `renovate.json5` — regex managers and merge policy.

## Version and pin annotations

PKGBUILD versions use a comment on the `pkgver` line:

```sh
pkgver=1.2.3 # renovate: datasource=github-tags depName=owner/repo registryUrl=https://github.com
```

`registryUrl` is optional. The Renovate regex manager captures `pkgver`, `datasource`, `depName`, and optional `registryUrl`; use a datasource that matches the upstream metadata source.

Umbriel is pinned by commit and must keep the exact annotation:

```sh
_commit=<40 hex characters> # renovate: datasource=github-commits depName=noctalia-dev/umbriel
```

The matching custom manager uses `versioningTemplate: "gitHash"`.

Quadlet digest pins require the annotation directly above the `Image=` line:

```ini
# renovate: datasource=docker depName=<namespace>/<image>
Image=<namespace>/<image>@sha256:<64 hex characters>
```

## Checksum rules

* Checksums live inline in each PKGBUILD and in `.SRCINFO`; regenerate both with the repository's update script from the verified upstream artifact.
* Binary packages with paired checksums are listed in `scripts/packages/no-updpkgsums`: `voxtype-bin`, `voxtype-bin-rc`, `brave-origin-bin`, `claude-code`, `opencode-bin`, `shim-signed-bin`. Their `renovate.json5` rule sets `automerge: false`; their sums come from upstream signed release manifests, not generic `updpkgsums`.
* `packages/umbriel` is a Git source pinned by its `_commit` with `b2sums=('SKIP')`; integrity comes from the pinned commit.
* **Never invent or estimate a checksum or digest.** If an upstream artifact or its hash cannot be verified, stop and ask a human. A version bump without a verified checksum is not a change.

## Build the repository

```sh
KYANITE_PACKAGES_ROOT=packages/repo \
KYANITE_PACKAGE_ARCH=x86_64 \
just packages
```

`KYANITE_PACKAGES_ROOT` defaults to `packages/repo`; `KYANITE_PACKAGE_ARCH` defaults to `uname -m`, normalized to `x86_64` or `aarch64`. The database is `$KYANITE_PACKAGES_ROOT/$arch/kyanite.db.tar.zst`. `just packages` builds `packages/*/PKGBUILD` with `makepkg`; `scripts/packages/build-all.sh` is the containerized alternative through `containers/builder/` (`KYANITE_USE_BUILDER=1`, `KYANITE_BUILDER_IMAGE`). mkosi binds the result at `/var/cache/kyanite-repo`. The repository is unsigned by design: `repos/kyanite.conf` trusts it with `SigLevel = Optional TrustAll` only because it is local and populated by this repo's scripts. Never point the drop-in at a network mirror or add third-party content to `packages/repo`. `KYANITE_CACHE_ROOT` controls the separate pacman download cache used by `build_scripts/cache/`, not the repository output.

## Verify and document

```sh
just packages
just test
just lint
jq empty renovate.json5
```

Update `docs/packages.md` in the same change. Changes to container digest pins or repository wiring also require `docs/architecture.md`. Renovate changes require the JSON file to remain strict-JSON parseable despite its `.json5` extension.
