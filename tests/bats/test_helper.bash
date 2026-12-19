# Shared helpers for the Kyanite bats suites. Sourced via `load test_helper.bash`.

# Repo root, independent of where bats is invoked from.
kyanite_repo_root() {
    (cd "$(dirname "${BATS_TEST_FILENAME}")/../.." && pwd)
}

# The forbidden names are assembled from fragments so this scanner (and its
# tests) never contains the literals it rejects.
KY_FORBIDDEN_A="om""archy"
KY_FORBIDDEN_B="oma""com"
KY_FORBIDDEN_C="ameth""yris"
KY_FORBIDDEN_D="mkosi-arch""-bootc"

ky_forbidden_pattern() {
    printf '%s|%s|%s|%s\n' \
        "$KY_FORBIDDEN_A" "$KY_FORBIDDEN_B" \
        "$KY_FORBIDDEN_C" "$KY_FORBIDDEN_D"
}

# Print every matching line under PATH; empty output means clean. Binary files
# and .git metadata are ignored.
ky_scan_forbidden() {
    local target="${1:-$(kyanite_repo_root)}"
    grep -rInI -i -E -e "$KY_FORBIDDEN_A" -e "$KY_FORBIDDEN_B" \
        -e "$KY_FORBIDDEN_C" -e "$KY_FORBIDDEN_D" \
        --exclude-dir=.git -- "$target" 2>/dev/null || true
}

ky_tmpdir() {
    mktemp -d "${TMPDIR:-/tmp}/kyanite-bats.XXXXXX"
}

# Assert that a file contains a line matching the given extended regex.
ky_assert_line() {
    local regex="$1" file="$2" label="${3:-$file}"
    if ! grep -Eq -- "$regex" "$file"; then
        printf 'missing expected line in %s: %s\n' "$label" "$regex" >&2
        return 1
    fi
}
