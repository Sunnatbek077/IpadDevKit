#!/usr/bin/env bash
# Versioned cache of a verified native dependency; no network/device work on a hit.
set -euo pipefail
ROOT="$1"; DEV="$2"; DEST="$3"
BUILDER="$ROOT/Tools/build-rlottie53159.sh"
SDK="$DEV/.theos/sdks/iPhoneOS8.4.1.sdk"
LD="$DEV/.theos/toolchain/ld64-classic/ld"
CACHE="$ROOT/Build/DependencyCache/RLottie53165"
mkdir -p "$CACHE"
# An explicit override may not be pinned. Respect it, but do not share its
# output with the default cache or infer provenance from older releases.
if [ -n "${TG_RLOTTIE_SRC:-}" ] || [ -n "${TG_CXX_HEADERS:-}" ] || [ "${TG_CLEAN_BUILD:-0}" = 1 ]; then
    echo "RLottie cache bypass: explicit source/header override or clean build"
    exec bash "$BUILDER" "$ROOT" "$DEV" "$DEST"
fi
# The builder validates the pinned commits. If they exist locally, also reject
# edits to tracked inputs before using any cached binary.
SRC="$ROOT/Build/RLottie59-probe.mdPiVC/rlottie"
if [ -d "$SRC/.git" ]; then
    test "$(git -C "$SRC" rev-parse HEAD)" = ea06d2f29ba01b8d06c00a838d107f5e484ae59b
    test -z "$(git -C "$SRC" status --porcelain --untracked-files=no)"
fi
# Include actual contents of the SDK headers/libraries via a tree fingerprint
# (each file size/mtime recorded), plus exact builder/patch/linker and compiler
# identity. Cache stays local to this project and is invalidated on tool changes.
KEY="$(python3 - "$ROOT" "$SDK" "$LD" "$BUILDER" <<'PY'
import hashlib,os,sys,subprocess
from pathlib import Path
root,sdk,ld,builder=map(Path,sys.argv[1:])
h=hashlib.sha256()
def add(x):h.update(str(x).encode());h.update(b'\0')
for p in (builder,root/'Tools/patch-rlottie53162.py',ld,root/'Tools/rlottie-cache53165.sh'):
    add(p.resolve());h.update(p.read_bytes())
for cmd in (['xcrun','--find','clang'],['xcrun','--find','clang++'],['xcrun','clang','--version'],['xcrun','clang++','--version'],['cmake','--version']):
    h.update(subprocess.check_output(cmd))
add(sdk.resolve())
for directory,dirs,files in os.walk(sdk,followlinks=False):
    dirs.sort()
    for name in sorted(dirs+files):
        p=Path(directory)/name;st=p.lstat()
        add(p.relative_to(sdk));add(st.st_size);add(st.st_mtime_ns)
        if p.is_symlink():add(os.readlink(p))
# Pinned fallback libc++ source is verified by the builder; ensure a selected
# local tracked checkout has not been changed (untracked includes too).
for header in sorted((root/'Build').glob('RLottie59-cxx.*/libcxx-36/include')):
    if not (header/'cmath').is_file():continue
    rev=subprocess.run(['git','-C',str(header.parent),'rev-parse','HEAD'],capture_output=True,text=True)
    if rev.stdout.strip()!='3da9473a817576c6a94c3f8e0842f3210b0e8aa9':continue
    status=subprocess.check_output(['git','-C',str(header.parent),'status','--porcelain'])
    add(header.resolve());h.update(status)
    if status:
        for p in sorted(header.rglob('*')):
            if p.is_file():add(p.relative_to(header));h.update(p.read_bytes())
    break
print(h.hexdigest())
PY
)"
ENTRY="$CACHE/$KEY"
valid() {
    test -f "$1/manifest.sha256" &&
    test -f "$1/librlottie.a" &&
    test -f "$1/src/inc/rlottie_capi.h" &&
    (cd "$1" && shasum -a 256 -c manifest.sha256 >/dev/null 2>&1) &&
    lipo -verify_arch armv7s "$1/librlottie.a"
}
if valid "$ENTRY"; then
    echo "RLottie verified cache: HIT"
else
    echo "RLottie verified cache: MISS (one native build)"
    # Publish atomically. An invalid existing directory is preserved; a
    # successful fresh result is used for this build rather than overwriting it.
    WORK="$(mktemp -d "$CACHE/.build.XXXXXX")"
    trap 'rm -rf "$WORK"' EXIT
    bash "$BUILDER" "$ROOT" "$DEV" "$WORK/full"
    mkdir -p "$WORK/entry/src" "$WORK/entry/cmake"
    cp -p "$WORK/full/librlottie.a" "$WORK/entry/"
    cp -R "$WORK/full/src/inc" "$WORK/entry/src/"
    for n in "$WORK/full/src"/LICENSE* "$WORK/full/src"/COPYING*; do
        if [ -f "$n" ]; then cp -p "$n" "$WORK/entry/src/"; fi
    done
    if [ -d "$WORK/full/src/licenses" ]; then cp -R "$WORK/full/src/licenses" "$WORK/entry/src/"; fi
    # Preserve generated public configuration headers, if present.
    for h in "$WORK/full/cmake/"*.h; do if [ -f "$h" ]; then cp -p "$h" "$WORK/entry/cmake/"; fi; done
    (cd "$WORK/entry" && find librlottie.a src cmake -type f -print | LC_ALL=C sort | while IFS= read -r f; do shasum -a 256 "$f"; done > manifest.sha256)
    valid "$WORK/entry"
    # Lock publication only; never expose a partially copied archive.
    if mkdir "$CACHE/.publish-$KEY" 2>/dev/null; then
        if ! valid "$ENTRY"; then
            if [ -e "$ENTRY" ]; then mv "$ENTRY" "$WORK/invalid"; fi
            mv "$WORK/entry" "$ENTRY"
        fi
        rmdir "$CACHE/.publish-$KEY"
    fi
    if ! valid "$ENTRY"; then ENTRY="$WORK/entry"; valid "$ENTRY"; fi
fi
mkdir -p "$DEST"
cp -R "$ENTRY/src" "$DEST/"
cp -R "$ENTRY/cmake" "$DEST/"
cp -p "$ENTRY/librlottie.a" "$DEST/"
echo "RLottie static ARMv7s dependency: PASS"
