#!/bin/bash
set -uo pipefail

SCRIPT_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATH_TO_WATCH="${PATH_TO_WATCH:-$SCRIPT_FOLDER/upload}"
POLL_INTERVAL="${POLL_INTERVAL:-10}"

if [ ! -d "$PATH_TO_WATCH" ]; then
    echo "Watch directory does not exist: $PATH_TO_WATCH" >&2
    exit 1
fi

echo "Monitoring $PATH_TO_WATCH every ${POLL_INTERVAL}s..."

while true; do
    while IFS= read -r -d '' file; do
        if ! "$SCRIPT_FOLDER/upload.sh" "$file"; then
            echo "Failed to upload $file; will retry on next cycle" >&2
        fi
    done < <(
        find "$PATH_TO_WATCH" \
            -path '*/@eaDir' -prune -o \
            -name '.*' -prune -o \
            -type f -print0
    )
    sleep "$POLL_INTERVAL"
done
