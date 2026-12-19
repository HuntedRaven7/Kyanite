#!/usr/bin/env bash
# Normalise an Arch userspace into the immutable bootc/ostree layout.
set -euo pipefail

KYANITE_SYSROOT="${KYANITE_SYSROOT:-/}"
KYANITE_COMPOSEFS="${KYANITE_COMPOSEFS:-yes}"
KYANITE_ARCH="${KYANITE_ARCH:-$(uname -m)}"

case "$KYANITE_SYSROOT" in
    /*) ;;
    *) printf 'ostree-layout: KYANITE_SYSROOT must be an absolute path\n' >&2; exit 1 ;;
esac

case "$KYANITE_COMPOSEFS" in
    yes|no) ;;
    *) printf 'ostree-layout: KYANITE_COMPOSEFS must be yes or no, got %s\n' "$KYANITE_COMPOSEFS" >&2; exit 1 ;;
esac

root="${KYANITE_SYSROOT%/}"
rooted() {
    printf '%s%s\n' "$root" "$1"
}

if [[ "$KYANITE_ARCH" == "aarch64" || "$KYANITE_ARCH" == "arm64" ]] \
   && [[ "${KYANITE_FORCE_COMPOSEFS:-0}" != "1" ]]; then
    KYANITE_COMPOSEFS=no
fi

prepare_root="$(rooted /usr/lib/ostree/prepare-root.conf)"
mkdir -p "$(dirname "$prepare_root")"
cat > "$prepare_root" <<EOF
[composefs]
enabled = $KYANITE_COMPOSEFS

[sysroot]
readonly = true
EOF

module_root="$(rooted /usr/lib/modules)"
KVER="${KYANITE_KERNEL_VERSION:-}"
if [[ -z "$KVER" && -d "$module_root" ]]; then
    KVER="$(find "$module_root" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -V | tail -n 1)"
fi

if [[ -n "$KVER" ]]; then
    kdir="$(rooted "/usr/lib/modules/$KVER")"
    mkdir -p "$kdir"

    # Some Arch kernels ship vmlinuz only in /boot; bootc needs it with the modules.
    if [[ ! -f "$kdir/vmlinuz" ]]; then
        shopt -s nullglob
        for candidate in "$(rooted /boot)"/vmlinuz-*; do
            if [[ -f "$candidate" ]]; then
                cp -f -- "$candidate" "$kdir/vmlinuz"
                break
            fi
        done
        shopt -u nullglob
    fi

    dtb_src="$(rooted /boot/dtbs)"
    if [[ -d "$dtb_src" ]]; then
        dtb_dst="$kdir/dtb"
        mkdir -p "$dtb_dst"
        while IFS= read -r -d '' entry; do
            mv -f -- "$entry" "$dtb_dst"/
        done < <(find "$dtb_src" -mindepth 1 -maxdepth 1 -print0)
        rmdir "$dtb_src" 2>/dev/null || true
    fi
fi

# Distribution configuration lives in /usr; make it visible at /etc.
usr_etc="$(rooted /usr/etc)"
etc="$(rooted /etc)"
if [[ -d "$usr_etc" ]]; then
    mkdir -p "$etc"
    cp -a -- "$usr_etc"/. "$etc"/
    rm -rf -- "$usr_etc"
fi

# /var is machine state, not image content; keep only the bootc mountpoints.
# cache, log, spool and lib may be bind-mounted during the build, so they are
# left alone; the other directories are emptied and recreated below.
var_dir="$(rooted /var)"
mkdir -p "$var_dir"
while IFS= read -r -d '' entry; do
    case "$(basename "$entry")" in
        cache|log|spool|lib) continue ;;
    esac
    rm -rf -- "$entry"
done < <(find "$var_dir" -mindepth 1 -maxdepth 1 -print0)
for mountpoint in home roothome opt srv mnt tmp usrlocal lib cache log spool; do
    mkdir -p "$(rooted "/var/$mountpoint")"
done
chmod 1777 "$(rooted /var/tmp)"

link_alias() {
    local target="$1" link="$2"
    if [[ -L "$link" || -e "$link" ]]; then
        rm -rf -- "$link"
    fi
    ln -s -- "$target" "$link"
}

mkdir -p "$(rooted /run/lock)"
link_alias ../run "$(rooted /var/run)"
link_alias ../run/lock "$(rooted /var/lock)"

link_alias var/home "$(rooted /home)"
link_alias var/roothome "$(rooted /root)"
link_alias var/opt "$(rooted /opt)"
link_alias var/srv "$(rooted /srv)"
link_alias var/mnt "$(rooted /mnt)"
link_alias ../var/usrlocal "$(rooted /usr/local)"

mkdir -p "$(rooted /usr/lib/tmpfiles.d)"
cat > "$(rooted /usr/lib/tmpfiles.d/kyanite-var.conf)" <<'EOF'
d /var/home 0755 root root -
d /var/roothome 0700 root root -
d /var/opt 0755 root root -
d /var/srv 0755 root root -
d /var/mnt 0755 root root -
d /var/tmp 1777 root root -
d /var/usrlocal 0755 root root -
L /home - - - - var/home
L /root - - - - var/roothome
L /opt - - - - var/opt
L /srv - - - - var/srv
L /mnt - - - - var/mnt
L /usr/local - - - - ../var/usrlocal
EOF
