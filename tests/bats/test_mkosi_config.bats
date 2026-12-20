#!/usr/bin/env bats

load test_helper.bash

setup() {
    ROOT="$(kyanite_repo_root)"
}

@test "all mkosi profiles exist" {
    for profile in base workstation bootc; do
        [ -f "$ROOT/mkosi.profiles/$profile/mkosi.conf" ] || {
            printf 'missing profile: %s\n' "$profile" >&2
            return 1
        }
    done
}

@test "base profile has a stable image identity" {
    local conf="$ROOT/mkosi.profiles/base/mkosi.conf"
    ky_assert_line '^ImageId=kyanite-base$' "$conf"
    ky_assert_line '^Hostname=kyanite-base$' "$conf"
}

@test "workstation profile has a stable image identity" {
    local conf="$ROOT/mkosi.profiles/workstation/mkosi.conf"
    ky_assert_line '^ImageId=kyanite-workstation$' "$conf"
    ky_assert_line '^Hostname=kyanite-workstation$' "$conf"
}

@test "bootc profile is a label-only mixin" {
    local conf="$ROOT/mkosi.profiles/bootc/mkosi.conf"
    ! grep -Eq '^[[:space:]]*ImageId=' "$conf"
    ky_assert_line '^Format=oci$' "$conf"
    ky_assert_line '^OciLabels=.*containers\.bootc=1' "$conf"
    ky_assert_line '^Bootable=no$' "$conf"
}

@test "local repository and pacman config are sandbox trees" {
    local found=0 f
    while IFS= read -r f; do
        if grep -Eq '^SandboxTrees=repos/kyanite\.conf:/etc/pacman\.d/kyanite\.conf$' "$f" &&
           grep -Eq '^SandboxTrees=packages/repo:/var/cache/kyanite-repo$' "$f"; then
            found=1
        fi
    done < <(find "$ROOT" -path "$ROOT/.git" -prune -o -name '*.conf' -type f -print)
    [ "$found" -eq 1 ]
}

@test "mkosi-native payload trees are present" {
    [ -d "$ROOT/mkosi.extra" ]
    [ -d "$ROOT/mkosi.profiles/workstation/mkosi.extra" ]
    [ -d "$ROOT/mkosi.extra/etc/containers/systemd" ]
}

@test "no mkosi config installs payload trees with ExtraTrees" {
    local found=0 f
    while IFS= read -r f; do
        if grep -Eq '^ExtraTrees=(system_files|etc/containers)' "$f"; then
            printf 'stale payload ExtraTrees in %s\n' "$f" >&2
            found=1
        fi
    done < <(find "$ROOT" -path "$ROOT/.git" -prune -o -name '*.conf' -type f -print)
    [ "$found" -eq 0 ]
}

@test "pacman database symlink is declared via tmpfiles.d" {
    local script="$ROOT/mkosi.profiles/bootc/mkosi.postinst.chroot"
    grep -Fq 'L /var/lib/pacman - - - - ../../usr/lib/sysimage/pacman' "$script"
    ! grep -Fq 'ln -sfn ../../usr/lib/sysimage/pacman /var/lib/pacman' "$script"
    grep -Fq 'mv /var/lib/pacman /usr/lib/sysimage/pacman' "$script"
}

@test "cache setup is wired into the mkosi build" {
    ky_assert_line '^CacheDirectory=mkosi\.cache$' "$ROOT/mkosi.conf"
    grep -Fq 'KYANITE_CACHE_ROOT:-.cache/pacman' \
        "$ROOT/build_scripts/cache/setup-pacman-cache.sh"
    local found=0 f
    while IFS= read -r f; do
        if grep -Eq 'setup-pacman-cache\.sh|KYANITE_CACHE_ROOT' "$f"; then
            found=1
        fi
    done < <(find "$ROOT" -path "$ROOT/.git" -prune -o -type f \
        \( -name '*.conf' -o -iname 'justfile' -o -name '*.sh' \) -print)
    [ "$found" -eq 1 ]
}
