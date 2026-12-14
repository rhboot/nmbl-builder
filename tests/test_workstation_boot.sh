#!/bin/bash

BASE_DIR=${1:-}
TARGET_INITRAMFS=${2:-}

if [ -d "$BASE_DIR" ]; then
    INITRAMFS="$BASE_DIR/workstation.initramfs.img"
else
    INITRAMFS="$BASE_DIR"
fi

# shellcheck source=tests/test_helper.sh
source tests/test_helper.sh
# shellcheck source=tests/qemu_test_lib.sh
source tests/qemu_test_lib.sh

WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/nmbl-vm-boot.XXXXXX")"
machine=""

# shellcheck disable=SC2329
cleanup() {
    if [ -n "$machine" ]; then
        qemu_test_quit "$machine" >/dev/null 2>&1 || true
    fi

    rm -rf "$WORKDIR"
}
trap cleanup EXIT

missing=()
for tool in lsinitrd mkfs.ext4; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done

KVER="${KVER:-${KVRA:-$(uname -r)}}"

if [ ! -r "/boot/vmlinuz-$KVER" ]; then
    missing+=("/boot/vmlinuz-$KVER")
fi

if [ -z "$INITRAMFS" ] || [ ! -f "$INITRAMFS" ]; then
    missing+=("initramfs (workstation)")
fi

if [ -z "$TARGET_INITRAMFS" ] || [ ! -f "$TARGET_INITRAMFS" ]; then
    missing+=("target initramfs")
fi

if [ "${#missing[@]}" -gt 0 ]; then
    skip_test "boot a VM with workstation initramfs" "missing ${missing[*]}"
    exit 0
fi

TARGET_OPTIONS="console=tty0 loglevel=7 ignore_loglevel nomodeset"

BOOTDIR="$WORKDIR/bootdir"
BOOT_IMAGE="$WORKDIR/boot.img"
mkdir -p "$BOOTDIR/grub2"
cp "/boot/vmlinuz-$KVER" "$BOOTDIR/vmlinuz-$KVER"
cp "$TARGET_INITRAMFS" "$BOOTDIR/target-initramfs.img"

cat > "$BOOTDIR/grub2/grub.cfg" <<EOF
set default=0
set timeout=1
set timeout_style=menu

menuentry 'nmbl-builder test target' --id nmbl-test {
    linux /boot/vmlinuz-$KVER $TARGET_OPTIONS
    initrd /boot/target-initramfs.img
}
EOF

NEED_MB="$(du -sm "$BOOTDIR" | cut -f1)"
SIZE_MB=$((NEED_MB + 64))
[ "$SIZE_MB" -lt 128 ] && SIZE_MB=128

truncate -s "${SIZE_MB}M" "$BOOT_IMAGE"
if ! mkfs.ext4 -q -F -L nmbl-test -d "$BOOTDIR" "$BOOT_IMAGE"; then
    fail "workstation: the /boot disk is prepared for the kexec target"
    exit 1
fi

pass "workstation: the /boot disk is prepared with kernel $KVER"

CMDLINE="console=tty0 loglevel=7 ignore_loglevel nomodeset rd.neednet=0 rd.shell=0 boot=/dev/vda"

qemu_args=(
    -m 2048
    -machine q35
    -smp 2
    -display none
    -no-reboot
    -drive "file=$BOOT_IMAGE,if=virtio,format=raw,cache=unsafe"
    -kernel "/boot/vmlinuz-$KVER"
    -initrd "$INITRAMFS"
    -append "$CMDLINE"
    -device virtio-rng-pci
    -nic none
    -serial none
)

if [ -w /dev/kvm ]; then
    qemu_args+=(-accel kvm -cpu host)
else
    qemu_args+=(-accel "tcg,thread=multi" -cpu max)
fi

machine="$(qemu_test_launch "${qemu_args[@]}")" || {
    fail "workstation: QEMU starts with the nmbl-builder initramfs"
    exit 1
}

pass "workstation: QEMU starts with the nmbl-builder initramfs"

if ! qemu_test_wait_for "$machine" "ARGET[O0]K" 3 300; then
    fail "workstation: the VM kexecs into the target initramfs"
    qemu_test_dump_screen "$machine"
    exit 1
fi

pass "workstation: the VM kexecs into the target initramfs"

qemu_test_quit "$machine" >/dev/null 2>&1 || true
machine=""
