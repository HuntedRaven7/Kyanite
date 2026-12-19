"""Host-dependent boot test.

Skipped unless qemu-system-x86_64, qemu-img, podman, mkosi, bootc and just are
all installed. A run requires a host with /dev/kvm (see
.github/workflows/e2e-qemu.yml); all state lives under pytest's tmp_path and
every podman resource is removed in a finally block.
"""

import os
import re
import shutil
import subprocess
import time
import uuid

import pytest

REQUIRED_TOOLS = ("qemu-system-x86_64", "podman", "mkosi", "bootc", "just")
MISSING_TOOLS = [tool for tool in REQUIRED_TOOLS if shutil.which(tool) is None]

pytestmark = [
    pytest.mark.e2e,
    pytest.mark.skipif(
        bool(MISSING_TOOLS),
        reason="missing host tools: " + ", ".join(MISSING_TOOLS),
    ),
]

READY_MARKER = re.compile(
    r"(?:login:|cloud-init.*(?:ready|finished)|kyanite.*ready)", re.IGNORECASE
)
BOOT_TIMEOUT_SECONDS = 300


def run(command, *, cwd=None, env=None, check=True, timeout=900):
    return subprocess.run(
        command,
        cwd=cwd,
        env=env,
        check=check,
        timeout=timeout,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )


def copy_source_tree(repo_root, destination):
    ignored = shutil.ignore_patterns(
        ".git", "mkosi.output", "mkosi.cache", "mkosi.tools",
        "mkosi.builddir", ".cache", "packages/repo",
    )
    tree = shutil.copytree(repo_root, destination, ignore=ignored)
    for payload in ("mkosi.extra", "mkosi.profiles"):
        assert (tree / payload).is_dir(), f"source copy is missing {payload}/"
    return tree


def build_base_image(source_tree):
    # The temporary copy excludes packages/repo, so generate the local
    # package repository inside it before mkosi binds it into the image.
    packages_root = source_tree / "packages" / "repo"
    build_env = {**os.environ, "KYANITE_PACKAGES_ROOT": str(packages_root)}
    run(["just", "packages"], cwd=source_tree, env=build_env)
    run(["just", "build", "base"], cwd=source_tree, env=build_env)
    outputs = sorted(
        (source_tree / "mkosi.output").glob("kyanite-base_*"),
        key=lambda path: path.stat().st_mtime_ns,
        reverse=True,
    )
    assert outputs, "just build base produced no kyanite-base_* output"
    return outputs[0]


def podman(command, *, check=True):
    return run(["podman", *command], check=check)


def load_image(output_dir, tag):
    result = podman(["load", "-i", str(output_dir)])
    match = re.search(r"(?mi)^Loaded image[^\n]*?:\s*(\S+)", result.stdout)
    if match:
        reference = match.group(1)
    else:
        ids = podman(["images", "--format", "{{.ID}}", "--sort", "created"]).stdout
        reference = ids.splitlines()[0].strip()
    assert reference, "podman load did not report a loaded image"
    podman(["tag", reference, tag])


def cat_in_image(tag, path, *, check=True):
    return run(
        ["podman", "run", "--rm", "--entrypoint=cat", tag, path], check=check
    )


def install_to_disk(tag, disk):
    podman(
        [
            "run", "--rm", "--privileged", "--pid=host",
            "-v", "/var/lib/containers:/var/lib/containers",
            "-v", "/etc/containers:/etc/containers",
            "-v", "/dev:/dev",
            "-v", f"{disk.parent}:/data",
            "--entrypoint=bootc", tag,
            "install", "to-disk", "--composefs-backend",
            "--via-loopback", f"/data/{disk.name}",
            "--filesystem", "ext4", "--wipe", "--bootloader", "systemd",
        ]
    )
    assert disk.exists() and disk.stat().st_size > 0


def boot_vm(disk, serial_log):
    command = [
        "qemu-system-x86_64", "-m", "4096", "-nographic",
        "-drive", f"file={disk},format=qcow2",
        "-netdev", "user,id=n1",
        "-device", "virtio-net-pci,netdev=n1",
    ]
    with serial_log.open("wb") as log:
        vm = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + BOOT_TIMEOUT_SECONDS
            while time.monotonic() < deadline:
                if vm.poll() is not None:
                    pytest.fail(f"QEMU exited early with {vm.returncode}")
                text = serial_log.read_text(encoding="utf-8", errors="replace")
                if READY_MARKER.search(text):
                    return
                time.sleep(2)
            pytest.fail(f"no login prompt or ready marker within {BOOT_TIMEOUT_SECONDS}s; see {serial_log}")
        finally:
            if vm.poll() is None:
                vm.terminate()
                try:
                    vm.wait(timeout=15)
                except subprocess.TimeoutExpired:
                    vm.kill()
                    vm.wait(timeout=15)


def test_base_image_boots(repo_root, tmp_path):
    source_tree = copy_source_tree(repo_root, tmp_path / "source")
    image_dir = build_base_image(source_tree)
    tag = f"localhost/kyanite-base:e2e-{uuid.uuid4().hex[:12]}"
    try:
        load_image(image_dir, tag)

        lint = podman(
            ["run", "--rm", "--entrypoint=bootc", tag, "container", "lint"]
        )
        assert lint.returncode == 0

        prepare_root = cat_in_image(
            tag, "/usr/lib/ostree/prepare-root.conf"
        ).stdout
        assert "[composefs]" in prepare_root
        assert re.search(r"enabled\s*=\s*yes", prepare_root)

        # cat is the read primitive we have inside the image: a readable state
        # file returns content, and a state directory reports "Is a directory".
        # A missing /run/bootc reports "No such file or directory" instead.
        state = cat_in_image(tag, "/run/bootc", check=False)
        assert state.returncode == 0 or "is a directory" in state.stdout.lower()

        disk = tmp_path / "disk.qcow2"
        run(["qemu-img", "create", "-f", "qcow2", str(disk), "20G"])
        install_to_disk(tag, disk)
        boot_vm(disk, tmp_path / "serial.log")
    finally:
        podman(["image", "rm", "-f", tag], check=False)


@pytest.fixture(autouse=True)
def _require_qemu_img():
    if shutil.which("qemu-img") is None:
        pytest.skip("missing host tool: qemu-img")
