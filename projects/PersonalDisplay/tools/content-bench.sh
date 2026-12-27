#!/bin/bash
# Summarise content-aware rate control from a host log (stderr of display-host-h264): class transitions, encoder rate changes, CC floor events.
# Usage: tools/content-bench.sh host.log     (Run the host with `2> host.log`; drive idle / typing / scroll / pattern.html video phases by hand.)
set -u
f="${1:?usage: content-bench.sh host.log}"
echo "[CONTENT] transitions: $(grep -c '^\[CONTENT\]' "$f")"
grep '^\[CONTENT\]' "$f" | awk '{c[$3]++} END{for(k in c) printf "  class %-8s %d change-lines\n",k,c[k]}'
echo "[ADAPT] CC changes: $(grep -c '^\[ADAPT\] bitrate' "$f")   floor events: $(grep -c 'AT BITRATE FLOOR' "$f")"
echo "[IDR] key frames: $(grep -c '^\[IDR\]' "$f")"
grep '^\[CAPTURE-PROF\]' "$f" | tail -3
