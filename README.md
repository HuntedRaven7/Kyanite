# Kyanite

Kyanite builds modular, reproducible Arch Linux [bootc](https://github.com/containers/bootc) images with [mkosi](https://github.com/systemd/mkosi). There are two supported profiles: `base` (a minimal, updateable host) and `workstation` (the base plus a desktop session). Images are OCI containers that boot directly on the host, are deployed with ComposeFS, and consume a locally built, trusted pacman repository. User-space command-line tools and desktop applications are installed at boot time by Brew and Flatpak quadlets.

A server-oriented `homelab` profile is a documented future direction only. See [docs/homelab.md](docs/homelab.md); no such profile exists yet.

## Payload layout

`mkosi.extra/` is the shared payload tree: mkosi copies its contents into the image root for every profile. `mkosi.profiles/workstation/mkosi.extra/` holds workstation-only payload and is copied only for the workstation profile. These trees are discovered by mkosi automatically, so no `ExtraTrees=` entries are needed; build-time-only inputs such as the local repository and pacman cache still use `SandboxTrees`.

## Quickstart

Requirements: Linux with `just`, `mkosi`, a container runtime (`podman`), `qemu-system-x86_64`, `bats`, `python3`/`pytest`, and `jq`. See [docs/testing.md](docs/testing.md) for the full host-tool list.

```sh
just packages          # build/refresh the local pacman repository from packages/
just build base        # build the kyanite-base image (profile base,bootc)
just build workstation # build the kyanite-workstation image (profile workstation,bootc)
just check             # validate both profile combinations with mkosi cat-config, then just test
just test              # run BATS + pytest (QEMU E2E is a separate job)
just lint              # run bootc container lint on the built image (IMAGE_FULL overrides it)
just clean             # remove generated build and cache artifacts
```

`just build <profile>` accepts the supported profile names `base` and `workstation`. Run `just packages` first when a PKGBUILD changed, because images consume the built repository rather than rebuilding packages themselves.

## Image outputs

| Profile | Image ID | Purpose |
| --- | --- | --- |
| `base` | `kyanite-base` | Minimal bootc host: kernel, bootloader, package repo trust, update tooling. |
| `workstation` | `kyanite-workstation` | `base` plus desktop session, graphics stack, and user application bootstrap. |

Images are produced under the mkosi output directory and are published to `ghcr.io/huntedraven7/kyanite`. The root image ID is `kyanite`; the profile variants are the image IDs above. Every image is a standard OCI artifact: it can be pushed to a registry, pulled by bootc, and used for in-place transactional host updates.

## ComposeFS

bootc deployments use ComposeFS: the root filesystem is described by a small metadata image that points at immutable, content-addressed backing files verified with fs-verity. The running root is therefore read-only and reproducible; `/etc` and `/var` are the writable state. The build and verification scripts take the target root via `KYANITE_SYSROOT` (an absolute path, default `/`) and the ComposeFS on/off toggle via `KYANITE_COMPOSEFS` (`yes` by default). Never hand-edit a deployment: change the image source, rebuild, and update through bootc. Details are in [docs/architecture.md](docs/architecture.md).

## Local package repository and trust model

Packages that are not available from Arch repos live as PKGBUILDs under `packages/`. `just packages` builds them into a local pacman repository: `KYANITE_PACKAGES_ROOT` selects the repository output (default `packages/repo`) and `KYANITE_PACKAGE_ARCH` selects the architecture (default normalized `uname -m`). The pacman download cache used by the build is configured through `KYANITE_CACHE_ROOT` by the scripts in `build_scripts/cache/`. mkosi binds the built repository into the image at `/var/cache/kyanite-repo`.

Trust rules:

* The repository is **unsigned by design** and trusted only because it is local (`repos/kyanite.conf` uses `SigLevel = Optional TrustAll` against `file:///var/cache/kyanite-repo/$arch`). Only this repo's build scripts may populate it; never point the drop-in at a network mirror and never place untrusted packages in `packages/repo`.
* Upstream versions and digests come from verified upstream metadata only. Never invent a checksum or digest; if it cannot be verified upstream, stop and escalate.
* Binary packages with paired checksums are never auto-merged by Renovate; a human must confirm the artifact and its checksum. Git-sourced packages with `SKIP` sums are pinned by a Renovate-managed commit instead.

See [docs/packages.md](docs/packages.md) for the package inventory, Renovate rules, and repository build procedure.

## Boot-time Brew and Flatpak lifecycle

Desktop and user tooling are not baked into the image. After boot, idempotent preinstall services bring the user environment to the desired state:

* **Brew** — the user unit `kyanite-brew-preinstall.service`, enabled by `01-kyanite-brew-preinstall.preset`, installs and upgrades command-line tools from the Brewfiles under `mkosi.extra/usr/share/kyanite/homebrew/preinstall.d/`. It re-applies the desired state after an image update; the installed prefix lives in persistent user state, not in the read-only root.
* **Flatpak** — the system unit `kyanite-flatpak-preinstall.service`, enabled by `01-kyanite-flatpak-preinstall.preset`, installs the declared remotes, runtimes, and applications from `mkosi.extra/usr/share/flatpak/preinstall.d/`. Its `ExecCondition` skips it on builds without `flatpak preinstall`; an optional mask drop-in is shipped at `usr/share/kyanite/flatpak/mask-without-preinstall.conf`.

Both lifecycles are systemd services, so ordering, retries, and journal logging come from systemd. Failures are visible in the journal and do not prevent the host from booting. See the `brew-lifecycle` and `flatpak-lifecycle` skills under [docs/SKILL.md](docs/SKILL.md).

## Quadlets

Systemd quadlet units (`.container`, `.volume`, `.network`) describe containers declaratively; the systemd generator turns them into regular services at boot. Kyanite uses them for the containerized runtime services defined in `mkosi.extra/etc/containers/systemd/` (`ubuntu.container`, `fedora.container`, `centos.container`). Container image references are pinned by digest, with a preceding `# renovate:` comment so Renovate can update the pin; registry trust and mirroring live in `mkosi.extra/etc/containers/policy.json` and `mkosi.extra/etc/containers/registries.d/kyanite.yaml`. The boot-time package hooks are the preinstall services described above, not quadlets. See [docs/architecture.md](docs/architecture.md) and [docs/packages.md](docs/packages.md).

## Documentation and contributor contract

| Document | Contents |
| --- | --- |
| [AGENTS.md](AGENTS.md) | Operating contract for agents: scope, verification, human gates, doc-update rule. |
| [docs/SKILL.md](docs/SKILL.md) | Skill router; read this first, then only the relevant skill. |
| [docs/architecture.md](docs/architecture.md) | Modules, build and boot flows, ComposeFS layout, env-var contracts. |
| [docs/packages.md](docs/packages.md) | Vendored package inventory, Renovate strategy, local repo build. |
| [docs/testing.md](docs/testing.md) | BATS, pytest, QEMU E2E, CI vs local-only checks, definition of done. |
| [docs/contributing.md](docs/contributing.md) | Style rules, executable bits, commit convention, required doc updates. |
| [docs/homelab.md](docs/homelab.md) | Future server profile design; documentation-only today. |
| [docs/skills/](docs/skills/) | Canonical skills for image builds, packages, Brew, Flatpak, acceptance evidence, and agent workflow. |

Any change to architecture, packages, services, images, or workflows must update the matching document in `docs/` in the same change, as required by [AGENTS.md](AGENTS.md).
