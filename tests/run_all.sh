#!/bin/bash

if [ -t 1 ]; then
    CYAN='\033[0;36m'
    NC='\033[0m'
else
    CYAN=''
    NC=''
fi

echo -e "${CYAN}TAP version 13${NC}"

INITRAMFS=${1:-}
TARGET_INITRAMFS=${2:-}

VERBOSE=0
if [[ "${3:-}" == "-v" || "${3:-}" == "--verbose" ]]; then
    VERBOSE=1
    set -x
fi
export VERBOSE

TAP_COUNTER_FILE=$(mktemp)
export TAP_COUNTER_FILE

echo "0" > "$TAP_COUNTER_FILE"

TAP_FAILURE_FILE=$(mktemp)
export TAP_FAILURE_FILE

echo "0" > "$TAP_FAILURE_FILE"

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
FAILURES=0

for test_file in "$TEST_DIR"/test_*.sh; do
    if [[ "$test_file" == *"test_helper.sh" ]]; then
        continue
    fi

    echo "0" > "$TAP_FAILURE_FILE"

    if ! bash "$test_file" "$INITRAMFS" "$TARGET_INITRAMFS"; then
        FAILURES=$((FAILURES + 1))
    elif [ "$(cat "$TAP_FAILURE_FILE")" != "0" ]; then
        FAILURES=$((FAILURES + 1))
    fi
done

TOTAL_TESTS=$(cat "$TAP_COUNTER_FILE")
if [ "$TOTAL_TESTS" -gt 0 ]; then
    echo -e "${CYAN}1..$TOTAL_TESTS${NC}"
fi

rm -f "$TAP_COUNTER_FILE" "$TAP_FAILURE_FILE"
exit $((FAILURES > 0 ? 1 : 0))
