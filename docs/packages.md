# Packages and the local repository

Packages that Arch does not provide, or that must be pinned independently of Arch's release cadence, are vendored as PKGBUILDs under `packages/`. They are built by `just packages`, which delegates to `scripts/packages/build-all.sh`, into a local pacman repository that the images trust. Never add a package to an image package list without a corresponding vendored source and a doc update.

## Inventory

| Package | Source path | Why it exists |
| --- | --- | --- |
| `bootc` | `packages/arch-bootc-pkgs/bootc/` | bootc host tooling: deploys OCI images as the host root and stages transactional updates. |
| `uupd` | `packages/arch-bootc-pkgs/uupd/` | Unattended update driver for the bootc host update path; vendored so hosts get a consistent, pinned update command. |
| `shim-signed-bin` | `packages/arch-bootc-pkgs/shim-signed-bin/` | Signed UEFI shim binary needed for Secure Boot on Arch bootc hosts; the upstream binary is pinned by checksum (`.install` script installs it). |
| `homebrew` | `packages/homebrew/homebrew/` | Brew CLI used to install and upgrade user command-line tools at boot from `preinstall.d` Brewfiles, rather than baking them into the read-only root. |
| `brew-proxy` | `packages/homebrew/brew-proxy/` | Proxy helper that lets Brew work in the bootc host/network context; installed with its preset and `.install` script. |
| `umbriel-git` | `packages/umbriel/` | Git-sourced Umbriel build, pinned to an exact upstream commit so source snapshots are reproducible. |
| `voxtype channels` | `packages/voxtype/voxtype/`, `voxtype-bin/`, `voxtype-bin-rc/`, `voxtype-git/` | Voice-typing packages and their channel variants, including release-candidate and Git builds; the workstation skeleton ships `etc/skel/.config/voxtype/config.toml` that consumes them. |
| `brave-origin-bin` | `packages/brave-origin-bin/` | Brave browser distributed from its upstream origin repository as a binary artifact, pinned by checksum. |
| `claude-code` | `packages/claude-code/` | Claude CLI used by agent workflows; vendored so the binary is pinned and reproducible across images. |
| `opencode-bin` | `packages/opencode-bin/` | opencode CLI binary, pinned the same way as the other agent tooling. |

The reproducible build container is `containers/builder/{Containerfile,entrypoint.sh}`; the repository definition consumed by mkosi is `repos/kyanite.conf`. The repository build is `scripts/packages/build-all.sh` (invoked by `just packages`); the checksum helpers are `scripts/packages/update-checksums.sh` and `scripts/packages/no-updpkgsums`. The builder image installs `rust` (which provides `cargo`) and `gnupg`, rather than separate `cargo` and `gpg` packages. It also preinstalls the Arch dependencies declared by the vendored recipes, so builds do not need package installation from inside the unprivileged container; only local/AUR-only dependencies take the offline recipe path. When Podman is used, `build-all.sh` passes `--userns keep-id` on each `run` invocation so `makepkg` executes unprivileged as the mapped host user. The builder entrypoint uses passwordless `sudo` only for the pacman database sync; package builds remain unprivileged. CI pre-creates `packages/repo/x86_64` and `packages/repo/aarch64` and marks `packages/` world-writable before mounting the checkout into the builder so the mapped unprivileged user can write build artifacts into the architecture directory. The `uupd` recipe sets `GOFLAGS=-buildvcs=false` because its release tarball has no Git work tree for Go VCS stamping.

## Renovate strategy

`renovate.json5` is strict JSON (it must parse with `jq`) but keeps the `.json5` extension. It extends `config:best-practices` and adds three regex-based custom managers:

| Manager | Matches | Update |
| --- | --- | --- |
| PKGBUILD `pkgver` | `pkgver=<value> # renovate: datasource=<name> depName=<owner/repo> [registryUrl=<url>]` in any `PKGBUILD` | Version bump from the annotated datasource; `registryUrl` is optional. |
| Umbriel commit | `_commit=<40 hex> # renovate: datasource=github-commits depName=noctalia-dev/umbriel` | `gitHash` update via `github-commits` for `noctalia-dev/umbriel`. |
| Quadlet digest | `# renovate: datasource=docker depName=<namespace>/<image>` immediately above `Image=<image>@sha256:<64 hex>` in `*.container`, `*.image`, `*.pod`, `*.kube` | Digest-only update from the Docker datasource. |

Merge policy:

* PKGBUILD version bumps are grouped into one "Arch packages" PR for review.
* Digest-only container image updates are eligible for automerge.
* Binary packages with paired checksums have `automerge: false`; the exact set mirrors `scripts/packages/no-updpkgsums`.
* Generated directories are ignored: `mkosi.output/`, `mkosi.cache/`, `mkosi.tools/`, `mkosi.builddir/`, `.cache/`, `dist/`, `packages/repo/`.

The annotation must sit on the line described above; the manager matches file contents, not just single lines, but the digest comment must be directly above the `Image=` line (blank lines are fine, other directives are not).

## Binary-checksum exclusion rules

* Checksums live inline in each `PKGBUILD` and are mirrored in `.SRCINFO`. Refresh them with `scripts/packages/update-checksums.sh` from verified upstream artifacts only.
* `scripts/packages/no-updpkgsums` lists package directories whose checksums must never be regenerated by generic `updpkgsums`: `packages/voxtype/voxtype-bin`, `packages/voxtype/voxtype-bin-rc`, `packages/brave-origin-bin`, `packages/claude-code`, `packages/opencode-bin`, `packages/arch-bootc-pkgs/shim-signed-bin`. Their sums come from upstream signed release manifests instead.
* `packages/umbriel` is a Git source pinned by a Renovate-managed `_commit` and uses `b2sums=('SKIP')`; its integrity comes from the pinned commit, not a tarball sum.
* **Never invent, estimate, or copy from memory a checksum, digest, or version value.** If upstream verification is unavailable, stop and escalate to a human. A version bump without a verified checksum is rejected.
* Renovate's binary-package rule mirrors the binary exclusions with `automerge: false`; a human must confirm the artifact and checksums before the change lands.
* `.github/workflows/update-checksums.yml` builds `localhost/kyanite-builder:ci` from `containers/builder/Containerfile` and runs `scripts/packages/update-checksums.sh` inside it via `podman run --userns keep-id`. The container is unprivileged because `makepkg` refuses to run as root. Its output is still subject to human review before merge.

## Building the trusted local repository (unsigned by design)

```sh
just packages
```

`just packages` delegates to `scripts/packages/build-all.sh`, which discovers every `PKGBUILD` under `packages/` and writes the repository database to:

```text
$KYANITE_PACKAGES_ROOT/$KYANITE_PACKAGE_ARCH/kyanite.db.tar.zst
```

* `KYANITE_PACKAGES_ROOT` — repository output root; defaults to `packages/repo`.
* `KYANITE_PACKAGE_ARCH` — defaults to a normalized `uname -m` (`x86_64` or `aarch64`).
* `KYANITE_CACHE_ROOT` — pacman download cache used by `build_scripts/cache/`; this is the build cache, not the repository output.
* `KYANITE_USE_BUILDER` — set to `1` to build packages inside `containers/builder/`; unset or `0` builds directly on the host.
* `KYANITE_BUILDER_IMAGE` — builder image tag used when `KYANITE_USE_BUILDER=1`; defaults to `kyanite-builder`.

```sh
KYANITE_USE_BUILDER=1 \
KYANITE_BUILDER_IMAGE=localhost/kyanite-builder:ci \
KYANITE_PACKAGES_ROOT=packages/repo \
KYANITE_PACKAGE_ARCH=x86_64 \
just packages
```

`.github/workflows/ci.yml`, `.github/workflows/build-packages.yml`, and `.github/workflows/build-images.yml` build `localhost/kyanite-builder:ci` from `containers/builder/Containerfile`, then run `KYANITE_USE_BUILDER=1 KYANITE_BUILDER_IMAGE=localhost/kyanite-builder:ci just packages` to generate `packages/repo`. CI does this before `mkosi cat-config` validation and before any image build. The QEMU E2E harness generates the repository in its temporary source tree before building an image; see [testing.md](testing.md).

mkosi consumes the result through `mkosi.conf.d/10-local-repo.conf` and `repos/kyanite.conf`, binding it into the image at `/var/cache/kyanite-repo`. The repository is **unsigned by design**: `repos/kyanite.conf` uses `SigLevel = Optional TrustAll` against the local `file:///var/cache/kyanite-repo/$arch` path. That trust is valid only because the repository is local and populated exclusively by this repo's build scripts. Never point this drop-in at a network mirror, never add third-party content to `packages/repo`, and do not weaken `mkosi.extra/etc/containers/policy.json` or the pacman trust configuration to make an unverified artifact installable.

Verify a repository change with:

```sh
just packages
just test
jq empty renovate.json5
```

Update this document in the same change, plus `docs/architecture.md` if repository wiring or container pins changed.
