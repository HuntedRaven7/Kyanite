#!/usr/bin/env bats

load test_helper.bash

setup() {
    ROOT="$(kyanite_repo_root)"
    SHARED="$ROOT/mkosi.extra"
    WORKSTATION="$ROOT/mkosi.profiles/workstation/mkosi.extra"
}

@test "ujust recipes exist and import in the right order" {
    local just="$SHARED/usr/share/ublue-os/just"
    for f in 00-entry.just 00-common.just shared.just default.just update.just 60-kyanite.just; do
        [ -f "$just/$f" ] || {
            printf 'missing just recipe: %s\n' "$f" >&2
            return 1
        }
    done
    local entry="$just/00-entry.just"
    local distro_line common_line
    distro_line="$(grep -n '90-distro\.just' "$entry" | head -1 | cut -d: -f1)"
    common_line="$(grep -n '00-common\.just' "$entry" | head -1 | cut -d: -f1)"
    [ -n "$distro_line" ] && [ -n "$common_line" ]
    [ "$distro_line" -lt "$common_line" ]
    grep -q 'bootc upgrade' "$just/update.just"
}

@test "shell completions exist for bash, zsh, and fish" {
    [ -f "$SHARED/usr/share/bash-completion/completions/ujust" ]
    [ -f "$SHARED/usr/share/zsh/site-functions/_ujust" ]
    [ -f "$SHARED/usr/share/fish/vendor_completions.d/ujust.fish" ]
    ! grep -REq -- 'just --summary' "$SHARED/usr/share"
}

@test "Brewfiles and brew lifecycle units are installed" {
    local brews="$SHARED/usr/share/kyanite/homebrew/preinstall.d"
    for f in system-cli.Brewfile agents.Brewfile desktop.Brewfile; do
        [ -f "$brews/$f" ]
    done
    [ -f "$SHARED/usr/libexec/kyanite-brew-preinstall" ]
    [ -f "$SHARED/usr/bin/brew-preinstall" ]
    [ -f "$SHARED/usr/lib/systemd/user/kyanite-brew-preinstall.service" ]
    [ -f "$SHARED/usr/lib/systemd/user-preset/01-kyanite-brew-preinstall.preset" ]
    grep -Eq '^enable[[:space:]]+' \
        "$SHARED/usr/lib/systemd/user-preset/01-kyanite-brew-preinstall.preset"
}

@test "flatpak declarations and lifecycle units are installed" {
    local count=0 f
    for f in "$SHARED"/usr/share/flatpak/preinstall.d/*.preinstall; do
        [ -f "$f" ] && count=$((count + 1))
    done
    [ "$count" -gt 0 ]
    [ -f "$SHARED/usr/lib/systemd/system/kyanite-flatpak-preinstall.service" ]
    [ -f "$SHARED/usr/lib/systemd/system-preset/01-kyanite-flatpak-preinstall.preset" ]
    [ -f "$SHARED/usr/lib/systemd/system/kyanite-flatpak-preinstall.service.d/10-mask.conf" ]
    [ -f "$SHARED/usr/share/kyanite/flatpak/remotes.sh" ]
    grep -Eq '^enable[[:space:]]+' \
        "$SHARED/usr/lib/systemd/system-preset/01-kyanite-flatpak-preinstall.preset"
}

@test "workstation user configuration is present" {
    [ -f "$WORKSTATION/etc/skel/.profile" ] || \
        [ -f "$WORKSTATION/etc/skel/.bash_profile" ]
    [ -f "$WORKSTATION/etc/skel/.config/voxtype/config.toml" ]
    [ -f "$WORKSTATION/etc/skel/.config/greetd/config.toml" ]
    [ -f "$WORKSTATION/etc/skel/.config/sway/config" ]
    [ -f "$WORKSTATION/etc/skel/.config/ghostty/config" ]
    [ -d "$WORKSTATION/usr/share/kyanite/quickshell" ]
}

@test "no Fedora-only host tooling is used" {
    local hits
    hits="$(grep -rInIi -E '\brpm-ostree\b|\bakmods\b|\bMOK\b' \
        --exclude-dir=.git "$ROOT/mkosi.extra" "$ROOT/mkosi.profiles" 2>/dev/null || true)"
    [ -z "$hits" ]
}
