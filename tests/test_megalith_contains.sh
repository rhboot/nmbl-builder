#!/bin/bash

BASE_DIR=${1:-}

# shellcheck source=tests/test_helper.sh
source tests/test_helper.sh

if [ -d "$BASE_DIR" ]; then
    INITRAMFS="$BASE_DIR/megalith.initramfs.img"
else
    INITRAMFS="$BASE_DIR"
fi

missing=()
if ! command -v lsinitrd >/dev/null 2>&1; then
    missing+=("lsinitrd")
fi

if [ -z "$INITRAMFS" ] || [ ! -f "$INITRAMFS" ]; then
    missing+=("initramfs (megalith)")
fi

if [ "${#missing[@]}" -gt 0 ]; then
    skip_test "megalith initramfs contains" "missing ${missing[*]}"
    exit 0
fi

listing="$(lsinitrd "$INITRAMFS" 2>/dev/null)"

assert_contains "usr/bin/grub2-emu" "$listing" \
    "megalith: the initramfs contains grub2-emu"
assert_contains \
    "var/lib/dracut/hooks/pre-mount/01-grub2-mount-boot.sh" \
    "$listing" \
    "megalith: the initramfs contains the pre-mount boot hook"
assert_contains \
    "usr/lib/systemd/system/grub2-emu-kexec.service" \
    "$listing" \
    "megalith: the initramfs contains grub2-emu-kexec.service"
