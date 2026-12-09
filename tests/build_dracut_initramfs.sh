#!/bin/bash

set -u

if [ "$#" -ne 1 ]; then
    echo "usage: ${0##*/} <output-dir>" >&2
    exit 2
fi

OUTPUT_DIR="$1"

missing=()
for tool in dracut grub2-emu git; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done

if [ "${#missing[@]}" -gt 0 ]; then
    echo "${0##*/}: missing required tools: ${missing[*]}" >&2
    exit 2
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOP_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

KVRA="${KVRA:-${KVER:-$(uname -r)}}"

mkdir -p "$OUTPUT_DIR"

BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/nmbl-dracut.XXXXXX")"
trap 'rm -rf "$BUILD_DIR"' EXIT

BASE="$BUILD_DIR/basedir"
mkdir -p "$BASE/modules.d"

for entry in /usr/lib/dracut/*; do
    name="${entry##*/}"
    [ "$name" = "modules.d" ] && continue
    ln -s "$entry" "$BASE/$name"
done

for entry in /usr/lib/dracut/modules.d/*; do
    ln -s "$entry" "$BASE/modules.d/${entry##*/}"
done

if [ -d "/usr/lib/dracut/modules.d/99grub2-emu-kexec" ]; then
    ln -sfn "/usr/lib/dracut/modules.d/99grub2-emu-kexec" "$BASE/modules.d/99grub2-emu-kexec"
else
    TMP_DNMBL="$(mktemp -d "${TMPDIR:-/tmp}/nmbl-upstream.XXXXXX")"
    git clone --depth 1 https://github.com/rhboot/dracut-nmbl.git "$TMP_DNMBL" >"$BUILD_DIR/git.log" 2>&1
    ln -sfn "$TMP_DNMBL/99grub2-emu-kexec" "$BASE/modules.d/99grub2-emu-kexec"
fi

output="$OUTPUT_DIR/workstation.initramfs.img"
log="$OUTPUT_DIR/dracut-workstation.log"

if ! dracutbasedir="$BASE" dracut --no-hostonly --force --xz --confdir "$TOP_DIR/workstation.conf.d" --kver "$KVRA" "$output" >"$log" 2>&1; then
    echo "${0##*/}: dracut failed" >&2
    cat "$log" >&2 || true
    exit 1
fi

if [ ! -s "$output" ]; then
    echo "${0##*/}: dracut produced empty initramfs: $output" >&2
    exit 1
fi

output="$OUTPUT_DIR/megalith.initramfs.img"
log="$OUTPUT_DIR/dracut-megalith.log"

if ! dracutbasedir="$BASE" dracut --no-hostonly --force --xz --confdir "$TOP_DIR/megalith.conf.d" --kver "$KVRA" "$output" >"$log" 2>&1; then
    echo "${0##*/}: dracut failed" >&2
    cat "$log" >&2 || true
    exit 1
fi

if [ ! -s "$output" ]; then
    echo "${0##*/}: dracut produced empty initramfs: $output" >&2
    exit 1
fi
