#!/usr/bin/env bash
# Reusable Arch package builder. Usage:
#   entrypoint.sh build <package-dir>
#   entrypoint.sh repo
#   entrypoint.sh all
set -euo pipefail

ROOT="${KYANITE_ROOT:-/work}"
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

usage() {
    cat >&2 <<'EOF'
Usage: entrypoint.sh build <package-dir> | repo | all
EOF
    exit 2
}

# Only dependencies already present in the configured pacman repositories
# count as available. Remote/AUR-only dependencies force the offline recipe
# path below.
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

build_package() {
    local dir="$1"
    if [[ "$dir" != /* ]]; then
        dir="$ROOT/$dir"
    fi
    if [[ ! -f "$dir/PKGBUILD" ]]; then
        printf 'No PKGBUILD in %s\n' "$dir" >&2
        return 1
    fi

    mkdir -p "$REPO_DIR"
    if deps_available "$dir"; then
        (cd "$dir" && makepkg --syncdeps --noconfirm)
    else
        (cd "$dir" && makepkg --noprepare --skippgpcheck)
    fi

    local pkg
    shopt -s nullglob
    for pkg in "$dir"/*.pkg.tar.zst; do
        cp -f "$pkg" "$REPO_DIR/"
    done
    shopt -u nullglob
}

repo_add() {
    mkdir -p "$REPO_DIR"
    local -a pkgs=()
    shopt -s nullglob
    pkgs=("$REPO_DIR"/*.pkg.tar.zst)
    shopt -u nullglob
    rm -f "$DB" "$REPO_DIR/kyanite.db" \
        "$REPO_DIR/kyanite.files.tar.zst" "$REPO_DIR/kyanite.files"
    # No signing: the repository is a local, implicitly trusted cache.
    if ((${#pkgs[@]})); then
        repo-add "$DB" "${pkgs[@]}"
    else
        # repo-add needs at least one package; keep a valid empty database.
        tar --zstd -cf "$DB" -T /dev/null
        ln -s "${DB##*/}" "$REPO_DIR/kyanite.db"
    fi
}

build_all() {
    sudo pacman -Sy --noconfirm
    local dir
    while IFS= read -r dir; do
        build_package "$dir"
    done < <(find "$ROOT/packages" -name PKGBUILD -printf '%h\n' | sort)
    repo_add
}

case "${1:-all}" in
    build)
        [[ $# -eq 2 ]] || usage
        sudo pacman -Sy --noconfirm
        build_package "$2"
        ;;
    repo)
        [[ $# -eq 1 ]] || usage
        repo_add
        ;;
    all)
        [[ $# -eq 1 ]] || usage
        build_all
        ;;
    *)
        usage
        ;;
esac
