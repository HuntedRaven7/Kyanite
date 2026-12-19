#!/usr/bin/env bats

load test_helper.bash

setup() {
    ROOT="$(kyanite_repo_root)"
}

@test "required documentation exists" {
    local doc
    for doc in README.md AGENTS.md docs/SKILL.md docs/architecture.md \
        docs/homelab.md docs/packages.md docs/testing.md docs/contributing.md \
        .github/copilot-instructions.md; do
        [ -f "$ROOT/$doc" ] || {
            printf 'missing doc: %s\n' "$doc" >&2
            return 1
        }
    done
    for skill in image-build package-maintenance brew-lifecycle \
        flatpak-lifecycle acceptance-evidence agent-workflow; do
        [ -f "$ROOT/docs/skills/$skill/SKILL.md" ]
    done
}

@test "documentation is free of forbidden tokens" {
    local hits
    hits="$(ky_scan_forbidden "$ROOT/docs")"
    hits="$hits$(ky_scan_forbidden "$ROOT/README.md")"
    hits="$hits$(ky_scan_forbidden "$ROOT/AGENTS.md")"
    [ -z "$hits" ]
}

@test "AGENTS.md requires matching doc updates" {
    local agents="$ROOT/AGENTS.md"
    ky_assert_line 'MUST.{0,12}update the matching document in .{0,12}docs/' "$agents"
    ky_assert_line 'incomplete and must not be merged' "$agents"
    grep -Eq 'tests/\*\*.*docs/testing\.md' "$agents"
}

@test "AGENTS.md names the mkosi-native payload layout" {
    local agents="$ROOT/AGENTS.md"
    ky_assert_line 'mkosi\.extra/' "$agents"
}

@test "homelab is documented but has no mkosi profile" {
    [ -f "$ROOT/docs/homelab.md" ]
    [ ! -e "$ROOT/mkosi.profiles/homelab" ]
    ! find "$ROOT/mkosi.profiles" -maxdepth 1 -iname '*homelab*' -print | grep -q .
}
