---
name: kyanite-skill-router
version: 1.0.0
last_updated: 2026-12-19
one_line_purpose: Route an agent to the single relevant Kyanite skill before touching the repository.
entry_point: docs/SKILL.md
category: router
scope:
  - AGENTS.md
  - docs/
dependencies: []
tags:
  - router
  - skills
  - agent-workflow
description: Read this file first. It maps a task to exactly one canonical skill under docs/skills/; open that skill and the files it names, not every skill in the tree.
---

# Kyanite skill router

Read this router, choose **one** skill from the table, and read only that skill plus the files it points to. If a task genuinely spans two skills, finish one before opening the other, and state why in the change description. The repository operating contract in [AGENTS.md](../AGENTS.md) applies to all skills.

Never introduce the forbidden upstream project name or its short form in any file, in any case. Never invent checksums or digests.

| If the task is about… | Read only this skill | Then work only in… |
| --- | --- | --- |
| mkosi configuration, profiles, build recipes, builder image, image outputs | [image-build](skills/image-build/SKILL.md) | `mkosi.conf`, `mkosi.profiles/`, `mkosi.images/`, `justfile` recipes for builds |
| PKGBUILDs, versions, checksums, the local repository, Renovate pins | [package-maintenance](skills/package-maintenance/SKILL.md) | `packages/`, `renovate.json5`, repo-build recipes |
| Boot-time Brew installation, upgrades, or user CLI state | [brew-lifecycle](skills/brew-lifecycle/SKILL.md) | Brew quadlets and related `mkosi.extra/` hooks |
| Boot-time Flatpak remotes, runtimes, or apps | [flatpak-lifecycle](skills/flatpak-lifecycle/SKILL.md) | Flatpak quadlets and related `mkosi.extra/` hooks |
| Tests, lint, BATS, pytest, QEMU E2E, evidence freshness | [acceptance-evidence](skills/acceptance-evidence/SKILL.md) | `tests/`, test recipes, `docs/testing.md` |
| Commit shape, scope ownership, human gates, doc-update rule | [agent-workflow](skills/agent-workflow/SKILL.md) | `AGENTS.md`, `docs/contributing.md`, commit metadata |

## Routing rules

1. A path-based task wins over a topic-based guess: if the changed path is `packages/foo/PKGBUILD`, use `package-maintenance` even if a service also consumes the package.
2. Do not read a skill "just in case". Unrelated skills add noise and increase the chance of touching another scope.
3. Every skill ends with a verification section. Run those commands before declaring the work complete, or hand them to the main agent if the harness forbids agents from running gates.
4. If the task changes architecture, a package, a service, an image, or a workflow, update the matching document in `docs/` in the same change. The mapping lives in `AGENTS.md`.
5. Documentation-only tasks use `agent-workflow` plus the target document; they do not require reading implementation skills.

## Skill index

* `image-build` — build flow, profiles, cache and sysroot variables, image IDs.
* `package-maintenance` — vendored packages, trust model, Renovate managers, checksum rules.
* `brew-lifecycle` — idempotent boot-time CLI tool state.
* `flatpak-lifecycle` — idempotent boot-time application state.
* `acceptance-evidence` — what counts as a green tree and fresh evidence.
* `agent-workflow` — contract, gates, companion commits, documentation duty.
