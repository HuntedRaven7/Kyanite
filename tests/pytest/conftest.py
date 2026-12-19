from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]


def pytest_configure(config):
    config.addinivalue_line(
        "markers",
        "e2e: host-dependent QEMU boot test; skipped when required tools are absent",
    )


@pytest.fixture(scope="session")
def repo_root():
    return REPO_ROOT
