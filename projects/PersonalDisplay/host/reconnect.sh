#!/bin/bash
# Optional reconnect supervisor: each new host process creates a fresh encoder and stream.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
child=""
stop() { if [ -n "$child" ]; then kill -INT "$child" 2>/dev/null || true; wait "$child" 2>/dev/null || true; fi; exit 130; }
trap stop INT TERM
attempt=0
while :; do
  "$HERE/display-host-h264" "$@" &
  child=$!
  wait "$child"; rc=$?; child=""
  [ "$rc" -eq 10 ] || exit "$rc"
  attempt=$((attempt+1))
  [ "$attempt" -lt 5 ] || { echo "[RECOVERY] Restart limit reached"; exit 10; }
  echo "[RECOVERY] Restarting session ($attempt/4)"
  sleep 1
 done
