#!/bin/bash

set -u

if [ "$#" -ne 1 ]; then
    echo "usage: ${0##*/} <output.img>" >&2
    exit 2
fi

OUTPUT="$1"

missing=()
for tool in gcc cpio gzip; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done

if [ "${#missing[@]}" -gt 0 ]; then
    echo "${0##*/}: missing required tools: ${missing[*]}" >&2
    exit 2
fi

libc_a="$(gcc -print-file-name=libc.a 2>/dev/null)"
if [ -z "$libc_a" ] || [ "$libc_a" = "libc.a" ] || [ ! -f "$libc_a" ]; then
    echo "${0##*/}: static libc not found; install glibc-static" >&2
    exit 2
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$SCRIPT_DIR/target-init.c"

if [ ! -r "$SOURCE" ]; then
    echo "${0##*/}: source not found: $SOURCE" >&2
    exit 1
fi

BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/nmbl-target-init.XXXXXX")"
trap 'rm -rf "$BUILD_DIR"' EXIT

if ! gcc -static -s -O2 -Wall -Wextra -o "$BUILD_DIR/init" "$SOURCE"; then
    echo "${0##*/}: failed to compile $SOURCE" >&2
    exit 1
fi

mkdir -p "$(dirname "$OUTPUT")"

if ! (
    set -o pipefail
    cd "$BUILD_DIR" \
        && find . -name init -print0 \
        | cpio --null --quiet -o -H newc --owner=0:0 \
        | gzip -9
) >"$OUTPUT"
then
    echo "${0##*/}: failed to create $OUTPUT" >&2
    exit 1
fi

if [ ! -s "$OUTPUT" ]; then
    echo "${0##*/}: created an empty initramfs: $OUTPUT" >&2
    exit 1
fi
