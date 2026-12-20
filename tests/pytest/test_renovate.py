import json

import pytest


@pytest.fixture(scope="module")
def renovate(repo_root):
    # renovate.json5 is deliberately strict JSON so jq and json.loads agree.
    text = (repo_root / "renovate.json5").read_text(encoding="utf-8")
    return json.loads(text)


def test_config_has_three_regex_managers(renovate):
    managers = [
        manager
        for manager in renovate["customManagers"]
        if manager["customType"] == "regex"
    ]
    assert len(managers) == 3
    assert {manager["description"] for manager in managers} == {
        "PKGBUILD pkgver annotated with datasource, depName, and optional registryUrl",
        "Umbriel source pin as a gitHash update",
        "Quadlet Image= digest pin with a preceding renovate datasource/depName comment",
    }


def test_pkgver_manager_accepts_datasource_and_depname(renovate):
    manager = next(
        manager
        for manager in renovate["customManagers"]
        if "pkgver annotated" in manager["description"]
    )
    assert "**/PKGBUILD" in manager["managerFilePatterns"]
    regex = manager["matchStrings"][0]
    assert "currentValue" in regex
    assert "datasource=(?<datasource>" in regex
    assert "depName=(?<depName>" in regex
    assert "registryUrl" in regex


def test_umbriel_manager_pins_a_full_commit(renovate):
    manager = next(
        manager
        for manager in renovate["customManagers"]
        if "Umbriel" in manager["description"]
    )
    assert manager["datasourceTemplate"] == "github-commits"
    assert manager["versioningTemplate"] == "gitHash"
    regex = manager["matchStrings"][0]
    assert "[0-9a-fA-F]{40}" in regex
    assert "noctalia-dev/umbriel" in regex


def test_docker_digest_manager_matches_container_files(renovate):
    manager = next(
        manager
        for manager in renovate["customManagers"]
        if "Quadlet" in manager["description"]
    )
    assert manager["datasourceTemplate"] == "docker"
    assert "**/*.container" in manager["managerFilePatterns"]
    regex = manager["matchStrings"][0]
    assert "currentDigest" in regex
    assert "sha256:[0-9a-f]{64}" in regex
