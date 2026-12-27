#!/bin/sh
set -eu

SERVER_URL="${1:?Usage: install.sh http://MAC_IP:8765}"
ARCHIVE=/tmp/ipad-app.tar

curl -fsS "$SERVER_URL/app.tar" -o "$ARCHIVE"
tar -xf "$ARCHIVE" -C /Applications
if command -v uicache >/dev/null 2>&1; then
    su mobile -c uicache
fi
killall SpringBoard
