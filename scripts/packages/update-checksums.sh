#!/usr/bin/env bash
# Refresh checksums and .SRCINFO only for Renovate-pinned source recipes.
# Binary recipes are never passed to generic updpkgsums.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
EXCLUDE_FILE="$ROOT/scripts/packages/no-updpkgsums"

usage() {
    cat >&2 <<'EOF'
Usage: update-checksums.sh [package-dir]
EOF
    exit 2
}

[[ $# -le 1 ]] || usage

is_excluded() {
    local relative="$1" pattern
    [[ -f "$EXCLUDE_FILE" ]] || return 1
    while IFS= read -r pattern || [[ -n "$pattern" ]]; do
        pattern="${pattern%%#*}"
        pattern="${pattern#"${pattern%%[![:space:]]*}"}"
        pattern="${pattern%"${pattern##*[![:space:]]}"}"
        [[ -n "$pattern" ]] || continue
        # shellcheck disable=SC2254
        case "$relative" in
            $pattern) return 0 ;;
        esac
    done < "$EXCLUDE_FILE"
    return 1
}

should_update() {
    local dir="$1" relative pkgbuild
    pkgbuild="$dir/PKGBUILD"
    [[ -f "$pkgbuild" ]] || return 1
    relative="${dir#"$ROOT"/}"
    is_excluded "$relative" && return 1
    grep -q 'renovate: datasource=' "$pkgbuild" || return 1
    if grep -Eqi 'arch-bin|binary-asset|SHA256SUMS\.txt' "$pkgbuild"; then
        return 1
    fi
    return 0
}

if [[ $# -eq 1 ]]; then
    target="$1"
    [[ "$target" = /* ]] || target="$ROOT/$target"
    packages=("$target")
else
    mapfile -t packages < <(find "$ROOT/packages" -name PKGBUILD -printf '%h\n' | sort)
fi

for dir in "${packages[@]}"; do
    if ! should_update "$dir"; then
        printf 'Skipping %s (binary recipe, excluded path, or no Renovate pin)\n' "${dir#"$ROOT"/}"
        continue
    fi
    printf 'Updating %s\n' "${dir#"$ROOT"/}"
    (
        cd "$dir"
        updpkgsums
        makepkg --printsrcinfo > .SRCINFO
    )
done
