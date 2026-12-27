#!/usr/bin/env bash

ipaddevkit_fail() {
    echo "[ERROR] $*" >&2
    exit 1
}

ipaddevkit_require() {
    command -v "$1" >/dev/null 2>&1 ||
        ipaddevkit_fail "Missing command: $1"
}

ipaddevkit_host_setup() {
    echo "===== HOST ENVIRONMENT ====="

    [ "$(uname -s)" = "Darwin" ] ||
        ipaddevkit_fail "macOS required"

    [ "$(uname -m)" = "arm64" ] ||
        ipaddevkit_fail "Native Apple Silicon terminal required"

    sw_vers

    if ! xcodebuild -version; then
        ipaddevkit_fail "Install and initialize full Xcode first"
    fi

    local version
    version="$(xcodebuild -version | sed -n '1p')"

    case "$version" in
        "Xcode 27.2"|"Xcode 27.2."*)
            ;;
        *)
            if [ "${IPADDEVKIT_ALLOW_XCODE_MISMATCH:-0}" != "1" ]; then
                ipaddevkit_fail "Expected Xcode 27.2; found $version"
            fi
            ;;
    esac

    xcrun --sdk iphoneos --show-sdk-path >/dev/null ||
        ipaddevkit_fail "Xcode iOS toolchain unavailable"

    echo "===== HOMEBREW ====="

    if [ ! -x /opt/homebrew/bin/brew ]; then
        /bin/bash -c "$(
            curl -fsSL \
            https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh
        )"
    fi

    eval "$(/opt/homebrew/bin/brew shellenv)"

    export HOMEBREW_NO_AUTO_UPDATE=1

    echo "===== HOST DEPENDENCIES ====="

    command -v gh >/dev/null || brew install gh
    command -v cmake >/dev/null || brew install cmake
    command -v python3 >/dev/null || brew install python
    command -v ldid >/dev/null || brew install ldid
    command -v gmake >/dev/null || brew install make
    command -v pkg-config >/dev/null || brew install pkgconf

    if [ ! -f /opt/homebrew/opt/zstd/lib/libzstd.1.dylib ]; then
        brew install zstd
    fi

    for tool in git gh cmake python3 ldid make \
        xcrun lipo otool tar shasum ditto; do
        ipaddevkit_require "$tool"
    done

    if ! gh auth status --hostname github.com; then
        gh auth login --hostname github.com \
            --git-protocol https --web
    fi

    echo "[PASS] Host environment"
}

ipaddevkit_verify_core() {
    echo "===== VERIFYING CORE DEPENDENCIES ====="

    local sdk ld libdir cc probe directory archive count

    sdk="$ROOT/.theos/sdks/iPhoneOS8.4.1.sdk"
    ld="$ROOT/.theos/toolchain/ld64-classic/ld"
    libdir="$ROOT/.theos/toolchain/ld64-classic/lib"

    test -f "$sdk/usr/include/IOSurface/IOSurfaceRef.h"
    test -x "$ld"
    test -f "$libdir/libtapi.dylib"

    otool -L "$ld"
    otool -L "$libdir/libtapi.dylib"

    for directory in \
        ffmpeg-4.4.9-armv7s \
        openssl-armv7s \
        webp-1.6.0-armv7s
    do
        count=0

        while IFS= read -r -d '' archive; do
            lipo -verify_arch armv7s "$archive" ||
                ipaddevkit_fail "Invalid architecture: $archive"

            count=$((count + 1))
        done < <(
            find "$ROOT/projects/Telegram/Vendor/$directory" \
                -type f -name '*.a' -print0
        )

        [ "$count" -gt 0 ] ||
            ipaddevkit_fail "No libraries found: $directory"

        echo "[PASS] $directory: $count ARMv7s libraries"
    done

    echo "===== CLASSIC LINKER TEST ====="

    cc="$(xcrun --find clang)"
    probe="$WORK/armv7s-probe"

    printf 'int main(void) { return 0; }\n' > "$probe.c"

    DYLD_LIBRARY_PATH="$libdir" \
        "$cc" \
        -arch armv7s \
        -isysroot "$sdk" \
        -miphoneos-version-min=8.0 \
        -fuse-ld="$ld" \
        "$probe.c" \
        -o "$probe"

    lipo -verify_arch armv7s "$probe"

    echo "[PASS] Classic ld64 ARMv7s link"
    echo "[PASS] Core dependency verification"
}

ipaddevkit_verify_samples() {
    echo "===== CLEAN BUILD TESTS ====="

    local project

    for project in hello-ios8 calculator-ios8; do
        THEOS="$ROOT/.theos" \
            make -C "$ROOT/projects/$project" clean package

        echo "[PASS] $project"
    done
}
