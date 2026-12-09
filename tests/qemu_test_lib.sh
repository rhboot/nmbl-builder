#!/bin/bash

missing_tools=()
for tool in qemu-system-x86_64 socat tesseract; do
    command -v "$tool" >/dev/null 2>&1 || missing_tools+=("$tool")
done

if [ "${#missing_tools[@]}" -gt 0 ]; then
    echo "${0##*/}: missing required tools: ${missing_tools[*]}" >&2
    exit 1
fi

qemu_test_launch() {
    local id
    id=$(date +%s%N)
    local mon_sock="/tmp/qemu-mon-$id.sock"
    local qemu_bin="qemu-system-x86_64"

    "$qemu_bin" -monitor unix:"$mon_sock",server,nowait "$@" >/dev/null 2>&1 &

    while [ ! -e "$mon_sock" ]; do
        sleep 1
    done
    echo "$id"
}

qemu_test_quit() {
    local id="$1"
    local mon_sock="/tmp/qemu-mon-$id.sock"

    if [ ! -e "$mon_sock" ]; then
        echo "Error socket $mon_sock not found" >&2
        return 1
    fi

    echo "quit" | socat -t 0.1 - UNIX-CONNECT:"$mon_sock" >/dev/null 2>&1
    sleep 0.1
}

qemu_test_read() {
    local id="$1"
    local mon_sock="/tmp/qemu-mon-$id.sock"
    local screen_dump="/tmp/qemu-screen-$id.ppm"

    if [ ! -e "$mon_sock" ]; then
        echo "Error socket $mon_sock not found" >&2
        return 1
    fi

    rm -f "$screen_dump"

    echo "screendump $screen_dump" | socat -t 0.1 - UNIX-CONNECT:"$mon_sock" >/dev/null 2>&1

    if [ ! -f "$screen_dump" ]; then
        echo "Error screendump creation failed" >&2
        return 1
    fi

    tesseract "$screen_dump" stdout 2>/dev/null
}

qemu_test_dump_screen() {
    local id="$1"

    echo "# --- current screen ---"
    qemu_test_read "$id" 2>/dev/null | sed 's/^/# /' || true
}

qemu_test_wait_for() {
    local id="$1"
    local text="$2"
    local sleeptime=${3:-1}
    local timeout=${4:-300}

    local deadline=$((SECONDS + timeout))

    while ! qemu_test_read "$id" | grep --quiet "$text"; do
        if [ "$SECONDS" -ge "$deadline" ]; then
            return 1
        fi
        sleep "$sleeptime"
    done
}
