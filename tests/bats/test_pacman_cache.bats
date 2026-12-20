#!/usr/bin/env bats

load test_helper.bash

setup() {
    ROOT="$(kyanite_repo_root)"
    SETUP="$ROOT/build_scripts/cache/setup-pacman-cache.sh"
    SYNC="$ROOT/build_scripts/cache/sync-pacman-cache.sh"
    TMP="$(ky_tmpdir)"
    CACHE="$TMP/cache"
}

teardown() {
    [ -z "${TMP:-}" ] || rm -rf "$TMP"
}

@test "setup creates the cache directory and prints its paths" {
    run env KYANITE_CACHE_ROOT="$CACHE" "$SETUP"
    [ "$status" -eq 0 ]
    [ -d "$CACHE/pkg" ]
    printf '%s\n' "$output" | grep -Eq "^CACHE_DIR=$CACHE\$"
    printf '%s\n' "$output" | \
        grep -Eq "^SANDBOX_TREE=$CACHE/pkg:/var/cache/pacman/pkg\$"
}

@test "setup defaults to .cache/pacman relative to the working directory" {
    cd "$TMP"
    run env -u KYANITE_CACHE_ROOT "$SETUP"
    [ "$status" -eq 0 ]
    [ -d "$TMP/.cache/pacman/pkg" ]
    printf '%s\n' "$output" | grep -Eq "^CACHE_DIR=$TMP/\.cache/pacman\$"
}

@test "setup prints exactly one mkosi sandbox-tree argument" {
    run env KYANITE_CACHE_ROOT="$CACHE" "$SETUP" --print-mkosi-args
    [ "$status" -eq 0 ]
    [ "$(wc -l <<<"$output")" -eq 1 ]
    [ "$output" = "--sandbox-tree=$CACHE/pkg:/var/cache/pacman/pkg" ]
}

@test "sandbox tree arguments never carry a :z suffix" {
    run env KYANITE_CACHE_ROOT="$CACHE" "$SETUP" --print-mkosi-args
    [ "$status" -eq 0 ]
    ! grep -q ':z' <<<"$output"
    ! grep -q ':z' "$SETUP"
    [ -f "$SYNC" ] && ! grep -q ':z' "$SYNC"
}

@test "sync reports paths and uses link-dest" {
    local src="$CACHE/workstation/pkg" dest="$CACHE/shared/pkg"
    mkdir -p "$src"
    printf 'package fixture\n' > "$src/example-1-1.pkg.tar.zst"

    run env KYANITE_CACHE_ROOT="$CACHE" "$SYNC" workstation
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -Eq "^SOURCE=$src\$"
    printf '%s\n' "$output" | grep -Eq "^DEST=$dest\$"
    printf '%s\n' "$output" | grep -Eq "^LINK_DEST=$dest\$"
    [ -f "$dest/example-1-1.pkg.tar.zst" ]

    grep -Eq -- '--link-dest' "$SYNC"
    ! grep -q ':z' "$SYNC"
    ! grep -q ':z' <<<"$output"
}
