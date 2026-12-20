#!/usr/bin/env bats

load test_helper.bash

setup() {
    ROOT="$(kyanite_repo_root)"
    QUADLETS="$ROOT/mkosi.extra/etc/containers/systemd"
}

@test "container policy is part of the mkosi payload" {
    [ -f "$ROOT/mkosi.extra/etc/containers/policy.json" ]
    [ -f "$ROOT/mkosi.extra/etc/containers/registries.d/kyanite.yaml" ]
}

@test "all three distro containers exist" {
    for name in ubuntu fedora centos; do
        [ -f "$QUADLETS/$name.container" ]
    done
}

@test "images are pinned by real sha256 digests" {
    local f
    for f in "$QUADLETS"/*.container; do
        ky_assert_line '^Image=[^@[:space:]]+@sha256:[0-9a-f]{64}[[:space:]]*$' "$f"
    done
}

@test "a Renovate datasource comment precedes each Image" {
    local f line_number comment
    for f in "$QUADLETS"/*.container; do
        line_number="$(grep -n '^Image=' "$f" | head -1 | cut -d: -f1)"
        [ -n "$line_number" ]
        comment="$((line_number - 1))"
        sed -n "${comment}p" "$f" | \
            grep -Eq '^[[:space:]]*#[[:space:]]*renovate:[[:space:]]*datasource=docker[[:space:]]+depName='
    done
}

@test "containers allocate a TTY and keep stdin open" {
    local f
    for f in "$QUADLETS"/*.container; do
        # Quadlet exposes these either as explicit keys or through PodmanArgs.
        grep -Eiq '(^[[:space:]]*TTY=(yes|true)|--tty)' "$f"
        grep -Eiq '(^[[:space:]]*(OpenStdin=(yes|true)|StandardInput=tty)|--interactive)' "$f"
    done
}

@test "containers are wanted by the default target" {
    local f
    for f in "$QUADLETS"/*.container; do
        ky_assert_line '^WantedBy=default\.target[[:space:]]*$' "$f"
    done
}

@test "no lowercase-name violations or forbidden tokens in quadlets" {
    local hits
    hits="$(ky_scan_forbidden "$QUADLETS")"
    [ -z "$hits" ]
}
