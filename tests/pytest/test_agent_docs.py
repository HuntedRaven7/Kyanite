import re

SKILLS = (
    "image-build",
    "package-maintenance",
    "brew-lifecycle",
    "flatpak-lifecycle",
    "acceptance-evidence",
    "agent-workflow",
)


def test_skill_router_covers_every_canonical_skill(repo_root):
    router = (repo_root / "docs" / "SKILL.md").read_text(encoding="utf-8")
    assert re.search(r"(?m)^entry_point: docs/SKILL\.md$", router)
    for skill in SKILLS:
        assert f"skills/{skill}/SKILL.md" in router
        path = repo_root / "docs" / "skills" / skill / "SKILL.md"
        assert path.is_file()
        body = path.read_text(encoding="utf-8")
        assert body.startswith("---\n")
        assert re.search(r"(?m)^name:\s*\S+", body)
        assert re.search(r"(?m)^description:\s*\S+", body)


def test_agents_doc_mapping_and_mandatory_rule(repo_root):
    agents = (repo_root / "AGENTS.md").read_text(encoding="utf-8")
    assert re.search(r"MUST.{0,12}update the matching document in .{0,12}docs/", agents)
    assert "incomplete and must not be merged" in agents

    rows = [
        line
        for line in agents.splitlines()
        if line.startswith("|") and "docs/" in line
    ]
    assert any("tests/**" in row and "docs/testing.md" in row for row in rows)
    assert any("mkosi.profiles/**" in row and "docs/architecture.md" in row for row in rows)
    assert any("mkosi.extra/**" in row and "docs/architecture.md" in row for row in rows)
    assert any("mkosi.extra" in row and "docs/packages.md" in row for row in rows)
    assert any("packages/**" in row and "docs/packages.md" in row for row in rows)
    assert any("renovate.json5" in row and "docs/packages.md" in row for row in rows)

    copilot = (repo_root / ".github" / "copilot-instructions.md").read_text(
        encoding="utf-8"
    )
    assert "AGENTS.md" in copilot
    assert "docs/" in copilot


def test_harness_pointers_resolve_to_canonical_docs(repo_root):
    assert not (repo_root / ".claude").exists()
    assert not (repo_root / ".omp").exists()
    assert not (repo_root / ".github" / "skills").exists()

    pointers = list((repo_root / ".agents").glob("**/*.md"))
    assert (repo_root / ".agents" / "skills" / "kyanite-review.md") in pointers
    for pointer in pointers:
        text = pointer.read_text(encoding="utf-8")
        assert "AGENTS.md" in text, pointer
        assert "docs/skills/acceptance-evidence/SKILL.md" in text, pointer
        candidates = re.findall(r"`([^`]+)`", text) + re.findall(r"\]\(([^)]+)\)", text)
        for candidate in candidates:
            if (
                not candidate
                or candidate.startswith(("http:", "https:", "#"))
                or "*" in candidate
                or " " in candidate
            ):
                continue
            assert (repo_root / candidate).exists(), (pointer, candidate)
