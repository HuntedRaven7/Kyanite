#!/usr/bin/env bats

load test_helper.bash

setup() {
    ROOT="$(kyanite_repo_root)"
    CONFIG_SCRIPT="$ROOT/build_scripts/bootc/dracut-config.sh"
    VERIFY_SCRIPT="$ROOT/build_scripts/bootc/verify-initramfs.sh"
    TMP="$(ky_tmpdir)"
    SYSROOT="$TMP/sysroot"
    KVER="6.12.0-kyanite-test"
    MODDIR="$SYSROOT/usr/lib/modules/$KVER"
    CONF="$SYSROOT/usr/lib/dracut/dracut.conf.d/30-kyanite.conf"
    INITRAMFS="$MODDIR/initramfs.img"
    BIN="$TMP/bin"
    CALLS="$TMP/calls"

    mkdir -p "$MODDIR/kernel/fs/erofs" "$MODDIR/kernel/fs/overlayfs" \
        "$BIN" "$(dirname "$CONF")"
    : > "$MODDIR/vmlinuz"
    : > "$MODDIR/kernel/fs/erofs/erofs.ko.zst"
    : > "$MODDIR/kernel/fs/overlayfs/overlay.ko.zst"

    cat > "$BIN/depmod" <<'EOF'
#!/bin/sh
printf 'depmod %s\n' "$*" >> "$CALLS"
EOF
    cat > "$BIN/dracut" <<'EOF'
#!/bin/sh
printf 'dracut %s\n' "$*" >> "$CALLS"
# dracut --verbose --force <output> --kver <version>
if [ -n "${3:-}" ]; then
    printf 'initramfs fixture\n' > "$3"
fi
EOF
    chmod +x "$BIN/depmod" "$BIN/dracut"
}

teardown() {
    [ -z "${TMP:-}" ] || rm -rf "$TMP"
}

dracut_config() {
    env PATH="$BIN:$PATH" CALLS="$CALLS" \
        KYANITE_SYSROOT="$SYSROOT" KYANITE_KERNEL_VERSION="$KVER" \
        KYANITE_COMPOSEFS="${KYANITE_COMPOSEFS:-yes}" "$CONFIG_SCRIPT"
}

@test "composefs adds erofs and overlay when the modules exist" {
    run dracut_config
    [ "$status" -eq 0 ]
    ky_assert_line 'erofs' "$CONF"
    ky_assert_line 'overlay' "$CONF"
    ky_assert_line '^depmod ' "$CALLS"
    ky_assert_line '^dracut .*initramfs\.img' "$CALLS"
    [ -s "$INITRAMFS" ]
}

@test "non-composefs images omit erofs and overlay" {
    KYANITE_COMPOSEFS=no run dracut_config
    [ "$status" -eq 0 ]
    [ -f "$CONF" ]
    ! grep -Eq 'erofs|overlay' "$CONF"
}

@test "missing required modules is a hard failure" {
    rm -f "$MODDIR/kernel/fs/overlayfs/overlay.ko.zst"
    run dracut_config
    [ "$status" -ne 0 ]
}

@test "verify-initramfs accepts a generated image only" {
    run env KYANITE_SYSROOT="$SYSROOT" KYANITE_KERNEL_VERSION="$KVER" "$VERIFY_SCRIPT"
    [ "$status" -ne 0 ]

    run dracut_config
    [ "$status" -eq 0 ]

    run env KYANITE_SYSROOT="$SYSROOT" KYANITE_KERNEL_VERSION="$KVER" "$VERIFY_SCRIPT"
    [ "$status" -eq 0 ]
}

@test "post-install ordering puts ostree layout before dracut config" {
    local f ordered=0 layout_line dracut_line
    while IFS= read -r f; do
        if grep -q 'ostree-layout\.sh' "$f" && grep -q 'dracut-config\.sh' "$f"; then
            layout_line="$(grep -n 'ostree-layout\.sh' "$f" | head -1 | cut -d: -f1)"
            dracut_line="$(grep -n 'dracut-config\.sh' "$f" | head -1 | cut -d: -f1)"
            if [ -n "$layout_line" ] && [ -n "$dracut_line" ] &&
               [ "$layout_line" -lt "$dracut_line" ]; then
                ordered=1
            fi
        fi
    done < <(grep -rIl -e 'ostree-layout\.sh' -e 'dracut-config\.sh' \
        "$ROOT/mkosi.profiles" "$ROOT/build_scripts")
    [ "$ordered" -eq 1 ]
}
