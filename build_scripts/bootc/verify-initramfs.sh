#!/usr/bin/env bash
# Assert that the selected kernel has a non-empty initramfs in the image tree.
set -euo pipefail

KYANITE_SYSROOT="${KYANITE_SYSROOT:-/}"

case "$KYANITE_SYSROOT" in
    /*) ;;
    *) printf 'verify-initramfs: KYANITE_SYSROOT must be an absolute path\n' >&2; exit 1 ;;
esac

root="${KYANITE_SYSROOT%/}"
module_root="$root/usr/lib/modules"

KVER="${KYANITE_KERNEL_VERSION:-}"
if [[ -z "$KVER" && -d "$module_root" ]]; then
    KVER="$(find "$module_root" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -V | tail -n 1)"
fi
if [[ -z "$KVER" ]]; then
    printf 'verify-initramfs: no kernel directory under %s\n' "$module_root" >&2
    exit 1
fi

initramfs="$module_root/$KVER/initramfs.img"
if [[ ! -s "$initramfs" ]]; then
    printf 'verify-initramfs: missing or empty %s\n' "$initramfs" >&2
    exit 1
fi

printf 'INITRAMFS=%s\n' "$initramfs"
