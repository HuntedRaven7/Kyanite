---
name: agent-workflow
version: 1.0.0
last_updated: 2026-12-19
one_line_purpose: Apply the repository's agent contract, companion commits, human gates, and documentation duty.
entry_point: docs/skills/agent-workflow/SKILL.md
category: process
scope:
  - AGENTS.md
  - docs/contributing.md
  - .github/copilot-instructions.md
  - commit metadata
dependencies:
  - docs/SKILL.md
tags:
  - contract
  - commits
  - documentation
description: Repo-specific operating rules for scopes, verification, human gates, conventional companion commits, and mandatory in-change documentation updates.
---

# Agent workflow skill

Use this skill for documentation-only tasks, commit-shape questions, scope questions, and any time the operating contract is in doubt. The authoritative text is [AGENTS.md](../../AGENTS.md); this skill is a reading aid, not a replacement.

## First actions

1. Read `docs/SKILL.md`, select the one relevant skill, and confirm the paths you are about to touch belong to your scope.
2. Read the matching `docs/` document *before* editing implementation code.
3. Check the human gates: new profile/service/package source, security or signing changes, boot-breakage changes, and anything affecting merge require a human decision.

## Absolute rules

* Never add the forbidden upstream project name or its abbreviated form to any file, in any case; never reference that source.
* Never invent a checksum, digest, or version metadata. Only verified upstream values are acceptable; otherwise stop and escalate.
* Do not create a `homelab` mkosi profile; `docs/homelab.md` is documentation-only.
* Do not commit generated directories: `mkosi.output/`, `mkosi.cache/`, `mkosi.tools/`, `mkosi.builddir/`, `.cache/`, `packages/repo/`.

## Companion commits

Format: `type(scope): imperative summary`, with an optional body naming docs updated.

* Types: `feat`, `fix`, `docs`, `build`, `chore`, `refactor`, `test`, `ci`.
* Scopes: `mkosi`, `packages`, `system-files`, `docs`, `tests`, `ci`, `renovate`.
* Code and its matching doc update travel in **one** commit; no "docs follow-up" commits.
* The subject describes behavior, not the file list.

## Mandatory doc updates

Any architecture, package, service, image, or workflow change MUST update the matching doc in `docs/` in the same change. The full path-to-doc table is in `AGENTS.md`; the short form is:

| Changed path | Required doc |
| --- | --- |
| `mkosi.conf`, `mkosi.conf.d/**`, `mkosi.profiles/**`, `build_scripts/**`, `Justfile` | `docs/architecture.md` |
| `packages/**`, `scripts/packages/**`, `repos/**`, `containers/builder/**`, `renovate.json5` | `docs/packages.md` |
| Brew preinstall files and units | `docs/skills/brew-lifecycle/SKILL.md`, `docs/architecture.md` |
| Flatpak preinstall files and units | `docs/skills/flatpak-lifecycle/SKILL.md`, `docs/architecture.md` |
| `mkosi.extra/etc/containers/systemd/**`, `mkosi.extra/etc/containers/policy.json` | `docs/architecture.md`, `docs/packages.md` |
| `tests/**`, `.github/workflows/**` | `docs/testing.md` |
| New skills / routing changes | `docs/SKILL.md` |

## Verification before hand-off

```sh
just check
just lint
just test
# plus whatever the changed scope requires: just packages, just build base|workstation,
# jq empty renovate.json5, QEMU E2E for boot-affecting changes
```

Record only checks actually run. If the harness forbids agents from running gates, hand the exact commands to the main agent.
