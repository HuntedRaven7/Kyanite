#!/usr/bin/env bats

load test_helper.bash

setup() {
    ROOT="$(kyanite_repo_root)"
    TMP="$(ky_tmpdir)"
}

teardown() {
    [ -z "${TMP:-}" ] || rm -rf "$TMP"
}

@test "scanner detects each forbidden token" {
    local probe="$TMP/probe.txt"
    printf '%s\n%s\n%s\n%s\n' \
        "$KY_FORBIDDEN_A" "$KY_FORBIDDEN_B" \
        "$KY_FORBIDDEN_C" "$KY_FORBIDDEN_D" > "$probe"
    [ "$(ky_scan_forbidden "$probe" | wc -l)" -eq 4 ]
}

@test "repository text files contain no forbidden tokens" {
    local hits
    hits="$(ky_scan_forbidden "$ROOT")"
    if [ -n "$hits" ]; then
        printf 'forbidden names found:\n%s\n' "$hits" >&2
        return 1
    fi
}
