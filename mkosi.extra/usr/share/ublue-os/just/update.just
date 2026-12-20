# vim: set ft=make :

alias upgrade := update

# Update the bootc image, Flatpaks, and Homebrew packages
[group('System')]
update:
    #!/usr/bin/env bash
    set -uo pipefail

    if ! command -v bootc >/dev/null 2>&1; then
        echo "bootc is required to update the system image" >&2
        exit 1
    fi

    # bootc upgrade is documented as idempotent, but composefs exits non-zero
    # when the newest image is already present ("same fs-verity digest"). Treat
    # only that exact refusal as success; any other failure keeps its status.
    # Classify this run's stderr; never re-run bootc, since --check can stage.
    upgrade_err="$(mktemp)"
    trap 'rm -f "${upgrade_err}"' EXIT
    exec 3>&1
    sudo bootc upgrade 2>&1 1>&3 | tee "${upgrade_err}" >&2
    upgrade_status=${PIPESTATUS[0]}
    if [[ "${upgrade_status}" -ne 0 ]]; then
        if grep -qF "Target image has the same fs-verity digest as the existing" "${upgrade_err}"; then
            echo "System image is already up to date."
        else
            exit "${upgrade_status}"
        fi
    fi

    # Update system Flatpaks when the host has system remotes
    if command -v flatpak >/dev/null 2>&1; then
        if flatpak remotes --system 2>/dev/null | grep -q .; then
            sudo flatpak update -y || exit 1
        else
            echo "No system Flatpak remotes configured; skipping system updates"
        fi
        # Update user Flatpaks when this user has remotes
        if flatpak remotes --user 2>/dev/null | grep -q .; then
            flatpak update --user -y || exit 1
        else
            echo "No user Flatpak remotes configured; skipping user updates"
        fi
    else
        echo "flatpak is not installed; skipping Flatpak updates" >&2
    fi

    # Upgrade Homebrew only when this user owns the installation
    brew_bin=/home/linuxbrew/.linuxbrew/bin/brew
    if [[ -x "${brew_bin}" && -O "${brew_bin}" ]]; then
        eval "$("${brew_bin}" shellenv)"
        brew update || exit 1
        brew upgrade || exit 1
    else
        echo "Homebrew is not owned by this user; skipping Brew updates"
    fi
