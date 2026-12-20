# Testing and acceptance evidence

Verification is layered: cheap structural checks first, shell and config contracts next, then a real boot. Evidence is only valid if it was produced from the final tree; see [AGENTS.md](../AGENTS.md) for the merge gate.

## Test layers

### BATS (`tests/bats/`)

Shell-based contract tests for files that must stay in agreement:

* `test_helper.bash` — shared helpers.
* `test_forbidden_names.bats` — the forbidden upstream names never appear in any file.
* `test_mkosi_config.bats` — mkosi config/profile shape and image IDs.
* `test_bootc_ostree_layout.bats`, `test_bootc_dracut_config.bats` — ComposeFS/ostree layout and initramfs scripts.
* `test_pacman_cache.bats` — cache helper behavior.
* `test_packages.bats` — vendored package metadata and checksum rules.
* `test_payload.bats` — installed mkosi.extra payload files, units, and presets.
* `test_quadlets.bats` — container unit/digest conventions.
* `test_docs.bats` — required documents and the doc-update contract exist and link correctly.

### pytest (`tests/pytest/`)

Structural invariants across files:

* `conftest.py` — shared fixtures.
* `test_mkosi_profiles.py` — profile definitions and supported names.
* `test_packages_metadata.py` — PKGBUILD/`.SRCINFO` pairing and annotation shape.
* `test_renovate.py` — custom managers, merge policy, strict-JSON parseability.
* `test_agent_docs.py` — agent contract and skill frontmatter.
* `test_workflow_contract.py` — commands and CI wiring stay aligned with the documented interface.

### QEMU E2E (`tests/e2e/test_boot_qemu.py`)

Boots a built image in QEMU and checks that the host comes up, the ComposeFS deployment mounts, and the preinstall services run. Required for changes to boot, initramfs, ComposeFS layout, or Brew/Flatpak preinstall units. The harness copies the source tree without generated `packages/repo`, runs `KYANITE_PACKAGES_ROOT=<copy>/packages/repo just packages` in that copy, and only then runs `just build base`, so the image is built against a freshly generated local repository.

## Exact commands

```sh
just check                      # mkosi cat-config for base,bootc and workstation,bootc, then just test
just lint                       # bootc container lint via podman (IMAGE_FULL overrides the image)
just test                       # BATS + pytest only; QEMU E2E is a separate job
just packages                   # package/repository changes
just build base                 # image, shared config, or bootc changes
just build workstation          # workstation image or desktop changes
jq empty renovate.json5         # Renovate config must be strict JSON
python3 -m pytest tests/pytest  # pytest layer directly
bats tests/bats                 # BATS layer directly
python3 -m pytest tests/e2e/test_boot_qemu.py  # QEMU E2E directly
just clean                      # remove generated build/cache artifacts
```

`just check` runs both `mkosi cat-config --debug --profile=base,bootc` and `mkosi cat-config --debug --profile=workstation,bootc`, then `just test`. `just test` covers BATS and pytest only; the QEMU E2E job is separate.

Do not claim a result for a command you did not run. If the harness forbids agents from running gates, hand these commands to the main agent.

## Required host tools

`just`, `mkosi`, a container runtime (`podman`), `qemu-system-x86_64` (KVM strongly recommended for E2E), `bats`, `python3` with `pytest`, `jq`, `git`, and signing tools (`gpg`/`openssl` as configured) for repository work. A rootless-capable user namespace and enough disk space for two image builds are expected. `just lint` runs `podman run --rm --entrypoint=bootc "$IMAGE" container lint` with `IMAGE` defaulting to `ghcr.io/huntedraven7/kyanite-base:latest`; set `IMAGE_FULL` to lint another image. Missing tooling is a local setup problem, not a reason to weaken a test.

## CI versus local-only

| Check | CI | Local-only |
| --- | --- | --- |
| `just check` (`mkosi cat-config` for `base,bootc` and `workstation,bootc`, then `just test` = BATS + pytest), plus `just lint` (bootc container lint) | Yes, on every PR (`.github/workflows/ci.yml`); CI builds `packages/repo` with the builder image before mkosi config validation | Also runnable locally; required before hand-off. |
| Package repository before image builds | Yes: `build-packages.yml` and `build-images.yml` build `localhost/kyanite-builder:ci` from `containers/builder/Containerfile`, then run `KYANITE_USE_BUILDER=1 KYANITE_BUILDER_IMAGE=localhost/kyanite-builder:ci just packages` before any image build; E2E generates `packages/repo` in its temporary copy before `just build base` | Reproduce with `just packages`, or with the same `KYANITE_USE_BUILDER=1 KYANITE_BUILDER_IMAGE=...` variables when testing the builder path. |
| Image builds (`build-images.yml`) and package builds (`build-packages.yml`) | Yes: image builds run on every PR, push to `main`, and dispatch; package builds run on relevant path changes. PR image builds never publish; only pushes and dispatch may publish with a registry token. | Reproduce locally when debugging. |
| Checksum refresh preparation (`update-checksums.yml`) | Yes: builds `localhost/kyanite-builder:ci` and runs `scripts/packages/update-checksums.sh` in it via `podman run --userns keep-id` (unprivileged, because `makepkg` refuses root); produces a PR for review | Local verification with `scripts/packages/update-checksums.sh`, preferably in the builder image. |
| QEMU E2E (`e2e-qemu.yml`) | Yes, where the runner provides virtualization | Local QEMU runs for boot/initramfs/ComposeFS debugging. |
| Secret-backed signing, registry publishing | Not on untrusted PRs | Maintainer/CI with credentials only. |
| Interactive debugging and host-specific failure reproduction | No | Yes. |

Do not skip a CI check because it passed locally, and do not add CI-only exceptions to hide a real failure.

## Definition of done

1. **No red tree:** every applicable command above is green on the final tree.
2. **No stale evidence:** results come from the final commit, after the last code, config, or doc edit. Amendments invalidate earlier green runs.
3. The matching `docs/` file was updated in the same change (see the table in `AGENTS.md`).
4. Boot/initramfs/ComposeFS/preinstall changes include a QEMU E2E result.
5. The evidence records which commands ran and what they reported; unverified claims are labelled as such.
