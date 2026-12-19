#!/usr/bin/env bash
# Generate the reproducible dracut configuration used by Kyanite images.
set -euo pipefail

KYANITE_SYSROOT="${KYANITE_SYSROOT:-/}"

case "$KYANITE_SYSROOT" in
    /*) ;;
    *) printf 'dracut-config: KYANITE_SYSROOT must be an absolute path\n' >&2; exit 1 ;;
esac

root="${KYANITE_SYSROOT%/}"
module_root="$root/usr/lib/modules"

KVER="${KYANITE_KERNEL_VERSION:-}"
if [[ -z "$KVER" && -d "$module_root" ]]; then
    KVER="$(find "$module_root" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -V | tail -n 1)"
fi
if [[ -z "$KVER" ]]; then
    printf 'dracut-config: no kernel directory under %s\n' "$module_root" >&2
    exit 1
fi

vmlinuz="$module_root/$KVER/vmlinuz"
if [[ ! -f "$vmlinuz" ]]; then
    printf 'dracut-config: refusing to build, missing %s\n' "$vmlinuz" >&2
    exit 1
fi

composefs="${KYANITE_COMPOSEFS:-yes}"
prepare_root="$root/usr/lib/ostree/prepare-root.conf"
if [[ -f "$prepare_root" ]]; then
    from_conf="$(awk '
        /^\[/ { section = $0; next }
        section == "[composefs]" && /^enabled[[:space:]]*=/ {
            sub(/^[^=]*=[[:space:]]*/, "");
            gsub(/[[:space:]]/, "");
            print;
            exit
        }
    ' "$prepare_root")"
    if [[ -n "$from_conf" ]]; then
        composefs="$from_conf"
    fi
fi
case "$composefs" in
    yes|no) ;;
    *) printf 'dracut-config: invalid composefs setting %s\n' "$composefs" >&2; exit 1 ;;
esac

drivers=""
if [[ "$composefs" == "yes" ]]; then
    kernel_dir="$module_root/$KVER/kernel"
    shopt -s globstar nullglob
    for module in erofs overlay; do
        found=no
        for candidate in "$kernel_dir"/**/"${module}.ko" "$kernel_dir"/**/"${module}.ko.zst"; do
            if [[ -f "$candidate" ]]; then
                found=yes
                break
            fi
        done
        if [[ "$found" != "yes" ]]; then
            shopt -u globstar nullglob
            printf 'dracut-config: ComposeFS needs the "%s" module for kernel %s; no .ko or .ko.zst under %s\n' \
                "$module" "$KVER" "$kernel_dir" >&2
            exit 1
        fi
        drivers+="${drivers:+ }$module"
    done
    shopt -u globstar nullglob
fi

conf_dir="$root/usr/lib/dracut/dracut.conf.d"
mkdir -p "$conf_dir"
{
    printf 'reproducible=yes\n'
    printf 'hostonly=no\n'
    printf 'compress=zstd\n'
    printf 'add_dracutmodules+=" bootc ostree "\n'
    if [[ -n "$drivers" ]]; then
        printf 'add_drivers+=" %s "\n' "$drivers"
    fi
} > "$conf_dir/30-kyanite.conf"

depmod -b "$KYANITE_SYSROOT" "$KVER"
dracut --verbose --force "$KYANITE_SYSROOT/usr/lib/modules/$KVER/initramfs.img" --kver "$KVER"

initramfs="$module_root/$KVER/initramfs.img"
if [[ ! -f "$initramfs" ]]; then
    printf 'dracut-config: initramfs was not generated: %s\n' "$initramfs" >&2
    exit 1
fi
printf 'DRACUT_CONFIG=%s\nKERNEL=%s\n' "$conf_dir/30-kyanite.conf" "$KVER"
