import configparser
import re

import pytest


def load_config(path):
    parser = configparser.ConfigParser(strict=False, interpolation=None)
    parser.optionxform = str.lower
    with path.open(encoding="utf-8") as stream:
        parser.read_file(stream)
    return parser


def section(parser, name):
    for candidate in parser.sections():
        if candidate.lower() == name.lower():
            return parser[candidate]
    pytest.fail(f"missing section [{name}]")


@pytest.mark.parametrize(
    ("profile", "image_id"),
    [("base", "kyanite-base"), ("workstation", "kyanite-workstation")],
)
def test_profile_identity(repo_root, profile, image_id):
    parser = load_config(repo_root / "mkosi.profiles" / profile / "mkosi.conf")
    assert section(parser, "output")["imageid"] == image_id
    assert section(parser, "content")["hostname"] == image_id


def test_profiles_are_modular(repo_root):
    profiles = sorted(
        path.name
        for path in (repo_root / "mkosi.profiles").iterdir()
        if path.is_dir()
    )
    assert profiles == ["base", "bootc", "workstation"]
    for profile in profiles:
        assert (repo_root / "mkosi.profiles" / profile / "mkosi.conf").is_file()


def test_bootc_is_a_label_only_mixin(repo_root):
    path = repo_root / "mkosi.profiles" / "bootc" / "mkosi.conf"
    text = path.read_text(encoding="utf-8")
    parser = load_config(path)
    assert not re.search(r"(?mi)^imageid=", text)
    assert section(parser, "output")["format"] == "oci"
    assert "containers.bootc=1" in section(parser, "output")["ocilabels"]
    assert section(parser, "content")["bootable"].lower() == "no"


def test_mkosi_native_payload_trees_exist(repo_root):
    containers = repo_root / "mkosi.extra" / "etc" / "containers"
    assert (repo_root / "mkosi.extra").is_dir()
    assert (containers / "systemd").is_dir()
    assert (containers / "policy.json").is_file()
    assert (repo_root / "mkosi.profiles" / "workstation" / "mkosi.extra").is_dir()


def test_no_payload_tree_extra_trees_remain(repo_root):
    configs = [repo_root / "mkosi.conf"]
    configs.extend(sorted((repo_root / "mkosi.conf.d").glob("*.conf")))
    configs.extend(sorted((repo_root / "mkosi.profiles").glob("*/mkosi.conf")))
    for path in configs:
        text = path.read_text(encoding="utf-8")
        assert not re.search(r"(?m)^ExtraTrees=", text), path


def test_pacman_database_symlink_is_declared_in_tmpfiles(repo_root):
    text = (repo_root / "mkosi.profiles/bootc/mkosi.postinst.chroot").read_text(
        encoding="utf-8"
    )
    assert "L /var/lib/pacman - - - - ../../usr/lib/sysimage/pacman" in text
    assert "ln -sfn ../../usr/lib/sysimage/pacman /var/lib/pacman" not in text
    assert "mv /var/lib/pacman /usr/lib/sysimage/pacman" in text


def test_local_repo_sandbox_trees_are_declared(repo_root):
    text = "\n".join(
        path.read_text(encoding="utf-8")
        for path in (repo_root / "mkosi.conf.d").glob("*.conf")
    )
    assert "SandboxTrees=repos/kyanite.conf:/etc/pacman.d/kyanite.conf" in text
    assert "SandboxTrees=packages/repo:/var/cache/kyanite-repo" in text
