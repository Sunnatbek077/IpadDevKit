#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEVKIT="$(cd "$ROOT/../.." && pwd)"

SDK="$DEVKIT/.theos/sdks/iPhoneOS8.4.1.sdk"
SOURCE="$ROOT/Vendor/openssl"
BUILD="$ROOT/Build/openssl-armv7s"
PREFIX="$ROOT/Vendor/openssl-armv7s"
LLVM="$(brew --prefix llvm)/bin"

export CC="$(xcrun --find clang)"
export AR="$LLVM/llvm-ar"
export RANLIB="$LLVM/llvm-ranlib"

export SDKROOT="$SDK"
export IPHONEOS_DEPLOYMENT_TARGET=8.0

mkdir -p "$BUILD" "$PREFIX"

echo "===== BUILD CONFIGURATION ====="
echo "SDK: $SDK"
echo "Compiler: $CC"
echo "Architecture: ARMv7s"
echo "Deployment target: iOS 8.0"
echo "Source: $SOURCE"
echo "Output: $PREFIX"

cat > "$BUILD/armv7s.conf" <<'CONF'
my %targets = (
    "ios-armv7s-legacy" => {
        inherit_from => [ "ios-common" ],
        CC => $ENV{CC},
        cflags => add(
            "-arch armv7s",
            "-isysroot \"$ENV{SDKROOT}\"",
            "-miphoneos-version-min=8.0",
            "-fno-common"
        ),
        asm_arch => "armv4",
        perlasm_scheme => "ios32",
    },
);
CONF

cd "$BUILD"

perl "$SOURCE/Configure" \
    --config="$BUILD/armv7s.conf" \
    ios-armv7s-legacy \
    -DBROKEN_CLANG_ATOMICS \
    no-asm \
    no-shared \
    no-dso \
    no-module \
    no-tests \
    no-apps \
    no-docs \
    no-ssl \
    --prefix="$PREFIX" \
    --openssldir="$PREFIX/ssl" \
    -O2

echo "===== COMPILING ====="

make -j"$(sysctl -n hw.logicalcpu)" build_libs \
    2>&1 | tee "$BUILD/build.log"

echo "===== INSTALLING ====="

make install_dev

echo "===== VERIFYING ====="

test -f "$PREFIX/lib/libcrypto.a" || {
    echo "[ERROR] libcrypto.a not found"
    exit 1
}

ls -lh "$PREFIX/lib/libcrypto.a"

xcrun lipo -info "$PREFIX/lib/libcrypto.a"

echo "===== BUILD COMPLETE ====="
