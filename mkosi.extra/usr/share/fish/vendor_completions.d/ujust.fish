# fish completion for ujust
#
# Generated from /usr/share/ublue-os/just/00-entry.just at image build time.
# The recipe and flag lists below are static snapshots; this script never
# invokes just or any other dynamic shim when completing.

set -l __ujust_recipes \
    '_default\tlist available commands' \
    'update\tupdate the image, Flatpaks, and Homebrew' \
    'upgrade\talias for update' \
    'check-command\tfail when a required command is missing' \
    'brew-status\treport the user-owned Homebrew installation' \
    'flatpak-status\tlist system Flatpak remotes' \
    'bios\treboot into firmware setup' \
    'logs-this-boot\tshow this boot journal' \
    'logs-last-boot\tshow the previous boot journal' \
    'setup-agents\tinstall and verify agent tooling' \
    'open-ubuntu\topen the Ubuntu container shell' \
    'open-fedora\topen the Fedora container shell' \
    'open-centos\topen the CentOS container shell' \
    'flatpak-reinstall\treinstall declared Flatpaks' \
    'brew-reinstall\treinstall managed Homebrew packages'

set -l __ujust_flags \
    '--help\tshow help' \
    '--version\tshow version' \
    '--list\tlist recipes' \
    '--summary\tlist recipe names' \
    '--show\tshow a recipe' \
    '--edit\tedit the justfile' \
    '--evaluate\tevaluate a recipe' \
    '--dry-run\tprint commands without running' \
    '--justfile\tuse a different justfile' \
    '--working-directory\tchange directory first' \
    '--group\tfilter by group' \
    '--groups\tlist groups' \
    '--no-aliases\tignore aliases' \
    '--unsorted\tpreserve recipe order' \
    '--verbose\tverbose output' \
    '--quiet\tquiet output' \
    '--yes\tassume yes'

complete -c ujust -f -a "$__ujust_recipes"
complete -c ujust -f -a "$__ujust_flags"
