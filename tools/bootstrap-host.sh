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

    echo "Detected: $version"
    echo "Compatibility will be tested using ARMv7s linking."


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

    test -f "$ROOT/projects/Telegram/Build/RPCRecoveryBuild-1796909640-12504/audio-codecs/lib/libopusfile.a"

    while IFS= read -r -d '' archive; do
        lipo -verify_arch armv7s "$archive" ||
            ipaddevkit_fail "Invalid codec architecture: $archive"
    done < <(
        find "$ROOT/projects/Telegram/Build/RPCRecoveryBuild-1796909640-12504/audio-codecs/lib"             -type f -name '*.a' -print0
    )

    echo "[PASS] Audio codecs ARMv7s"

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
            gmake -C "$ROOT/projects/$project" clean package

        echo "[PASS] $project"
    done
}

ipaddevkit_restore_rlottie() {
    echo "===== RLOTTIE RESTORATION ====="

    local tg dest

    tg="$ROOT/projects/Telegram"
    dest="$tg/Build/Bootstrap-RLottie"

    mkdir -p "$tg/Build"

    if [ ! -f "$dest/librlottie.a" ] ||
       [ ! -f "$dest/src/inc/rlottie_capi.h" ]; then

        bash "$tg/Tools/rlottie-cache53165.sh" \
            "$tg" "$ROOT" "$dest"
    fi

    test -f "$dest/librlottie.a"
    test -f "$dest/src/inc/rlottie_capi.h"

    lipo -verify_arch armv7s "$dest/librlottie.a"

    echo "[PASS] RLottie ARMv7s"
}

ipaddevkit_verify_all() {
    ipaddevkit_verify_samples

    echo "===== TELEGRAMLEGACY BUILD ====="

    (
        cd "$ROOT/projects/Telegram"
        export THEOS="$ROOT/.theos"
        bash ./install.sh --build-only
    )

    echo "[PASS] TelegramLegacy"

    echo "===== PERSONALDISPLAY BUILD ====="

    local script
    script="$ROOT/projects/PersonalDisplay/tools/build-local.sh"

    test -f "$script"
    bash -n "$script"

    if grep -nE \
        '(^|[[:space:];|&])(ssh|scp|sshpass|ideviceinstaller|ios-deploy)([[:space:]]|$)' \
        "$script" | grep -vE '^[0-9]+:[[:space:]]*echo[[:space:]]'; then
        ipaddevkit_fail "Review PersonalDisplay deployment commands"
    fi

    (
        cd "$ROOT/projects/PersonalDisplay"
        export THEOS="$ROOT/.theos"
        bash ./tools/build-local.sh
    )

    echo "[PASS] PersonalDisplay local build"

    echo "========================================"
    echo "ALL FOUR PROJECT BUILD SCRIPTS PASSED"
    echo "========================================"
}
