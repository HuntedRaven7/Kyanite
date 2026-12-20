#!/usr/bin/env bats

load test_helper.bash

setup() {
    ROOT="$(kyanite_repo_root)"
    PACKAGES="$ROOT/packages"
    IGNORE="$ROOT/scripts/packages/no-updpkgsums"
}

@test "every vendored package recipe is present" {
    local dir
    for dir in \
        arch-bootc-pkgs/bootc arch-bootc-pkgs/uupd arch-bootc-pkgs/shim-signed-bin \
        homebrew/homebrew homebrew/brew-proxy umbriel \
        voxtype/voxtype voxtype/voxtype-bin voxtype/voxtype-bin-rc voxtype/voxtype-git \
        brave-origin-bin claude-code opencode-bin; do
        [ -f "$PACKAGES/$dir/PKGBUILD" ] || {
            printf 'missing PKGBUILD: %s\n' "$dir" >&2
            return 1
        }
        [ -f "$PACKAGES/$dir/.SRCINFO" ] || {
            printf 'missing .SRCINFO: %s\n' "$dir" >&2
            return 1
        }
    done
}

@test "git-only recipes use SKIP checksums" {
    local pkg
    for pkg in \
        "$PACKAGES/umbriel/PKGBUILD" \
        "$PACKAGES/homebrew/homebrew/PKGBUILD" \
        "$PACKAGES/voxtype/voxtype-git/PKGBUILD"; do
        grep -Eq "['\"]SKIP['\"]" "$pkg" || {
            printf 'missing SKIP checksum: %s\n' "$pkg" >&2
            return 1
        }
    done
}

@test "real sha256 and sha512 checksums are present" {
    grep -REq -- 'sha256sums[^=]*=.*[0-9a-f]{64}' "$PACKAGES"
    grep -REq -- 'sha512sums[^=]*=.*[0-9a-f]{128}' "$PACKAGES"
}

@test "checksum arrays contain no placeholder digests" {
    local hits
    hits="$(grep -REin -e 'CHANGEME' -e 'REPLACE_ME' -e 'TODO' \
        --include=PKGBUILD --include=.SRCINFO "$PACKAGES" || true)"
    [ -z "$hits" ]
}

@test "version pins carry Renovate datasource annotations" {
    grep -REq -- '# renovate: datasource=' "$PACKAGES"
    grep -REq -- '# renovate: datasource=github-commits[[:space:]]+depName=noctalia-dev/umbriel' \
        "$PACKAGES/umbriel/PKGBUILD"
}

@test "binary recipes are excluded from updpkgsums" {
    [ -f "$IGNORE" ]
    local entry
    for entry in \
        packages/voxtype/voxtype-bin \
        packages/voxtype/voxtype-bin-rc \
        packages/brave-origin-bin \
        packages/umbriel; do
        grep -Eq "^[[:space:]]*$entry([[:space:]]|$)" "$IGNORE" || {
            printf 'missing exclusion: %s\n' "$entry" >&2
            return 1
        }
    done
    grep -q 'no-updpkgsums' \
        "$ROOT/scripts/packages/update-checksums.sh"
}
