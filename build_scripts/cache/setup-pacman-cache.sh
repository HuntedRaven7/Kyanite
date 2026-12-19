#!/usr/bin/env bash
# Prepare the pacman package cache and report the mkosi sandbox tree.
set -euo pipefail

KYANITE_CACHE_ROOT="${KYANITE_CACHE_ROOT:-.cache/pacman}"

case "$KYANITE_CACHE_ROOT" in
    /*) CACHE_DIR="${KYANITE_CACHE_ROOT%/}" ;;
    *) CACHE_DIR="$PWD/${KYANITE_CACHE_ROOT%/}" ;;
esac
if [[ -z "$CACHE_DIR" ]]; then
    CACHE_DIR="$PWD"
fi

mkdir -p "$CACHE_DIR/pkg"
SANDBOX_TREE="$CACHE_DIR/pkg:/var/cache/pacman/pkg"

case "${1:-}" in
    "")
        printf 'CACHE_DIR=%s\n' "$CACHE_DIR"
        printf 'SANDBOX_TREE=%s\n' "$SANDBOX_TREE"
        ;;
    --print-mkosi-args)
        printf -- '--sandbox-tree=%s\n' "$SANDBOX_TREE"
        ;;
    -h|--help)
        printf 'Usage: KYANITE_CACHE_ROOT=DIR %s [--print-mkosi-args]\n' "$0"
        ;;
    *)
        printf 'setup-pacman-cache: unknown option %s\n' "$1" >&2
        exit 1
        ;;
esac
