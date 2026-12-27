#!/usr/bin/env bash
set -euo pipefail
# Build a pinned official rlottie checkout, without changing the user's SDK
# or the original comparison checkout. No device access or benchmark here.
ROOT="$1"
DEV="$2"
DEST="$3"
SDK="$DEV/.theos/sdks/iPhoneOS8.4.1.sdk"
LD="$DEV/.theos/toolchain/ld64-classic/ld"
REV=ea06d2f29ba01b8d06c00a838d107f5e484ae59b
HDR_REV=3da9473a817576c6a94c3f8e0842f3210b0e8aa9
fail(){ echo "RLottie build: $*" >&2; exit 1; }
for tool in git cmake python3 xcrun lipo; do command -v "$tool" >/dev/null || fail "missing $tool"; done
mkdir -p "$DEST"
CC="$(xcrun --find clang)"
CXX="$(xcrun --find clang++)"
SRC="${TG_RLOTTIE_SRC:-$ROOT/Build/RLottie59-probe.mdPiVC/rlottie}"
if [ ! -d "$SRC/.git" ]; then
    SRC="$DEST/upstream"
    git clone --no-checkout --depth 1 https://github.com/Samsung/rlottie.git "$SRC"
    git -C "$SRC" fetch --depth 1 origin "$REV"
    git -C "$SRC" checkout --detach "$REV"
fi
test "$(git -C "$SRC" rev-parse HEAD)" = "$REV" || fail "unexpected rlottie commit"
test -z "$(git -C "$SRC" status --porcelain --untracked-files=no)" || fail "rlottie checkout modified; use clean pinned source"
echo "RLottie commit: $REV"
mkdir "$DEST/src"
git -C "$SRC" archive "$REV" | tar -xf - -C "$DEST/src"
python3 "$ROOT/Tools/patch-rlottie53162.py" "$DEST/src"
# 97% of the previous build compiled. The C API translation unit saw only an
# incomplete std::string declaration in the legacy libc++ headers. Add the
# required standard-library includes to the isolated source copy.
python3 - "$DEST/src/inc/rlottie.h" <<'PY'
from pathlib import Path
import sys,re
p=Path(sys.argv[1]);s=p.read_text()
missing=[h for h in ('string','tuple') if not re.search(r'^\s*#\s*include\s*<'+h+r'>',s,re.M)]
if missing:
    m=re.search(r'^\s*#\s*include[^\n]*',s,re.M)
    if not m:raise SystemExit('Unexpected rlottie header')
    s=s[:m.start()]+'\n'+''.join('#include <'+h+'>\n' for h in missing)+s[m.start():]
    p.write_text(s)
print('RLottie explicit C++ header dependencies: PASS')
PY
# Prefer the exact libc++ checkout already proven in the user's prior compile.
CXX_HEADERS="${TG_CXX_HEADERS:-}"
if [ -z "$CXX_HEADERS" ]; then
    for h in "$ROOT"/Build/RLottie59-cxx.*/libcxx-36/include; do
        if [ -f "$h/cmath" ] && [ "$(git -C "$h/.." rev-parse HEAD 2>/dev/null || true)" = "$HDR_REV" ]; then CXX_HEADERS="$h";break;fi
    done
fi
if [ -z "$CXX_HEADERS" ]; then
    git clone --depth 1 --branch release_36 https://llvm.googlesource.com/libcxx "$DEST/libcxx-36"
    test "$(git -C "$DEST/libcxx-36" rev-parse HEAD)" = "$HDR_REV" || fail "unexpected libc++ commit"
    CXX_HEADERS="$DEST/libcxx-36/include"
fi
test -f "$CXX_HEADERS/cmath" && test -f "$CXX_HEADERS/string" && test -f "$CXX_HEADERS/__config" || fail "missing C++ headers"
echo "Legacy libc++ headers: $CXX_HEADERS"
# Recheck the native linker with the selected headers; no separate benchmark.
cat > "$DEST/link-check.cpp" <<'CPP'
#include <string>
#include <vector>
#include <cmath>
#include <memory>
#include <mutex>
int main(int argc,char **argv){std::vector<std::string> v;v.emplace_back(argc>0?argv[0]:"");auto p=std::make_unique<double>(std::sqrt(double(v[0].size()+1)));std::mutex m;std::lock_guard<std::mutex> g(m);return *p==0;}
CPP
"$CXX" -arch armv7s -isysroot "$SDK" -miphoneos-version-min=8.0 \
    -std=c++14 -stdlib=libc++ -nostdinc++ -isystem "$CXX_HEADERS" \
    -O2 -fno-exceptions -fno-rtti -fuse-ld="$LD" "$DEST/link-check.cpp" -o "$DEST/link-check"
lipo -verify_arch armv7s "$DEST/link-check"
cmake -S "$DEST/src" -B "$DEST/cmake" \
    -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$SDK" \
    -DCMAKE_OSX_ARCHITECTURES=armv7s -DCMAKE_OSX_DEPLOYMENT_TARGET=8.0 \
    -DCMAKE_C_COMPILER="$CC" -DCMAKE_CXX_COMPILER="$CXX" \
    -DCMAKE_CXX_FLAGS="-stdlib=libc++ -nostdinc++ -isystem \"$CXX_HEADERS\" -fPIC" \
    -DCMAKE_C_FLAGS="-fPIC" -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=OFF -DLOTTIE_MODULE=OFF -DLOTTIE_THREAD=OFF \
    -DLOTTIE_CACHE=OFF -DLOTTIE_TEST=OFF
cmake --build "$DEST/cmake" --target rlottie --parallel 4
LIB="$(find "$DEST/cmake" -name librlottie.a -type f -print -quit)"
test -n "$LIB" || fail "static library missing"
lipo -verify_arch armv7s "$LIB"
cp "$LIB" "$DEST/librlottie.a"
test -f "$DEST/src/inc/rlottie_capi.h" || fail "C API header missing"
# TG59 Mach-O NEON fix: keep ARM vector acceleration, supply ELF-only helpers.
cat > "$DEST/neon-macho.c" <<'CNEON'
/* Mach-O replacements for the two missing Pixman ARM32 entry points.
 * Premultiplied little-endian ARGB8888, strides in 32-bit pixels. */
#include <stdint.h>
#if defined(__ARM_NEON__) || defined(__ARM_NEON)
#include <arm_neon.h>
#define TG_NEON 1
#elif defined(__arm__) && defined(__APPLE__)
#error ARMv7s NEON support required
#endif
static inline uint32_t over_pixel(uint32_t d, uint32_t s, unsigned inv) {
    uint32_t out=0;
    for(unsigned b=0;b<32;b+=8) {
        unsigned x=((d>>b)&255u)*inv+128u;
        unsigned y=((s>>b)&255u)+((x+(x>>8))>>8);
        out|=(uint32_t)(y>255u?255u:y)<<b;
    }
    return out;
}
void pixman_composite_src_n_8888_asm_neon(int32_t w,int32_t h,uint32_t *dst,int32_t stride,uint32_t src) {
    if(w<=0||h<=0)return;
#ifdef TG_NEON
    uint32x4_t v=vdupq_n_u32(src);
#endif
    for(int32_t y=0;y<h;y++){
        int32_t i=0;
#ifdef TG_NEON
        for(;i<=w-4;i+=4)vst1q_u32(dst+i,v);
#endif
        for(;i<w;i++)dst[i]=src;
        if(y+1<h)dst+=stride;
    }
}
void pixman_composite_over_n_8888_asm_neon(int32_t w,int32_t h,uint32_t *dst,int32_t stride,uint32_t src) {
    if(w<=0||h<=0)return;
    unsigned a=src>>24, inv=255u-a;
    if(a==255u){pixman_composite_src_n_8888_asm_neon(w,h,dst,stride,src);return;}
    if(src==0)return;
#ifdef TG_NEON
    uint8x8_t m=vdup_n_u8((uint8_t)inv);
    uint8x16_t sv=vreinterpretq_u8_u32(vdupq_n_u32(src));
    uint16x8_t bias=vdupq_n_u16(128u);
#endif
    for(int32_t y=0;y<h;y++){
        int32_t i=0;
#ifdef TG_NEON
        for(;i<=w-4;i+=4){
            uint8x16_t d=vreinterpretq_u8_u32(vld1q_u32(dst+i));
            uint16x8_t lo=vaddq_u16(vmull_u8(vget_low_u8(d),m),bias);
            uint16x8_t hi=vaddq_u16(vmull_u8(vget_high_u8(d),m),bias);
            lo=vaddq_u16(lo,vshrq_n_u16(lo,8));
            hi=vaddq_u16(hi,vshrq_n_u16(hi,8));
            uint8x16_t scaled=vcombine_u8(vshrn_n_u16(lo,8),vshrn_n_u16(hi,8));
            vst1q_u32(dst+i,vreinterpretq_u32_u8(vqaddq_u8(sv,scaled)));
        }
#endif
        for(;i<w;i++)dst[i]=over_pixel(dst[i],src,inv);
        if(y+1<h)dst+=stride;
    }
}
CNEON
"$CC" -arch armv7s -isysroot "$SDK" -miphoneos-version-min=8.0 \
    -O3 -fPIC -std=c99 -c "$DEST/neon-macho.c" -o "$DEST/neon-macho.o"
lipo -verify_arch armv7s "$DEST/neon-macho.o"
"$(xcrun --find ar)" -r "$DEST/librlottie.a" "$DEST/neon-macho.o"
"$(xcrun --find ranlib)" "$DEST/librlottie.a"
# Link the actual animation API (not a standalone benchmark). This pulls
# the renderer and catches missing transitive symbols before app compilation.
cat > "$DEST/rlottie-link-check.c" <<'CLINK'
#include "rlottie_capi.h"
int main(int argc, char **argv) {
    unsigned int buf[16]={0};
    Lottie_Animation *a=lottie_animation_from_data(argc>1?argv[1]:"{}", "link-check", "");
    if(a){lottie_animation_render(a,0,buf,4,4,16);lottie_animation_destroy(a);}
    return 0;
}
CLINK
"$CC" -arch armv7s -isysroot "$SDK" -miphoneos-version-min=8.0 \
    -I"$DEST/src/inc" -fuse-ld="$LD" "$DEST/rlottie-link-check.c" \
    "$DEST/librlottie.a" -lc++ -lz -lm -o "$DEST/rlottie-link-check"
lipo -verify_arch armv7s "$DEST/rlottie-link-check"
echo "RLottie ARMv7s full API link: PASS"
echo "RLottie static ARMv7s dependency: PASS"
