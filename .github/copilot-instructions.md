# Copilot instructions

Read [AGENTS.md](../AGENTS.md) before making any change, then read [docs/SKILL.md](../docs/SKILL.md) and open only the skill relevant to the task. Keep each change inside its documented scope and update the matching document under `docs/` in the same change.

Two absolute rules:

1. Never write the forbidden upstream project name or its abbreviated form, in any case, in any file, and never reference that source.
2. Never invent a checksum, digest, or version metadata. Only use values verified from upstream; escalate when they are unavailable.

Verification commands and human gates are defined in `AGENTS.md`.
