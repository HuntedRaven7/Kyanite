import re

WORKFLOWS = (
    "ci.yml",
    "build-images.yml",
    "build-packages.yml",
    "update-checksums.yml",
    "e2e-qemu.yml",
)

# Built from fragments so this contract test contains none of the names it bans.
FORBIDDEN = (
    "om" + "archy",
    "oma" + "com",
    "ameth" + "yris",
    "mkosi-arch" + "-bootc",
)


def workflow_text(repo_root, name):
    return (repo_root / ".github" / "workflows" / name).read_text(encoding="utf-8")


def test_all_workflows_exist(repo_root):
    for name in WORKFLOWS:
        assert (repo_root / ".github" / "workflows" / name).is_file()


def test_ci_runs_local_gates(repo_root):
    texts = "\n".join(workflow_text(repo_root, name) for name in WORKFLOWS)
    ci = workflow_text(repo_root, "ci.yml")
    # `just check` runs the same local gates as `just test`, plus the rest.
    assert "just check" in ci or "just test" in ci, (
        "ci.yml must run the local test gate via 'just check' or 'just test'"
    )
    assert "just lint" in texts


def test_ci_validates_both_profile_combinations(repo_root):
    ci = workflow_text(repo_root, "ci.yml")
    cat_config_calls = re.findall(r"mkosi cat-config[^\n]*profile=([^\s]+)", ci)
    assert "base,bootc" in cat_config_calls
    assert "workstation,bootc" in cat_config_calls


def test_build_images_pins_mkosi_action(repo_root):
    text = workflow_text(repo_root, "build-images.yml")
    matches = re.findall(r"uses:\s*systemd/mkosi@([^\s]+)", text)
    assert matches
    assert all(re.fullmatch(r"[0-9a-f]{40}", sha) for sha in matches)


def test_build_images_runs_on_pull_requests_without_publishing(repo_root):
    text = workflow_text(repo_root, "build-images.yml")
    assert re.search(r"(?m)^\s+pull_request:\s*$", text)
    conditions = re.findall(r"(?m)^\s+if: (.+)$", text)
    assert len(conditions) == 2
    assert all("github.event_name != 'pull_request'" in condition for condition in conditions)


def test_workflows_are_free_of_forbidden_names(repo_root):
    for name in WORKFLOWS:
        text = workflow_text(repo_root, name)
        for token in FORBIDDEN:
            assert token.lower() not in text.lower(), (name, token)
