# Contributing

Read [AGENTS.md](../AGENTS.md) first, then [docs/SKILL.md](SKILL.md) and only the relevant skill. Keep changes inside their scope, update the matching document in the same change, and never introduce the forbidden upstream project name or an invented checksum/digest.

## Style rules

### Shell

* Use POSIX shell for portable helpers; use Bash only where a Bash feature is required (BATS tests already use Bash).
* Keep scripts small and idempotent. Quote expansions, handle failures explicitly, and do not suppress errors to make a check pass.
* Scripts under `build_scripts/`, `scripts/packages/`, and `usr/libexec/` ship inside the image that `just lint` checks with bootc container lint; BATS under `just test` covers their externally visible contracts.
* No hard-coded paths for sysroot, cache, or repository locations, and no hard-coded ComposeFS toggle: use the environment variables in [architecture.md](architecture.md).

### INI / mkosi config

* Use mkosi's section headers and keep settings in their designated layer: shared settings in `mkosi.conf`/`mkosi.conf.d/`, profile-specific settings in `mkosi.profiles/<name>/`.
* Keep one setting per line, no trailing whitespace, and reference the local repository through `mkosi.conf.d/10-local-repo.conf`.
* Do not add `ExtraTrees=` entries for payload: mkosi discovers `mkosi.extra/` and profile `mkosi.extra/` trees automatically.
* Quadlet files in `mkosi.extra/etc/containers/systemd/` put the `# renovate:` digest annotation directly above `Image=`.

### Just

* Recipes live in `Justfile`; the public interface is `just build base|workstation`, `just packages`, `just check`, `just test`, `just lint`, `just clean`. Do not add a second convention for the same action. `just check` validates `base,bootc` and `workstation,bootc` with `mkosi cat-config`, then runs `just test`.
* Express recipe dependencies explicitly so `just test` cannot pass on a stale repository or image. Keep generated outputs under the ignored directories.

### JSON

* Two-space indentation, double-quoted keys and strings, no trailing commas, no comments.
* `renovate.json5` keeps its extension but must remain strict JSON: validate with `jq empty renovate.json5`.

### YAML

* Two-space indentation, no tabs, no trailing whitespace. Keep workflow jobs small and name them after the check they perform.
* Skill frontmatter in `docs/skills/**` must include `name`, `version`, `last_updated`, `one_line_purpose`, `entry_point`, `category`, `scope`, `dependencies`, `tags`, and `description`.

## Executable bits

Scripts invoked directly must be executable in git (`build_scripts/**/*.sh`, `containers/builder/entrypoint.sh`, `scripts/packages/build-all.sh`, `scripts/packages/update-checksums.sh`, `usr/libexec/kyanite-brew-preinstall`, `usr/bin/brew-preinstall`, and relevant `.preinstall` hooks). Data files, configs, and docs must not be. Check the mode with `git diff --summary` before committing.

## Commits

Use conventional commits: `type(scope): imperative summary`.

* Types: `feat`, `fix`, `docs`, `build`, `chore`, `refactor`, `test`, `ci`.
* Scopes: `mkosi`, `packages`, `system-files`, `docs`, `tests`, `ci`, `renovate`.
* Code and its documentation update are one companion commit; the body lists the docs changed. No documentation follow-up commits.

Example:

```text
fix(brew): make preinstall idempotent after image update

Docs: docs/architecture.md, docs/skills/brew-lifecycle/SKILL.md
```

## Required documentation updates

Any architecture, package, service, image, or workflow change MUST update the matching document in `docs/` in the same change. Short mapping (full table and gates in `AGENTS.md`):

| Changed path | Required doc |
| --- | --- |
| `mkosi.conf`, `mkosi.conf.d/**`, `mkosi.profiles/**`, `build_scripts/**`, `Justfile` | `docs/architecture.md` |
| Image IDs, outputs, registry, user-facing commands | `README.md` + `docs/architecture.md` |
| `packages/**`, `scripts/packages/**`, `repos/**`, `containers/builder/**`, `renovate.json5` | `docs/packages.md` |
| Brew preinstall files and units | `docs/skills/brew-lifecycle/SKILL.md` + `docs/architecture.md` |
| Flatpak preinstall files and units | `docs/skills/flatpak-lifecycle/SKILL.md` + `docs/architecture.md` |
| `mkosi.extra/etc/containers/systemd/**`, `mkosi.extra/etc/containers/policy.json` | `docs/architecture.md` + `docs/packages.md` |
| `tests/**`, `.github/workflows/**` | `docs/testing.md` |
| New skills / routing changes | `docs/SKILL.md` |

## Before hand-off

Run the applicable checks from [testing.md](testing.md): `just check`, `just lint`, `just test`, plus `just packages`, `just build base|workstation`, `jq empty renovate.json5`, and QEMU E2E when the change can affect boot. Record only results you actually observed.
