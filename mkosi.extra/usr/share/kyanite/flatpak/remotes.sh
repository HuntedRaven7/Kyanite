#!/usr/bin/env bash
# Add the Flathub remotes used by the preinstall declarations. Safe to rerun.
set -euo pipefail

FLATPAK=/usr/bin/flatpak
[[ -x "${FLATPAK}" ]] || { echo "flatpak is not installed at ${FLATPAK}" >&2; exit 1; }

add_remote() {
    "${FLATPAK}" remote-add --if-not-exists --system "$1" "$2"
}

add_remote flathub https://dl.flathub.org/repo/flathub.flatpakrepo
add_remote flathub-beta https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo
