---
name: brew-lifecycle
version: 1.0.0
last_updated: 2026-12-19
one_line_purpose: Keep the boot-time Brew installation and upgrade path for user CLI tools correct and idempotent.
entry_point: docs/skills/brew-lifecycle/SKILL.md
category: lifecycle
scope:
  - mkosi.extra/usr/share/kyanite/homebrew/preinstall.d/
  - mkosi.extra/usr/share/kyanite/homebrew/
  - mkosi.extra/usr/libexec/kyanite-brew-preinstall
  - mkosi.extra/usr/bin/brew-preinstall
  - mkosi.extra/usr/lib/systemd/user/kyanite-brew-preinstall.service
  - mkosi.extra/usr/lib/systemd/user-preset/01-kyanite-brew-preinstall.preset
dependencies:
  - docs/SKILL.md
  - docs/architecture.md
tags:
  - brew
  - systemd-user
  - preinstall
description: Repo-specific Brewfiles, preinstall script, user unit, and preset that install and upgrade user CLI tools at boot on Kyanite hosts.
---

# Brew lifecycle skill

Use this skill only for Brew-related installed files. Package sources for Brew live in `package-maintenance`; Flatpak work lives in `flatpak-lifecycle`.

## Desired state

| Path | Role |
| --- | --- |
| `usr/share/kyanite/homebrew/preinstall.d/system-cli.Brewfile` | Base command-line tools. |
| `usr/share/kyanite/homebrew/preinstall.d/agents.Brewfile` | Agent/CLI tooling. |
| `usr/share/kyanite/homebrew/preinstall.d/desktop.Brewfile` | Desktop-oriented user tools. |
| `usr/libexec/kyanite-brew-preinstall` | Implementation that applies all Brewfiles idempotently. |
| `usr/bin/brew-preinstall` | Stable command entry point. |
| `usr/lib/systemd/user/kyanite-brew-preinstall.service` | User unit, wanted by `graphical-session.target`, that runs the preinstall step for each eligible user session; it requires the Brew binary at `/home/linuxbrew/.linuxbrew/bin/brew`. |
| `usr/lib/systemd/user-preset/01-kyanite-brew-preinstall.preset` | Enables the user unit for new accounts. |

All paths above are relative to `mkosi.extra/`, the shared payload tree copied into the image root by mkosi.

## Rules

1. Add or remove tools by editing the appropriate Brewfile, not by baking them into an image package list. The installed prefix lives in persistent user state; the image root stays read-only.
2. Keep the preinstall script idempotent: running it twice or after an image update must converge to the same state without duplicating entries.
3. Order the unit after the network is available, and let systemd handle retries and journal logging. A failure must not block boot.
4. Do not pin a Brew formula to an invented digest or version. If a pin is needed, use a value verified from upstream.
5. Shell files must be executable where invoked directly, and must pass the repository's shell checks.

## Verify and document

```sh
just test
just lint
just build base
```

Update `docs/skills/brew-lifecycle/SKILL.md` and `docs/architecture.md` in the same change. A change to the Brew package itself (`packages/homebrew/`) is a `package-maintenance` change and also requires `docs/packages.md`.
