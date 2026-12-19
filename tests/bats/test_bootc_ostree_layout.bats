#!/usr/bin/env bats

load test_helper.bash

setup() {
    ROOT="$(kyanite_repo_root)"
    SCRIPT="$ROOT/build_scripts/bootc/ostree-layout.sh"
    TMP="$(ky_tmpdir)"
    SYSROOT="$TMP/sysroot"
    CONF="$SYSROOT/usr/lib/ostree/prepare-root.conf"
    mkdir -p "$SYSROOT/usr/lib/ostree"
}

teardown() {
    [ -z "${TMP:-}" ] || rm -rf "$TMP"
}

layout() {
    env KYANITE_SYSROOT="$SYSROOT" "$SCRIPT" "$@"
}

@test "composefs is enabled by default" {
    run layout
    [ "$status" -eq 0 ]
    ky_assert_line '^\[composefs\]$' "$CONF"
    ky_assert_line '^enabled[[:space:]]*=[[:space:]]*yes$' "$CONF"
    ky_assert_line '^\[sysroot\]$' "$CONF"
    ky_assert_line '^readonly[[:space:]]*=[[:space:]]*true$' "$CONF"
}

@test "composefs can be disabled explicitly" {
    run env KYANITE_SYSROOT="$SYSROOT" KYANITE_COMPOSEFS=no "$SCRIPT"
    [ "$status" -eq 0 ]
    ky_assert_line '^enabled[[:space:]]*=[[:space:]]*no$' "$CONF"
    ! grep -Eq '^enabled[[:space:]]*=[[:space:]]*yes$' "$CONF"
}

@test "invalid composefs settings are rejected" {
    run env KYANITE_SYSROOT="$SYSROOT" KYANITE_COMPOSEFS=perhaps "$SCRIPT"
    [ "$status" -ne 0 ]
}

@test "aarch64 disables composefs unless forced" {
    run env KYANITE_SYSROOT="$SYSROOT" KYANITE_ARCH=aarch64 "$SCRIPT"
    [ "$status" -eq 0 ]
    ky_assert_line '^enabled[[:space:]]*=[[:space:]]*no$' "$CONF"

    rm -f "$CONF"
    run env KYANITE_SYSROOT="$SYSROOT" KYANITE_ARCH=aarch64 \
        KYANITE_FORCE_COMPOSEFS=1 "$SCRIPT"
    [ "$status" -eq 0 ]
    ky_assert_line '^enabled[[:space:]]*=[[:space:]]*yes$' "$CONF"
}

@test "layout is idempotent" {
    run layout
    [ "$status" -eq 0 ]
    local before
    before="$(sha256sum "$CONF" | cut -d' ' -f1)"
    run layout
    [ "$status" -eq 0 ]
    [ "$(sha256sum "$CONF" | cut -d' ' -f1)" = "$before" ]
}

@test "var aliases are symlinks with valid targets" {
    run layout
    [ "$status" -eq 0 ]
    [ -d "$SYSROOT/var" ]
    local link count=0
    while IFS= read -r -d '' link; do
        count=$((count + 1))
        [ -e "$link" ] || {
            printf 'dangling symlink: %s\n' "$link" >&2
            return 1
        }
    done < <(find "$SYSROOT/var" -type l -print0)
    [ "$count" -gt 0 ]
}

@test "tmpfiles.d has a kyanite configuration" {
    run layout
    [ "$status" -eq 0 ]
    local found=0 f
    while IFS= read -r f; do
        grep -Eq '^(d|L|z)[[:space:]]+/var/' "$f" && found=1
    done < <(find "$SYSROOT" -path '*/tmpfiles.d/*' -type f -print)
    [ "$found" -eq 1 ]
}
