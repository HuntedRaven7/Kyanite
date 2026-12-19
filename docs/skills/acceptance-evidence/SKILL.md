---
name: acceptance-evidence
version: 1.0.0
last_updated: 2026-12-19
one_line_purpose: Decide whether a Kyanite change has enough fresh, green evidence to be merged.
entry_point: docs/skills/acceptance-evidence/SKILL.md
category: quality
scope:
  - tests/bats/
  - tests/pytest/
  - tests/e2e/
  - .github/workflows/
  - docs/testing.md
dependencies:
  - docs/SKILL.md
  - docs/testing.md
  - agent-workflow
tags:
  - bats
  - pytest
  - qemu
  - ci
description: Repo-specific test layers, exact verification commands, CI versus local-only checks, and the no-red-tree/no-stale-evidence definition of done.
---

# Acceptance evidence skill

Open this skill when asked to run, add, or interpret verification. Tests observe every scope but may edit only `tests/` and `.github/workflows/`; defects in implementation files go back to their owner.

## Test layers

| Layer | Paths | What it proves |
| --- | --- | --- |
| BATS | `tests/bats/` | Shell contracts: forbidden names, mkosi config shape, bootc ostree layout and dracut config, pacman cache, package metadata, system files, quadlet units, docs. |
| pytest | `tests/pytest/` | Structural invariants across mkosi profiles, package metadata, `renovate.json5`, agent docs, and workflow contract. |
| QEMU E2E | `tests/e2e/test_boot_qemu.py` | A built image actually boots, reaches the preinstall services, and comes up healthy. |

Helper: `tests/bats/test_helper.bash`; pytest shared fixtures: `tests/pytest/conftest.py`.

## Commands

```sh
just check                      # mkosi cat-config for both profile combinations, then just test
just lint                       # bootc container lint via podman
just test                       # BATS + pytest only; QEMU E2E is a separate job
just packages                   # repository validity when package inputs changed
just build base                 # base image build
just build workstation          # workstation image build
jq empty renovate.json5         # strict JSON check
```

Host tools: `just`, `mkosi`, `podman`, `qemu-system-x86_64` (KVM recommended), `bats`, `python3` + `pytest`, `jq`, `git`, and signing tools for repository work. See `docs/testing.md`.

## CI versus local-only

CI (`.github/workflows/ci.yml`, `build-images.yml`, `build-packages.yml`, `update-checksums.yml`, `e2e-qemu.yml`) runs lint, BATS, pytest, config validation, package/image builds, and the QEMU E2E job where the runner provides virtualization. Local-only: interactive debugging, secret-backed signing and publishing, and reproduction of host-specific failures. Do not weaken CI to hide a local-only failure; mark it clearly and escalate.

## Definition of done

* No red tree: every required command above that applies to the change is green on the final tree.
* No stale evidence: results were produced from the final commit, after the last code, config, or doc edit. Re-run after any amendment; do not reuse an earlier green run.
* Evidence names the commands run and their outcome. Never claim a check you did not run.
* A change that affects boot, initramfs, ComposeFS layout, or preinstall services is not done without a QEMU E2E result.
