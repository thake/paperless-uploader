#!/bin/bash
# Uploads a file to Paperless-ngx and deletes it on success.
# Usage: ./upload.sh <filename-to-upload>
set -euo pipefail

if [ "$#" -lt 1 ] || [ -z "$1" ]; then
    echo "Usage: $0 <filename-to-upload>" >&2
    exit 1
fi

FILE_TO_UPLOAD="$1"
if [ ! -f "$FILE_TO_UPLOAD" ]; then
    echo "File not found: $FILE_TO_UPLOAD" >&2
    exit 1
fi

SCRIPT_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CREDENTIALS_FILE="${CREDENTIALS_FILE:-$SCRIPT_FOLDER/credentials.env}"

if [ ! -f "$CREDENTIALS_FILE" ]; then
    echo "Credentials file not found: $CREDENTIALS_FILE" >&2
    exit 1
fi

# shellcheck source=credentials.env.example
source "$CREDENTIALS_FILE"

if [ -z "${PAPERLESS_URL:-}" ] || [ -z "${PAPERLESS_TOKEN:-}" ]; then
    echo "PAPERLESS_URL and PAPERLESS_TOKEN must be set in $CREDENTIALS_FILE" >&2
    exit 1
fi

LSOF_BIN=""
if [ -x /var/packages/DiagnosisTool/target/tool/lsof ]; then
    LSOF_BIN="/var/packages/DiagnosisTool/target/tool/lsof"
elif command -v lsof >/dev/null 2>&1; then
    LSOF_BIN="$(command -v lsof)"
fi

wait_until_closed() {
    local file="$1"
    if [ -n "$LSOF_BIN" ]; then
        while "$LSOF_BIN" -w -t "$file" >/dev/null 2>&1; do
            echo "File $file is still open, waiting..."
            sleep 5
        done
    else
        local prev_size=-1
        local curr_size
        while true; do
            curr_size="$(stat -c%s "$file" 2>/dev/null || echo -1)"
            if [ "$curr_size" -ge 0 ] && [ "$curr_size" -eq "$prev_size" ]; then
                break
            fi
            prev_size="$curr_size"
            sleep 5
        done
    fi
}

echo "Waiting for $FILE_TO_UPLOAD to be written completely..."
wait_until_closed "$FILE_TO_UPLOAD"

if [ ! -s "$FILE_TO_UPLOAD" ]; then
    echo "Skipping empty file: $FILE_TO_UPLOAD" >&2
    exit 1
fi

CURL_ARGS=(
    --silent
    --show-error
    --fail-with-body
    --location
    --connect-timeout 30
    --max-time 300
    -H "Authorization: Token $PAPERLESS_TOKEN"
)

if [ -n "${CF_ACCESS_CLIENT_ID:-}" ] && [ -n "${CF_ACCESS_CLIENT_SECRET:-}" ]; then
    CURL_ARGS+=(
        -H "CF-Access-Client-Id: $CF_ACCESS_CLIENT_ID"
        -H "CF-Access-Client-Secret: $CF_ACCESS_CLIENT_SECRET"
    )
fi

echo "Uploading $FILE_TO_UPLOAD..."
if ! RESPONSE="$(curl "${CURL_ARGS[@]}" -F "document=@\"$FILE_TO_UPLOAD\"" "$PAPERLESS_URL")"; then
    echo "Upload failed for $FILE_TO_UPLOAD: $RESPONSE" >&2
    exit 1
fi

echo "Uploaded $FILE_TO_UPLOAD (response: $RESPONSE)"
echo "Deleting $FILE_TO_UPLOAD"
rm -- "$FILE_TO_UPLOAD"
