#!/bin/bash

# Portable build: skip identical source/destination files.
cp() {
    if [ "$#" -ge 2 ]; then
        local src="${@: -2:1}"
        local dst="${@: -1}"

        if [ -e "$src" ] && [ -e "$dst" ] &&
           [ "$src" -ef "$dst" ]; then
            echo "[SKIP] Identical file: $src"
            return 0
        fi
    fi

    command cp "$@"
}


PD_PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
PD_DEVKIT_ROOT="$(cd "$PD_PROJECT_ROOT/../.." && pwd -P)"

# PersonalDisplay v0.9.1.1 local build (macOS + Theos). Run on the Mac that owns the IpadDevKit tree.
#   tools/build-local.sh [IpadDevKit-root]          (default: ${PD_DEVKIT_ROOT})
# What it does, in order:
#   1. verifies every source file exists and the shared headers are byte-identical in host/ and ipad/
#   2. backs up the existing project directory (aborts if the backup path exists)
#   3. copies sources, tests and tools into the project (NEVER touches ipad/control, ipad/packages, the Theos tree
#      or the linker override in the Makefile's Theos setup beyond the version bump shipped in ipad/Makefile)
#   4. compiles the host with ALL v0.9.1 modules, builds the iPad package with the Theos legacy SDK (iPhoneOS 8.4.1 / armv7s)
#   5. prints the .deb path. It performs NO remote installation. Install only with the explicit command printed at the end.
# Nothing in this script was executed by the author (the authoring environment was Linux without the Apple SDK): see ENGINEERING-REPORT.md.
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"
ROOT="${1:-${PD_DEVKIT_ROOT}}"
DST="$ROOT/projects/PersonalDisplay"
THEOS_DIR="$ROOT/.theos"
VER=0.9.1.1
[[ -d "$DST/host" && -d "$DST/ipad" && -d "$THEOS_DIR" ]] || { echo 'IpadDevKit project or Theos not found'; exit 1; }

# modules shared by host and iPad (must be byte-identical copies) and host/iPad only modules
SHARED="pd_proto.h pd_net.h pd_conn.h pd_recover.h pd_log.h pd_msg.h pd_cursor.h pd_listener.h"
HOST_ONLY="h264.m pd_curhost.h pd_content.h pd_scheduler.h pd_sendq.h pd_sender.h pd_cc.h pd_rxacct.h touch.h power.h reconnect.sh"
IPAD_ONLY="main.m pd_quarantine.h pd_decslots.h pd_decasync.h pd_playout.h Makefile Info.plist"
for F in $SHARED; do
    [[ -f "$SRC/host/$F" && -f "$SRC/ipad/$F" ]] || { echo "Missing shared module: $F"; exit 1; }
    cmp "$SRC/host/$F" "$SRC/ipad/$F" || { echo "Shared header differs between host/ and ipad/: $F"; exit 1; }
done
for F in $HOST_ONLY; do [[ -f "$SRC/host/$F" ]] || { echo "Missing host source: $F"; exit 1; }; done
for F in $IPAD_ONLY; do [[ -f "$SRC/ipad/$F" ]] || { echo "Missing iPad source: $F"; exit 1; }; done
grep -q "PACKAGE_VERSION = $VER" "$SRC/ipad/Makefile" || { echo "ipad/Makefile is not version $VER"; exit 1; }

BACKUP="$ROOT/projects/PersonalDisplay-pre-v0911-$(date +%Y%m%d-%H%M%S)"
[[ ! -e "$BACKUP" ]] || { echo 'Backup path already exists'; exit 1; }
cp -R "$DST" "$BACKUP"
echo "Backup: $BACKUP"

# copy sources. ipad/control, ipad/packages, ipad/.theos and every other local file are left exactly as they are.
for F in $SHARED $HOST_ONLY; do cp "$SRC/host/$F" "$DST/host/$F"; done
for F in $SHARED $IPAD_ONLY; do cp "$SRC/ipad/$F" "$DST/ipad/$F"; done
mkdir -p "$DST/tests" "$DST/tools" "$DST/docs"
cp -R "$SRC/tests/." "$DST/tests/"
cp -R "$SRC/tools/." "$DST/tools/"
cp "$SRC/docs/"* "$DST/docs/" 2>/dev/null || true
cp "$SRC/RELEASE-NOTES.md" "$DST/RELEASE-NOTES-v0.9.1.1.md" 2>/dev/null || true

# the Debian control file is owned by the local project: only its Version line is bumped (a backup of the file is in $BACKUP).
if [[ -f "$DST/ipad/control" ]]; then
    if grep -q '^Version:' "$DST/ipad/control"; then
        sed -i.bak "s/^Version:.*/Version: $VER/" "$DST/ipad/control" && rm -f "$DST/ipad/control.bak"
        echo "ipad/control: Version set to $VER (all other fields preserved)"
    else echo "ipad/control has no Version line: left untouched"; fi
else echo "ipad/control not found in project: nothing to preserve or bump"; fi

# 4a. host. All modules are header-only and included by h264.m; -I makes the include set explicit.
xcrun clang -O3 -fobjc-arc -fblocks -mmacosx-version-min=14.0 -I"$DST/host" \
  -framework Cocoa -framework CoreGraphics -framework ScreenCaptureKit \
  -framework VideoToolbox -framework CoreMedia -framework CoreVideo \
  -framework ApplicationServices -framework IOKit \
  "$DST/host/h264.m" -o "$DST/host/display-host-h264.new"
mv "$DST/host/display-host-h264.new" "$DST/host/display-host-h264"
echo "Host built: $DST/host/display-host-h264"

# 4b. iPad package (Theos legacy toolchain; the ld64-classic linker override lives in ipad/Makefile and is unchanged).
find "$DST/ipad/packages" -maxdepth 1 -name "com.personal.display_$VER*.deb" -type f -delete 2>/dev/null || true
THEOS="$THEOS_DIR" make -C "$DST/ipad" clean
THEOS="$THEOS_DIR" make -C "$DST/ipad" package FINALPACKAGE=1
DEB="$(find "$DST/ipad/packages" -maxdepth 1 -type f -name "com.personal.display_$VER*.deb" -print | head -n 1)"
[[ -n "$DEB" ]] || { echo "Expected v$VER package not found"; exit 1; }
echo "BUILD SUCCESS: $DEB"
echo 'No remote installation has been performed.'
echo "To install (explicit, manual; adjust the address):"
echo "  scp \"$DEB\" root@<ipad-ip>:/tmp/ && ssh root@<ipad-ip> 'dpkg -i /tmp/$(basename "$DEB")'"
