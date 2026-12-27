#!/bin/bash
# One controlled run. Usage: bench.sh LABEL SECONDS HOST_ARGS...
#   e.g. bench.sh wifi-udp 300 192.168.100.218 8766 1600 1200 60 extend 12 3 auto udp touch keepawake
# Collects: host log (stderr), simultaneous LAN ping, and (optional) iPad syslog if IPAD_SSH=root@192.168.100.218.
# Open tools/pattern.html full screen on the virtual display first. Change ONE variable between runs.
set -u
LABEL="$1"; SECS="$2"; shift 2
HERE="$(cd "$(dirname "$0")" && pwd)"; OUT="$HERE/runs/$(date +%Y%m%d-%H%M%S)-$LABEL"; mkdir -p "$OUT"
IP="$1"
ping -i 0.2 "$IP" > "$OUT/ping.txt" 2>&1 & PING=$!
if [ -n "${IPAD_SSH:-}" ]; then ssh "$IPAD_SSH" 'tail -n0 -F /var/log/syslog' 2>/dev/null | grep --line-buffered -E 'PersonalDisplay|PD-RUNTIME|\[NET-RX\]|\[DECODE\]|\[PRESENT' > "$OUT/ipad-syslog.txt" & SYS=$!; fi
"$HERE/../host/display-host-h264" "$@" 2> "$OUT/host.log" & HOST=$!
sleep "$SECS"; kill -INT $HOST 2>/dev/null; wait $HOST 2>/dev/null
kill $PING ${SYS:-} 2>/dev/null
tail -n 4 "$OUT/ping.txt" > "$OUT/ping-summary.txt"
{ echo "== $LABEL =="; grep -E '\[(TX|DROP|STAGE|NET|RX-LAST|RX-WINDOW)\]' "$OUT/host.log" | tail -n 25; } > "$OUT/summary.txt"
echo "results in $OUT"
