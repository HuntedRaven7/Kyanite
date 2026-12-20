# Kyanite agent contract

This file is the operating contract for every human and automated agent in this repository. It takes precedence over convenience, speed, and partial instructions. If a rule here conflicts with a task description, stop and escalate to a human.

## Before any change

1. Read [docs/SKILL.md](docs/SKILL.md). Choose **one** relevant skill and read only that skill and the files it names. Do not open unrelated skills.
2. Confirm the changed paths are inside your scope (table below). If not, hand the work to the owning scope or ask the main agent; do not edit around the boundary.
3. Read the matching document under `docs/` before editing code, so the change stays consistent with the recorded design.

## Scope boundaries

| Scope | Owns | Must not touch |
| --- | --- | --- |
| mkosi core | `mkosi.conf`, `mkosi.conf.d/`, `mkosi.profiles/` configuration (excluding `mkosi.profiles/*/mkosi.extra/` payload trees), `build_scripts/`, `Justfile`, `.gitignore`, image build flow and image IDs | Package PKGBUILDs, payload trees, tests, docs owned by the docs scope |
| packages | `packages/`, `scripts/packages/`, `repos/`, `containers/builder/`, `renovate.json5`, local repo build and dependency pins | mkosi profiles, system files, test sources |
| system files | `mkosi.extra/`, `mkosi.profiles/*/mkosi.extra/`, user/system units, Brew and Flatpak preinstall hooks, quadlet units | mkosi core, package sources, tests, docs |
| docs | `README.md`, this file, `docs/`, `.github/copilot-instructions.md` | Implementation files in any other scope |
| tests | `tests/`, `.github/workflows/`, CI and E2E harnesses | Implementation files; report defects to their owner instead of fixing them |

Boot-time scripts under `build_scripts/bootc/` belong to mkosi core; the `mkosi.extra/` and profile `mkosi.extra/` payload trees contain the files installed into the image, discovered automatically by mkosi. Tests observe all scopes but change only their own.

## Absolute rules

1. **Never add the forbidden upstream project name or its abbreviated form to any file, in any case, and never reference that source.** This applies to code, comments, commit messages, generated files, and docs. A violation is a blocker, not a cleanup item.
2. **Never invent a checksum, digest, or version metadata.** Only use values verified from the upstream artifact or upstream release metadata. If a value cannot be verified, stop and escalate; do not guess, estimate, or copy it from memory.
3. Read `docs/SKILL.md` first and open only the relevant skill; do not load the whole skill tree defensively.
4. Do not create a `homelab` mkosi profile. [docs/homelab.md](docs/homelab.md) is documentation-only until a human approves the design.
5. Do not add generated outputs (`mkosi.output/`, `mkosi.cache/`, `mkosi.tools/`, `mkosi.builddir/`, `.cache/`, `packages/repo/`) to version control.

## Required verification commands

Run the checks relevant to the change before declaring it complete, and record the result with the change:

```sh
just check                     # mkosi cat-config for base,bootc and workstation,bootc, then just test
just lint                      # bootc container lint via podman (IMAGE_FULL selects the image)
just test                      # BATS + pytest; QEMU E2E is a separate job
just packages                  # any change under packages/, scripts/packages/, repos/, or renovate.json5
just build base                # image, mkosi, or shared system-file changes
just build workstation         # workstation image or desktop system-file changes
jq empty renovate.json5        # renovate.json5 changes (file must stay strict JSON)
```

A QEMU E2E run (`tests/e2e/test_boot_qemu.py`) is required for changes that can affect boot, the initramfs, ComposeFS layout, or the preinstall services; see [docs/testing.md](docs/testing.md). Do not claim verification you did not run. If your harness forbids agents from running gates, hand these commands to the main agent explicitly.

## Human gates

A human decision is required **before** work starts on:

* **Design** — a new profile or service, a new upstream package source, a change to the module boundaries, or a change to the documented architecture.
* **Security** — signing keys, repository trust, checksum policy, container policy (`mkosi.extra/etc/containers/policy.json`), registry credentials, privileges, capabilities, or any relaxation of verification.
* **Breakage** — changes to boot/update paths, ComposeFS or ostree layout, destructive `Justfile` targets, published image IDs, or the registry namespace. Include a rollback plan.

A human decision is required **before** merge when:

* The tree is red, evidence is stale, or a required verification command was not run.
* A paired doc update is missing from the change.
* Any absolute rule above was challenged, even if the final change complies.
* The change touches a human-gated area listed above.

## Companion commit convention

Code and its documentation travel in **one** commit. Use conventional commits:

```
type(scope): imperative summary
```

Types: `feat`, `fix`, `docs`, `build`, `chore`, `refactor`, `test`, `ci`.
Scopes: `mkosi`, `packages`, `system-files`, `docs`, `tests`, `ci`, `renovate`.

The subject describes the behavior change, and the body lists every document updated in the same commit, for example:

```
feat(brew): add agent CLI Brewfile

Docs: docs/architecture.md, docs/skills/brew-lifecycle/SKILL.md
```

Never defer documentation to a follow-up commit, and never use a documentation-only commit to repair a companion-commit omission.

## Mandatory documentation updates

Any architecture, package, service, image, or workflow change **MUST** update the matching document in `docs/` **in the same change**. A change without its matching doc update is incomplete and must not be merged.

| Changed path | Required doc update |
| --- | --- |
| `mkosi.conf`, `mkosi.conf.d/**`, `mkosi.profiles/**`, `build_scripts/**`, `Justfile` | `docs/architecture.md` |
| `mkosi.profiles/bootc/**`, `build_scripts/bootc/**`, `KYANITE_SYSROOT` or `KYANITE_COMPOSEFS` consumers | `docs/architecture.md` |
| Image IDs, outputs, registry namespace, user-facing `just` commands | `README.md` and `docs/architecture.md` |
| `packages/**`, `scripts/packages/**`, `repos/**`, `containers/builder/**` | `docs/packages.md` |
| `renovate.json5` | `docs/packages.md` |
| `mkosi.extra/**` or `mkosi.profiles/*/mkosi.extra/**` Brew files or `kyanite-brew-preinstall*` units | `docs/skills/brew-lifecycle/SKILL.md` and `docs/architecture.md` |
| `mkosi.extra/**` or `mkosi.profiles/*/mkosi.extra/**` Flatpak files or `kyanite-flatpak-preinstall*` units | `docs/skills/flatpak-lifecycle/SKILL.md` and `docs/architecture.md` |
| `mkosi.extra/etc/containers/systemd/**`, `mkosi.extra/etc/containers/policy.json`, container digest pins | `docs/architecture.md` and `docs/packages.md` |
| `tests/**`, `.github/workflows/**`, verification commands | `docs/testing.md` |
| Any new skill or routing change under `docs/skills/` | `docs/SKILL.md` |
| Changes to the rules in this file | `docs/contributing.md` and `.github/copilot-instructions.md` |

Style rules for the edits themselves are in [docs/contributing.md](docs/contributing.md).
