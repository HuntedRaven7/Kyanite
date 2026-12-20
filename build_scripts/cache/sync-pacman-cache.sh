#!/usr/bin/env bash
# Promote one profile's pacman package cache into the shared cache layer.
set -euo pipefail

KYANITE_CACHE_ROOT="${KYANITE_CACHE_ROOT:-.cache/pacman}"

case "$KYANITE_CACHE_ROOT" in
    /*) cache_root="${KYANITE_CACHE_ROOT%/}" ;;
    *) cache_root="$PWD/${KYANITE_CACHE_ROOT%/}" ;;
esac
if [[ -z "$cache_root" ]]; then
    cache_root="$PWD"
fi

profile="${1:-${KYANITE_PROFILE:-base}}"
src="$cache_root/$profile/pkg"
dest="$cache_root/shared/pkg"
link_dest="$cache_root/shared/pkg"

mkdir -p "$dest"
rsync -a --link-dest="$link_dest/" "$src/" "$dest/"

printf 'SOURCE=%s\n' "$src"
printf 'DEST=%s\n' "$dest"
printf 'LINK_DEST=%s\n' "$link_dest"
