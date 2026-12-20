# vim: set ft=make :
# Convenience shortcuts aimed to be generic across distributions.

# Reboot into the firmware setup screen
[group('System')]
bios:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ ! -d /sys/firmware/efi ]]; then
        echo "Firmware setup from the OS requires a UEFI boot" >&2
        exit 1
    fi
    if ! command -v gum >/dev/null 2>&1; then
        echo "gum is required for confirmation prompts" >&2
        exit 1
    fi
    if gum confirm "Reboot into firmware setup?"; then
        systemctl reboot --firmware-setup
    fi

# Show all journal messages from this boot
[group('System')]
logs-this-boot:
    journalctl --no-hostname -b 0

# Show all journal messages from the previous boot
[group('System')]
logs-last-boot:
    journalctl --no-hostname -b -1
