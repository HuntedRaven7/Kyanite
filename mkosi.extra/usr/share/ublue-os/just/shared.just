# vim: set ft=make :
# Generic helpers available on every supported distribution.

# Fail explicitly when a required command is missing
[group('System')]
check-command command:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v "{{ command }}" >/dev/null 2>&1; then
        echo "{{ command }} is required but is not installed" >&2
        exit 1
    fi
    echo "{{ command }}: $(command -v "{{ command }}")"

# Report the Homebrew installation owned by this user or fail
[group('System')]
brew-status:
    #!/usr/bin/env bash
    set -euo pipefail
    brew_bin=/home/linuxbrew/.linuxbrew/bin/brew
    if [[ ! -x "${brew_bin}" ]]; then
        echo "Homebrew is not installed at ${brew_bin}" >&2
        exit 1
    fi
    if [[ ! -O "${brew_bin}" ]]; then
        echo "Homebrew at ${brew_bin} is not owned by this user" >&2
        exit 1
    fi
    eval "$("${brew_bin}" shellenv)"
    brew --version

# Report the Flatpak remotes configured for the system
[group('System')]
flatpak-status:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v flatpak >/dev/null 2>&1; then
        echo "flatpak is required but is not installed" >&2
        exit 1
    fi
    flatpak remotes --system
