# Login-shell environment for the system-managed Homebrew tree.
# The preinstall user service installs packages; this only exposes them to shells.
if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
fi
