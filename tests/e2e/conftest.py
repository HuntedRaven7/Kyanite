from pathlib import Path

import pytest


def pytest_configure(config):
    config.addinivalue_line(
        "markers",
        "e2e: host-dependent QEMU boot test; skipped when required tools are absent",
    )


@pytest.fixture(scope="session")
def repo_root():
    return Path(__file__).resolve().parents[2]
