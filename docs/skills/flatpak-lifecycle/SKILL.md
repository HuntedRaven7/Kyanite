---
name: flatpak-lifecycle
version: 1.0.0
last_updated: 2026-12-19
one_line_purpose: Keep the boot-time Flatpak remote, runtime, and application installation path correct and idempotent.
entry_point: docs/skills/flatpak-lifecycle/SKILL.md
category: lifecycle
scope:
  - mkosi.extra/usr/share/flatpak/preinstall.d/
  - mkosi.extra/usr/share/kyanite/flatpak/
  - mkosi.extra/usr/lib/systemd/system/kyanite-flatpak-preinstall.service
  - mkosi.extra/usr/lib/systemd/system-preset/01-kyanite-flatpak-preinstall.preset
  - mkosi.extra/usr/share/kyanite/flatpak/mask-without-preinstall.conf
dependencies:
  - docs/SKILL.md
  - docs/architecture.md
tags:
  - flatpak
  - systemd
  - preinstall
description: Repo-specific preinstall fragments, remotes helper, system unit, preset, and mask override that converge Flatpak state at boot on Kyanite hosts.
---

# Flatpak lifecycle skill

Use this skill only for Flatpak-related installed files. Do not change Brew files here, and do not bake Flatpak applications into image package lists.

## Desired state

| Path | Role |
| --- | --- |
| `usr/share/flatpak/preinstall.d/*.preinstall` | Declarative remotes, runtimes, and applications to install. |
| `usr/share/kyanite/flatpak/remotes.sh` | Helper that configures the declared remotes idempotently. |
| `usr/lib/systemd/system/kyanite-flatpak-preinstall.service` | System unit applying the preinstall state at boot. |
| `usr/lib/systemd/system-preset/01-kyanite-flatpak-preinstall.preset` | Enables the unit on installed systems. |
| `usr/share/kyanite/flatpak/mask-without-preinstall.conf` | Optional drop-in installed to `/etc/systemd/system/kyanite-flatpak-preinstall.service.d/mask.conf` to disable the unit entirely where needed. |

All paths above are relative to `mkosi.extra/`, the shared payload tree copied into the image root by mkosi.

## Rules

1. Add applications or runtimes as `*.preinstall` fragments; keep remote definitions in `remotes.sh`. Application state lives in persistent `/var`, not in the read-only image root.
2. Keep the unit idempotent and ordered after the network is available. Retries and journal logging are systemd's job; a failed preinstall must not block boot.
3. The unit's `ExecCondition` already skips builds without `flatpak preinstall`; the optional mask drop-in must stay available and is only installed by an operator who needs the unit disabled entirely. Do not remove either without a human design gate.
4. Never invent a checksum, digest, or ref value for an application artifact. Use only values verified from the upstream source.
5. Presets must enable the unit for fresh deployments; check the preset alongside any unit rename.

## Verify and document

```sh
just test
just lint
just build workstation
```

Update `docs/skills/flatpak-lifecycle/SKILL.md` and `docs/architecture.md` in the same change. Flatpak package-source changes belong to `package-maintenance` and additionally require `docs/packages.md`.
