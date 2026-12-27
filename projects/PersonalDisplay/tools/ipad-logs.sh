#!/bin/bash
# Retrieve the iPad's persistent PersonalDisplay logs (v0.9.1: /var/mobile/Library/Logs/PersonalDisplay/pd-*.log, 4 rotating files).
#   tools/ipad-logs.sh pull  root@192.168.x.y [OUTDIR]     copy the rotating logs over SSH (read-only on the device)
#   tools/ipad-logs.sh tail  root@192.168.x.y              follow the live log over SSH
#   tools/ipad-logs.sh syslog                               live syslog over USB (needs libimobiledevice: idevicesyslog)
# Never installs or modifies anything on the device. Pass the host that you trust; SSH uses your normal ssh config/keys.
set -euo pipefail
LOGDIR=/var/mobile/Library/Logs/PersonalDisplay
cmd="${1:-}"
case "$cmd" in
  pull)
    T="${2:?usage: ipad-logs.sh pull root@ipad [outdir]}"; OUT="${3:-$(dirname "$0")/ipad-logs/$(date +%Y%m%d-%H%M%S)}"
    mkdir -p "$OUT"
    # files are numbered pd-0.log (newest) ... pd-3.log; copy whatever exists
    scp -q -o ConnectTimeout=8 "$T:$LOGDIR/pd-*.log" "$OUT/" || { echo "no logs copied (is v0.9.1 installed and has it run once?)"; exit 1; }
    echo "logs in $OUT"; ls -l "$OUT" ;;
  tail)
    T="${2:?usage: ipad-logs.sh tail root@ipad}"; ssh -o ConnectTimeout=8 "$T" "tail -n 50 -F $LOGDIR/pd-0.log" ;;
  syslog)
    command -v idevicesyslog >/dev/null || { echo "idevicesyslog not found (brew install libimobiledevice)"; exit 1; }
    idevicesyslog | grep --line-buffered -E 'PersonalDisplay|PD-RUNTIME|\[(NET-RX|DECODE|PRESENT|PRESENT-STATS|RECOVERY-RX|RESOURCE|SESSION-SUMMARY|HELLO|AUX|TOUCH|CONNECT|TRANSPORT|VT|GPU)\]' ;;
  *) sed -n '2,7p' "$0"; exit 2 ;;
esac
