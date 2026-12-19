# vim: set ft=make :
# Kyanite recipes: agent setup, distro containers, and managed-package repair.

# Install and verify the agent-focused CLI tools and declared Flatpaks
[group('Setup')]
setup-agents:
    #!/usr/bin/env bash
    set -euo pipefail
    brew_bin=/home/linuxbrew/.linuxbrew/bin/brew
    if [[ ! -x "${brew_bin}" ]]; then
        echo "Homebrew is not installed at ${brew_bin}" >&2
        exit 1
    fi
    if [[ ! -x /usr/bin/brew-preinstall ]]; then
        echo "brew-preinstall is not available" >&2
        exit 1
    fi
    /usr/bin/brew-preinstall
    eval "$("${brew_bin}" shellenv)"
    if ! command -v flatpak >/dev/null 2>&1; then
        echo "flatpak is required to install the agent Flatpaks" >&2
        exit 1
    fi
    if ! flatpak preinstall --help >/dev/null 2>&1; then
        echo "this flatpak build has no preinstall subcommand" >&2
        exit 1
    fi
    sudo flatpak preinstall -y
    missing=()
    for tool in fzf rg fd bat eza zoxide jq yq gh glab tmux delta lazygit starship glow htop; do
        if ! command -v "${tool}" >/dev/null 2>&1; then
            missing+=("${tool}")
        fi
    done
    if (( ${#missing[@]} > 0 )); then
        echo "agent tools still missing: ${missing[*]}" >&2
        exit 1
    fi
    echo "Agent tooling is installed and verified."

# Open an interactive shell in the Ubuntu container
[group('Containers')]
open-ubuntu:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v podman >/dev/null 2>&1; then
        echo "podman is required to open the Ubuntu container" >&2
        exit 1
    fi
    name=kyanite-ubuntu
    if ! podman container exists "${name}"; then
        echo "container ${name} is missing; reload the ubuntu.container quadlet" >&2
        exit 1
    fi
    if ! podman exec "${name}" /bin/true >/dev/null 2>&1; then
        podman start "${name}" >/dev/null
    fi
    exec podman exec -it "${name}" /bin/bash

# Open an interactive shell in the Fedora container
[group('Containers')]
open-fedora:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v podman >/dev/null 2>&1; then
        echo "podman is required to open the Fedora container" >&2
        exit 1
    fi
    name=kyanite-fedora
    if ! podman container exists "${name}"; then
        echo "container ${name} is missing; reload the fedora.container quadlet" >&2
        exit 1
    fi
    if ! podman exec "${name}" /bin/true >/dev/null 2>&1; then
        podman start "${name}" >/dev/null
    fi
    exec podman exec -it "${name}" /bin/bash

# Open an interactive shell in the CentOS container
[group('Containers')]
open-centos:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v podman >/dev/null 2>&1; then
        echo "podman is required to open the CentOS container" >&2
        exit 1
    fi
    name=kyanite-centos
    if ! podman container exists "${name}"; then
        echo "container ${name} is missing; reload the centos.container quadlet" >&2
        exit 1
    fi
    if ! podman exec "${name}" /bin/true >/dev/null 2>&1; then
        podman start "${name}" >/dev/null
    fi
    exec podman exec -it "${name}" /bin/bash

# Reinstall every Flatpak declared in the system preinstall set
[group('Setup')]
flatpak-reinstall:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v flatpak >/dev/null 2>&1; then
        echo "flatpak is required to reinstall Flatpaks" >&2
        exit 1
    fi
    if ! flatpak preinstall --help >/dev/null 2>&1; then
        echo "this flatpak build has no preinstall subcommand" >&2
        exit 1
    fi
    if ! command -v gum >/dev/null 2>&1; then
        echo "gum is required for confirmation prompts" >&2
        exit 1
    fi
    if ! gum confirm "Reinstall all declared Flatpaks?"; then
        exit 0
    fi
    sudo rm -f /var/lib/kyanite/flatpak-preinstall-state
    sudo flatpak preinstall -y

# Reinstall every Brewfile-declared package for this user
[group('Setup')]
brew-reinstall:
    #!/usr/bin/env bash
    set -euo pipefail
    brew_bin=/home/linuxbrew/.linuxbrew/bin/brew
    if [[ ! -x "${brew_bin}" || ! -O "${brew_bin}" ]]; then
        echo "a Homebrew installation owned by this user is required" >&2
        exit 1
    fi
    if ! command -v gum >/dev/null 2>&1; then
        echo "gum is required for confirmation prompts" >&2
        exit 1
    fi
    if ! gum confirm "Reinstall all managed Homebrew packages?"; then
        exit 0
    fi
    data_dir="${XDG_DATA_HOME:-${HOME}/.local/share}/kyanite"
    rm -f "${data_dir}/brew-preinstall-state.json" "${data_dir}/brew-preinstall.pending"
    /usr/bin/brew-preinstall
