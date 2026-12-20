import re
from pathlib import Path

import pytest

ARRAY_RE = re.compile(
    r"(?m)^\s*(source(?:_[a-z0-9_]+)?|sha(?:256|512)sums(?:_[a-z0-9_]+)?|"
    r"b2sums(?:_[a-z0-9_]+)?)\s*=\s*\((.*?)\)",
    re.S | re.I,
)
TOKEN_RE = re.compile(r"""['"]([^'"]*)['"]""")


def read_recipes(repo_root):
    return sorted((repo_root / "packages").glob("*/PKGBUILD")) + sorted(
        (repo_root / "packages").glob("*/*/PKGBUILD")
    )


def parse_arrays(text):
    # Keep quoted values verbatim (a '#' may be part of a URL fragment) but
    # drop comments, including inline ones: a ')' in a trailing comment would
    # otherwise end the array match early and hide later checksum entries.
    text = re.sub(
        r"""(['"]).*?\1|#[^\n]*""",
        lambda match: match.group(0) if match.group(0)[0] in "'\"" else "",
        text,
    )
    arrays = {}
    for match in ARRAY_RE.finditer(text):
        name = match.group(1).lower()
        arrays.setdefault(name, []).extend(TOKEN_RE.findall(match.group(2)))
    return arrays


def is_signature_source(source):
    # A PKGBUILD source is either "file::url" or a bare file/URL; a detached
    # signature ends in .asc or .sig on either side of the "::" separator.
    return any(part.endswith((".asc", ".sig")) for part in source.split("::", 1))


def is_real_digest(value, array_name):
    if value == "SKIP":
        return False
    length = 128 if "sha512" in array_name else 64
    return bool(re.fullmatch(rf"[0-9a-fA-F]{{{length}}}", value))


def test_all_recipes_have_checksums(repo_root):
    recipes = read_recipes(repo_root)
    assert recipes, "no PKGBUILD files found"

    for recipe in recipes:
        text = recipe.read_text(encoding="utf-8")
        arrays = parse_arrays(text)
        sources = {
            name: values
            for name, values in arrays.items()
            if name.startswith("source")
        }
        checksums = [
            (name, values) for name, values in arrays.items() if "sums" in name
        ]
        assert checksums, f"no checksum arrays in {recipe}"
        has_validpgpkeys = bool(
            re.search(r"(?m)^[ \t]*validpgpkeys[ \t]*=[ \t]*\(", text)
        )

        for name, values in sources.items():
            suffix = name[len("source") :]
            candidates = [
                (key, values_for)
                for key, values_for in checksums
                if key.endswith(suffix)
            ] or checksums
            for index, source in enumerate(values):
                if "git+" in source:
                    continue
                signature = is_signature_source(source)
                if signature:
                    assert has_validpgpkeys, (
                        f"signature source {source!r} in {recipe} needs validpgpkeys"
                    )
                assert any(
                    len(values_for) > index
                    and (
                        values_for[index] == "SKIP"
                        if signature
                        else is_real_digest(values_for[index], key)
                    )
                    for key, values_for in candidates
                ), f"invalid or missing checksum for {source!r} in {recipe}"


def test_checksum_values_are_real_digests(repo_root):
    seen_sha256 = seen_sha512 = False
    for recipe in read_recipes(repo_root):
        arrays = parse_arrays(recipe.read_text(encoding="utf-8"))
        for name, values in arrays.items():
            if "sums" not in name:
                continue
            length = 128 if "sha512" in name else 64 if "sha256" in name else 0
            for value in values:
                if value == "SKIP":
                    continue
                assert re.fullmatch(r"[0-9a-fA-F]+", value), (recipe, name, value)
                if length:
                    assert len(value) == length, (recipe, name, value)
                seen_sha256 |= "sha256" in name
                seen_sha512 |= "sha512" in name
    assert seen_sha256 and seen_sha512


def test_renovate_comments_use_datasource_syntax(repo_root):
    comments = []
    for recipe in read_recipes(repo_root):
        for line in recipe.read_text(encoding="utf-8").splitlines():
            if "renovate:" in line:
                comments.append((recipe, line))
                assert re.search(
                    r"renovate:\s*datasource=[^\s#]+[ \t]+depName=[^\s#]+", line
                ), (recipe, line)
    assert comments


def test_umbriel_commit_pin_is_a_full_sha(repo_root):
    text = (repo_root / "packages" / "umbriel" / "PKGBUILD").read_text(
        encoding="utf-8"
    )
    match = re.search(r"(?m)^_commit=([0-9a-fA-F]+)[ \t]+#[ \t]*renovate:", text)
    assert match
    assert re.fullmatch(r"[0-9a-f]{40}", match.group(1))
