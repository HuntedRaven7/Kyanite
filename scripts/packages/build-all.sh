#!/usr/bin/env bash
# Build every vendored package into the local pacman repository.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PACKAGES_ROOT="${KYANITE_PACKAGES_ROOT:-packages/repo}"
if [[ "$PACKAGES_ROOT" != /* ]]; then
    PACKAGES_ROOT="$ROOT/$PACKAGES_ROOT"
fi
ARCH="${KYANITE_PACKAGE_ARCH:-$(uname -m)}"
case "$ARCH" in
    x86_64 | amd64) ARCH=x86_64 ;;
    aarch64 | arm64) ARCH=aarch64 ;;
esac
REPO_DIR="$PACKAGES_ROOT/$ARCH"
DB="$REPO_DIR/kyanite.db.tar.zst"
BUILDER_IMAGE="${KYANITE_BUILDER_IMAGE:-kyanite-builder}"

mkdir -p "$REPO_DIR"

deps_available() {
    local dir="$1" dep
    [[ -f "$dir/.SRCINFO" ]] || return 0
    while IFS= read -r dep; do
        dep="${dep%%:*}"
        dep="${dep%%>*}"
        dep="${dep%%<*}"
        dep="${dep%%=*}"
        dep="${dep//[[:space:]]/}"
        [[ -n "$dep" ]] || continue
        pacman -Si "$dep" >/dev/null 2>&1 || return 1
    done < <(sed -n -E 's/^[[:space:]]*(depends|makedepends|checkdepends) = //p' "$dir/.SRCINFO")
    return 0
}

copy_artifacts() {
    local dir="$1" pkg
    shopt -s nullglob
    for pkg in "$dir"/*.pkg.tar.zst; do
        cp -f "$pkg" "$REPO_DIR/"
    done
    shopt -u nullglob
}

build_direct() {
    local dir="$1"
    if deps_available "$dir"; then
        (cd "$dir" && makepkg --syncdeps --noconfirm)
    else
        (cd "$dir" && makepkg --noprepare --skippgpcheck)
    fi
    copy_artifacts "$dir"
}

repo_add() {
    local -a pkgs=()
    shopt -s nullglob
    pkgs=("$REPO_DIR"/*.pkg.tar.zst)
    shopt -u nullglob
    rm -f "$DB" "$REPO_DIR/kyanite.db" \
        "$REPO_DIR/kyanite.files.tar.zst" "$REPO_DIR/kyanite.files"
    if ((${#pkgs[@]})); then
        repo-add "$DB" "${pkgs[@]}"
    else
        # repo-add needs at least one package; keep a valid empty database.
        tar --zstd -cf "$DB" -T /dev/null
        ln -s "${DB##*/}" "$REPO_DIR/kyanite.db"
    fi
}

mapfile -t package_dirs < <(find "$ROOT/packages" -name PKGBUILD -printf '%h\n' | sort)
if ((${#package_dirs[@]} == 0)); then
    printf 'No package directories found under %s/packages\n' "$ROOT" >&2
    exit 1
fi

if [[ "${KYANITE_USE_BUILDER:-0}" == "1" ]]; then
    run_opts=()
    if command -v podman >/dev/null 2>&1; then
        engine=(podman)
        run_opts=(--userns keep-id)
    elif command -v docker >/dev/null 2>&1; then
        engine=(docker)
    else
        printf 'KYANITE_USE_BUILDER=1 requires podman or docker\n' >&2
        exit 1
    fi

    for dir in "${package_dirs[@]}"; do
        local_rel="${dir#"$ROOT"/}"
        "${engine[@]}" run --rm "${run_opts[@]}" \
            -v "$ROOT:/work" \
            -v "$PACKAGES_ROOT:/repo-out" \
            -e KYANITE_ROOT=/work \
            -e KYANITE_PACKAGES_ROOT=/repo-out \
            -e "KYANITE_PACKAGE_ARCH=$ARCH" \
            "$BUILDER_IMAGE" build "$local_rel"
    done
    "${engine[@]}" run --rm "${run_opts[@]}" \
        -v "$ROOT:/work" \
        -v "$PACKAGES_ROOT:/repo-out" \
        -e KYANITE_ROOT=/work \
        -e KYANITE_PACKAGES_ROOT=/repo-out \
        -e "KYANITE_PACKAGE_ARCH=$ARCH" \
        "$BUILDER_IMAGE" repo
else
    for dir in "${package_dirs[@]}"; do
        build_direct "$dir"
    done
    repo_add
fi

printf 'Repository database: %s\n' "$DB"
