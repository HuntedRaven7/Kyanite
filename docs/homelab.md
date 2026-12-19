# Homelab (future profile, documentation-only)

`homelab` is a **possible future profile**, not a supported one. There is no `mkosi.profiles/homelab` directory and none should be created without a human design gate. Supported profiles today are `base` and `workstation`; see [architecture.md](architecture.md) and the root [README.md](../README.md).

## Intended shape

* **Expected profile name:** `homelab,bootc` — the workload profile combined with the existing `bootc` profile, following the same pattern as other deployable images.
* **Server-oriented packages:** host and storage management tools, remote access, monitoring agents, and container workloads. No desktop session, no graphics stack, and no workstation-only user application bootstrap.
* **Storage/cloud tooling:** ZFS utilities for local pools and snapshots, plus cloud/cli tooling for backup and remote operations. Package choices must be pinned and reviewed like every other vendored package.
* **Reuse:** the `bootc` profile, ComposeFS layout, local package repository, preinstall unit conventions, and quadlet pattern all carry over unchanged. The profile only selects a different package set and its own `mkosi.profiles/homelab/mkosi.extra/` payload tree.

## What must be added before implementation

1. A human design decision approving the profile name, package list, and service set (human design gate in [AGENTS.md](../AGENTS.md)).
2. `mkosi.profiles/homelab/` with its own `mkosi.conf`, and the profile wired into the build interface (`Justfile`) and CI matrix.
3. Any server-specific PKGBUILDs under `packages/` with verified upstream versions and checksums; Renovate annotations and binary-checksum exclusions updated in `renovate.json5`.
4. Server payload under `mkosi.profiles/homelab/mkosi.extra/` (no desktop skeleton), plus any quadlets under `mkosi.extra/etc/containers/systemd/`.
5. Tests: profile invariants in `tests/pytest/`, shell checks in `tests/bats/`, CI build entry, and a QEMU E2E case for the new image.
6. Documentation updates in the same change: this file (`homelab.md` gains a "status: implemented" section and image ID), `docs/architecture.md` (modules and build flow), `README.md` (supported profiles and image outputs), and `docs/packages.md` if new packages are added.

Until all of the above are present and verified, any reference to `homelab` in code or build commands is out of scope.
