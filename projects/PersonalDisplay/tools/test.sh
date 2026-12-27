#!/bin/bash
# Build and run every Linux/macOS-runnable test. Writes the ACTUAL outputs to tests/results/*.txt
#   tools/test.sh            normal builds
#   SAN=1 tools/test.sh      additionally ASan+UBSan and TSan builds (gcc or clang with sanitizer runtimes)
# These tests exercise the portable C modules and a logic/network model. They do NOT test the Objective-C files
# (host/h264.m, host/touch.h, ipad/main.m), VideoToolbox, ScreenCaptureKit, GLES or any real device/Wi-Fi.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; RES="$ROOT/tests/results"; mkdir -p "$RES"; TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
CC="${CC:-cc}"; INC="-I$ROOT/host -I$ROOT/ipad"; FAIL=0
for F in pd_proto.h pd_net.h pd_conn.h pd_recover.h pd_log.h pd_msg.h pd_cursor.h pd_listener.h; do
  cmp "$ROOT/host/$F" "$ROOT/ipad/$F" || { echo "SHARED HEADER DIFFERS: $F"; exit 1; }
done
echo "shared headers identical (8 files)" | tee "$RES/00-shared-headers.txt"
run() {  # name, extra cflags, source, [libs]
  local name="$1" flags="$2" src="$3"
  "$CC" $flags $INC "$ROOT/tests/$src" -lm -lpthread -o "$TMP/$name" 2> "$RES/$name.build.txt" || { echo "BUILD FAILED: $name (see tests/results/$name.build.txt)"; FAIL=1; return; }
  ( cd "$TMP" && "./$name" ) > "$RES/$name.txt" 2>&1; local rc=$?
  tail -n 3 "$RES/$name.txt" | sed "s/^/[$name] /"; [ $rc -eq 0 ] || { echo "FAILED: $name (exit $rc)"; FAIL=1; }
}
run test_core   "-O2 -std=c11 -Wall -Wextra"  test_core.c
run test_net    "-O2 -std=c11 -Wall -Wextra"  test_net.c
run test_sender "-O2 -std=c11 -Wall -Wextra"  test_sender.c
run test_lifetime "-O2 -std=c11 -Wall -Wextra" test_lifetime.c
run test_decoder  "-O2 -std=c11 -Wall -Wextra" test_decoder.c
run test_cursor_engine "-O2 -std=c11 -Wall -Wextra" test_cursor_engine.c
run test_playout "-O2 -std=c11 -Wall -Wextra" test_playout.c
run test_quarantine "-O2 -std=c11 -Wall -Wextra" test_quarantine.c
run test_content "-O2 -std=c11 -Wall -Wextra" test_content.c
run test_wireless_gate "-O2 -std=c11 -Wall -Wextra" test_wireless_gate.c
run sim2        "-O2 -std=c11"                sim2.c
run old_unit    "-O2 -std=c11 -Wall -Wextra"  unit.c
run old_sim     "-O2 -std=c99"                sim.c
if [ "${SAN:-0}" = 1 ]; then
  for t in test_core test_net test_sender test_lifetime test_decoder test_cursor_engine test_playout test_quarantine test_content sim2; do src="$t.c"
    run "${t}_asan_ubsan" "-O1 -g -std=c11 -fsanitize=address,undefined -fno-omit-frame-pointer" "$src"
    run "${t}_tsan"       "-O1 -g -std=c11 -fsanitize=thread" "$src"
  done
fi
echo "log parser fixture:"; python3 -I "$ROOT/tools/pd-log-parse.py" "$ROOT/tests/fixtures/sample-ipad-log.txt" > "$RES/pd-log-parse-fixture.txt" 2>&1 && tail -n 3 "$RES/pd-log-parse-fixture.txt"
[ $FAIL -eq 0 ] && echo "ALL TESTS PASSED" || { echo "SOME TESTS FAILED"; exit 1; }
