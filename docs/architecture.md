# Architecture

Kyanite is a set of mkosi definitions that build Arch Linux bootc images. The design separates the image definition (mkosi), the vendored package sources (`packages/`), the payload trees copied into the image (`mkosi.extra/` and per-profile `mkosi.extra/`), and the verification harness (`tests/`). Every module has one owner and one place in this document; see [AGENTS.md](../AGENTS.md) for the scope table.

## Modules

| Module | Paths | Responsibility |
| --- | --- | --- |
| mkosi core | `mkosi.conf`, `mkosi.conf.d/` | Root image identity (`kyanite`), shared settings, build-time local repository wiring (`10-local-repo.conf`), base config. Payload trees are discovered by mkosi, not listed here. |
| Profiles | `mkosi.profiles/base/`, `mkosi.profiles/workstation/` (including `mkosi.profiles/workstation/mkosi.extra/`), `mkosi.profiles/bootc/` | `base` host image, `workstation` desktop image and its profile-only payload, and the bootc deployment profile. Image IDs: `kyanite-base`, `kyanite-workstation`. |
| bootc scripts | `build_scripts/bootc/ostree-layout.sh`, `dracut-config.sh`, `verify-initramfs.sh`, `mkosi.profiles/bootc/mkosi.postinst.chroot` | ComposeFS/ostree layout, initramfs configuration and verification, in-chroot install work. |
| Package repository | `packages/`, `scripts/packages/`, `repos/kyanite.conf` | Vendored PKGBUILDs, checksums, repository build and local pacman repository definition. |
| Builder image | `containers/builder/Containerfile`, `entrypoint.sh` | Reproducible container used to build packages independent of the host. |
| Cache helpers | `build_scripts/cache/setup-pacman-cache.sh`, `sync-pacman-cache.sh` | Prepare and refresh the pacman cache used during builds. |
| Payload trees | `mkosi.extra/`, `mkosi.profiles/<profile>/mkosi.extra/` | Files copied into the image root by mkosi's automatic tree discovery: just recipes and completions, Brew/Flatpak preinstall hooks, desktop skeleton and configs. No `ExtraTrees=` entries are used for payload. |
| Quadlets | `mkosi.extra/etc/containers/systemd/` (`ubuntu.container`, `fedora.container`, `centos.container`), `mkosi.extra/etc/containers/policy.json`, `mkosi.extra/etc/containers/registries.d/kyanite.yaml` | Declarative container services, image trust policy, registry configuration; installed as part of the auto-discovered `mkosi.extra/` tree. |
| CI and tests | `tests/bats/`, `tests/pytest/`, `tests/e2e/`, `.github/workflows/`, `Justfile` | BATS/pytest/QEMU E2E checks, CI jobs (builder image and package repository before image builds), and the `just build|packages|test|lint|clean` interface. |

## Build flow

```mermaid
flowchart TD
    CI[CI: build builder image, then just packages before image builds] --> BK["containers/builder/Containerfile<br/>KYANITE_USE_BUILDER=1, KYANITE_BUILDER_IMAGE"]
    BK --> B
    P[PKGBUILDs under packages/] --> B["just packages -> scripts/packages/build-all.sh"]
    B --> R["KYANITE_PACKAGES_ROOT/$arch/kyanite.db.tar.zst<br/>local trusted repository"]
    R --> W["mkosi.conf.d/10-local-repo.conf<br/>SandboxTrees (build-time only): packages/repo at /var/cache/kyanite-repo,<br/>repos/kyanite.conf at /etc/pacman.d/kyanite.conf,<br/>pacman cache via KYANITE_CACHE_ROOT"]
    C[mkosi.conf + mkosi.conf.d/00-base.conf] --> W
    E["Auto-discovered payload trees copied into image root:<br/>mkosi.extra:/<br/>mkosi.profiles/workstation/mkosi.extra:/ (workstation only)"] --> PR
    W --> PR{profile}
    PR -->|base| BI[kyanite-base]
    PR -->|workstation| WI[kyanite-workstation]
    PR -->|bootc + postinst.chroot| BS[build_scripts/bootc/*]
    BS --> L["ComposeFS/ostree layout + dracut initramfs"]
    L --> BI
    L --> WI
    BI --> O[mkosi.output/]
    WI --> O
    O --> T["just check / just test / just lint<br/>cat-config, BATS, pytest, bootc lint"]
    T --> G[ghcr.io/huntedraven7/kyanite]
    K[build_scripts/cache/* via KYANITE_CACHE_ROOT] --> W
```

mkosi automatically discovers `mkosi.extra/` at the root and `mkosi.profiles/<profile>/mkosi.extra/` for each profile and copies them into the image root; no `ExtraTrees=` entries are needed. `SandboxTrees` remain build-time only: `packages/repo` and `repos/kyanite.conf` are bound through `mkosi.conf.d/10-local-repo.conf`, and the pacman download cache is supplied by `build_scripts/cache/setup-pacman-cache.sh`. Payload trees never travel through `SandboxTrees`.

Deployable images combine a workload profile with the `bootc` profile: the validated combinations are `base,bootc` and `workstation,bootc` (CI checks both with `mkosi cat-config profile=<combination>`). `just build base` and `just build workstation` are the supported build interfaces. In CI the package build stage (`just packages`, using the builder image) precedes the image build stage; build artifacts are generated and ignored, and are never edited in place or committed.

## Boot flow

1. Firmware loads the bootloader entry created for the deployment; the kernel and dracut-generated initramfs (`build_scripts/bootc/dracut-config.sh`) start.
2. bootc mounts the current deployment through ComposeFS, with backing files verified by fs-verity. `/` is read-only; persistent state lives in `/etc` and `/var`.
3. systemd starts the default target. Presets enable the Kyanite preinstall units:
   * `kyanite-flatpak-preinstall.service` (system unit) applies `usr/share/flatpak/preinstall.d/*.preinstall` with `usr/share/kyanite/flatpak/remotes.sh`. Its `ExecCondition` skips it where `flatpak preinstall` is unavailable; `usr/share/kyanite/flatpak/mask-without-preinstall.conf` is an optional drop-in for hosts that must disable the unit entirely.
   * `kyanite-brew-preinstall.service` (user unit) applies the Brewfiles in `usr/share/kyanite/homebrew/preinstall.d/` via `usr/libexec/kyanite-brew-preinstall`.
   Both are idempotent, ordered after networking, and log to the journal; failures do not block boot.
4. The systemd quadlet generator turns `mkosi.extra/etc/containers/systemd/*.container` into service units; container images are digest-pinned and pulled under the policy in `mkosi.extra/etc/containers/policy.json`.
5. Updates arrive as new OCI images from `ghcr.io/huntedraven7/kyanite`. bootc stages a new deployment; the next boot uses it, and the preinstall services converge user state again.

## ComposeFS layout

Conceptual layout produced by `build_scripts/bootc/ostree-layout.sh` (the script owns the exact paths):

```text
/ostree/repo/objects/...                 content-addressed backing files (fs-verity)
/ostree/deploy/kyanite/deploy/<commit>.0/  deployment root
    composefs metadata                  -> backing objects in /ostree/repo/objects
    etc/                                writable configuration
    var/                                writable application/user state
/boot/...                               bootloader entries and kernel/initramfs
```

The root is immutable and reproduced from the image; only `/etc` and `/var` are writable. The bootc post-install moves the pacman database from `/var/lib/pacman` to `/usr/lib/sysimage/pacman` and sets `DBPath` accordingly; `/usr/lib/tmpfiles.d/kyanite-home.conf` carries the compatibility rule `L /var/lib/pacman - - - - ../../usr/lib/sysimage/pacman` so the old path resolves back to the immutable database without storing mutable state in `/var`. `build_scripts/bootc/verify-initramfs.sh` checks that the generated initramfs matches the layout. Scripts take the target root through `KYANITE_SYSROOT` and the ComposeFS enable flag through `KYANITE_COMPOSEFS`; neither value is hard-coded, and no deployment is hand-edited.

## Package update flow

```mermaid
flowchart LR
    A["# renovate: annotation in PKGBUILD / quadlet"] --> B[Renovate PR]
    B --> C{binary package with paired checksum?}
    C -->|yes| D[automerge: false; human verifies artifact + checksums]
    C -->|no, digest only| E[automerge: true]
    D --> F[scripts/packages/update-checksums.sh updates PKGBUILD + .SRCINFO]
    E --> G[just packages rebuilds repository]
    F --> G
    G --> H["just build base / workstation + just test"]
    H --> I[publish to ghcr.io/huntedraven7/kyanite]
```

Arch package version bumps are grouped into one PR. Binary packages with paired checksums are never auto-merged; new checksums come only from verified upstream artifacts, never from invented values. CI builds the builder image first and runs `just packages` to populate `packages/repo` before it builds images. The local repository is unsigned by design and trusted only through the local-only `repos/kyanite.conf` drop-in (`Optional TrustAll`); see [packages.md](packages.md) for the inventory, trust boundary, and Renovate rules.

## Environment variable contracts

These names are part of the repository interface. Renaming one requires a change to this table, the affected scripts, `AGENTS.md`'s doc-update table, and a human breakage gate.

| Variable | Meaning | Set by | Consumed by |
| --- | --- | --- | --- |
| `KYANITE_SYSROOT` | Absolute path to the target sysroot tree used by bootc build and verification scripts. Defaults to `/`; non-absolute values are rejected. Treat the tree as read-only input. | mkosi / build wrapper | `build_scripts/bootc/*`, `mkosi.profiles/bootc/mkosi.postinst.chroot` |
| `KYANITE_COMPOSEFS` | ComposeFS toggle, `yes` (default) or `no`; not a path. Controls whether the generated layout enables ComposeFS. | mkosi / build wrapper | `build_scripts/bootc/ostree-layout.sh`, `build_scripts/bootc/dracut-config.sh` |
| `KYANITE_CACHE_ROOT` | Root of the pacman download cache used during builds (default `.cache/pacman`); separate from the built repository. | build caller / `Justfile` | `build_scripts/cache/setup-pacman-cache.sh`, `build_scripts/cache/sync-pacman-cache.sh` |
| `KYANITE_PACKAGES_ROOT` | Output root of the locally built pacman repository. Default `packages/repo`; database at `$KYANITE_PACKAGES_ROOT/$arch/kyanite.db.tar.zst`. | build caller / `Justfile` | `scripts/packages/build-all.sh`, `mkosi.conf.d/10-local-repo.conf` |
| `KYANITE_PACKAGE_ARCH` | Architecture for repository builds, normalized from `uname -m` to `x86_64` or `aarch64` when unset. | build caller | `scripts/packages/build-all.sh` |
| `KYANITE_USE_BUILDER` | `1` builds packages in `containers/builder/`; unset or `0` builds directly on the host. | build caller / CI | `scripts/packages/build-all.sh` |
| `KYANITE_BUILDER_IMAGE` | Builder image tag used when `KYANITE_USE_BUILDER=1`; defaults to `kyanite-builder` (CI uses `localhost/kyanite-builder:ci`). | build caller / CI | `scripts/packages/build-all.sh` |
| `IMAGE_FULL` | Image passed to bootc container lint. Defaults to `ghcr.io/huntedraven7/kyanite-base:latest`. | build caller | `Justfile` `lint` and `_bootc` recipes |

Scripts must read these variables rather than assuming fixed locations. Generated directories (`mkosi.output/`, `mkosi.cache/`, `mkosi.tools/`, `mkosi.builddir/`, `.cache/`, `packages/repo/`) are ignored by git and by Renovate.

## Homelab

A server-oriented `homelab` profile is a possible future direction, documented in [homelab.md](homelab.md). It is not implemented and no `mkosi.profiles/homelab` directory exists.
