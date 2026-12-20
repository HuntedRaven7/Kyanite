---
name: image-build
version: 1.0.0
last_updated: 2026-12-19
one_line_purpose: Build and change the mkosi profiles that produce Kyanite's bootc images.
entry_point: docs/skills/image-build/SKILL.md
category: build
scope:
  - mkosi.conf
  - mkosi.conf.d/
  - mkosi.profiles/
  - build_scripts/
  - Justfile
dependencies:
  - docs/SKILL.md
  - docs/architecture.md
  - package-maintenance
tags:
  - mkosi
  - bootc
  - profiles
  - composefs
description: Repo-specific procedure for the base, workstation, and bootc mkosi profiles, local repository wiring, cache variables, and build verification.
---

# Image build skill

Open this skill only for mkosi configuration, profiles, build scripts, and image-output work. Package source changes belong to `package-maintenance`; installed-file changes belong to the system-files scope.
Installed payload files live in `mkosi.extra/` (shared) and `mkosi.profiles/<name>/mkosi.extra/` (profile-specific), not in a separate top-level system-files tree or a top-level `etc/` tree. mkosi discovers these trees automatically; no `ExtraTrees=` entries are needed.

## Files in this scope

* `mkosi.conf` — root configuration and image identity (`kyanite`).
* `mkosi.conf.d/00-base.conf` — shared base settings; `mkosi.conf.d/10-local-repo.conf` — local repository wiring.
* `mkosi.profiles/base/mkosi.conf` — `base` profile; `mkosi.profiles/workstation/mkosi.conf` — `workstation` profile.
* `mkosi.profiles/bootc/mkosi.conf` and `mkosi.profiles/bootc/mkosi.postinst.chroot` — bootc deployment layout and in-chroot post-install work.
* `build_scripts/bootc/ostree-layout.sh`, `dracut-config.sh`, `verify-initramfs.sh` — ComposeFS/ostree layout, initramfs configuration, and verification.
* `build_scripts/cache/setup-pacman-cache.sh`, `sync-pacman-cache.sh` — pacman cache setup and synchronization.
* `Justfile` — `just build <profile>`, `just packages`, `just check`, `just test`, `just lint`, `just clean`; `just check` validates `base,bootc` and `workstation,bootc` with `mkosi cat-config` before running tests.

Generated and ignored: `mkosi.output/`, `mkosi.cache/`, `mkosi.tools/`, `mkosi.builddir/`, `.cache/`. Never edit or commit them.

## Procedure

1. Confirm the profile you are changing: `base` for host-only behavior, `workstation` for desktop additions, `bootc` for deployment/rootfs mechanics. Add a profile only after a human design gate; `homelab` is documentation-only.
2. Keep shared settings in `mkosi.conf`/`mkosi.conf.d/`; put profile-specific package lists and installs in the matching `mkosi.profiles/<name>/mkosi.conf`.
3. Wire the local package repository through `mkosi.conf.d/10-local-repo.conf`; images consume the repository built by `just packages`, which mkosi binds at `/var/cache/kyanite-repo`. Do not inline package builds into the image build.
4. When touching cache behavior, honor `KYANITE_CACHE_ROOT` (pacman cache root, default `.cache/pacman`, consumed by `build_scripts/cache/`) and `KYANITE_PACKAGES_ROOT` / `KYANITE_PACKAGE_ARCH` (repository output and architecture). Do not rename these variables without a doc update and a human breakage gate.
5. ComposeFS work stays in `build_scripts/bootc/`. Scripts take an absolute target root via `KYANITE_SYSROOT` (default `/`) and a `yes|no` ComposeFS enable flag via `KYANITE_COMPOSEFS` (default `yes`). Neither value is hard-coded; the sysroot tree is read-only input.
6. Update `docs/architecture.md` in the same change. If image IDs, outputs, or user-facing commands change, also update `README.md`.

## Build and verify

```sh
just packages                 # refresh the local repository first if packages changed
just check                    # config validation for both profile combinations + tests
just build base
just build workstation        # when workstation or shared behavior changed
just test
just lint
```

Boot, initramfs, or ComposeFS changes also require the QEMU E2E run in `tests/e2e/test_boot_qemu.py` (see `acceptance-evidence`).

## Stop conditions

Stop and escalate before: adding a profile, changing image IDs or the registry namespace, changing the ComposeFS/ostree layout, or changing a required env var. Never invent a digest or checksum for a new artifact.
