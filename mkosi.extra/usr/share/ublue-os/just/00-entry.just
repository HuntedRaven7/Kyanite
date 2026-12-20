set allow-duplicate-recipes

# Just resolves duplicate recipes from the shallower import first, so keep the
# optional distro file before Common to let distro recipes override shared ones.
import? "/usr/share/ublue-os/just/90-distro.just"
import? "/usr/share/ublue-os/just/00-common.just"

# List the available ujust commands
[default]
_default:
    @ujust --list --list-heading $'Available commands:\n' --list-prefix $' - '
