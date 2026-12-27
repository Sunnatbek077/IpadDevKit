#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"

restore_repo() {
    local url="$1"
    local path="$2"
    local revision="$3"

    if [ -d "$path/.git" ] || [ -f "$path/.git" ]; then
        if [ "$(git -C "$path" rev-parse HEAD)" != "$revision" ]; then
            echo "ERROR: Existing dependency has a different revision: $path"
            exit 1
        fi

        echo "Already installed: $path"
        return
    fi

    if [ -e "$path" ]; then
        echo "ERROR: Existing directory: $path"
        exit 1
    fi

    mkdir -p "$(dirname "$path")"
    git clone --no-checkout "$url" "$path"
    git -C "$path" checkout --detach "$revision"
}

source "$ROOT/tools/bootstrap-host.sh"
ipaddevkit_host_setup

echo "Installing Theos..."

restore_repo \
    https://github.com/theos/theos.git \
    "$ROOT/.theos" \
    8167f59de02fd32cf45b16bfcb1330dfa5c9974c

git -C "$ROOT/.theos" submodule update --init --recursive -- \
    vendor/dm.pl \
    vendor/include \
    vendor/lib \
    vendor/logos \
    vendor/nic

echo "Installing OpenSSL source..."

restore_repo \
    https://github.com/openssl/openssl.git \
    "$ROOT/projects/Telegram/Vendor/openssl" \
    45e844fa2a14ec92d146bd8f5778ac130b6625fb

echo "Git dependencies restored."


REPO="Sunnatbek077/IpadDevKit"
SDK_REV="2f350b3933de82fac53420c3bf7f0b33ab14b825"
SDK="$ROOT/.theos/sdks/iPhoneOS8.4.1.sdk"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

if [ ! -d "$SDK" ]; then
    echo "Installing iOS 8.4.1 SDK..."

    git clone --filter=blob:none --no-checkout \
        https://github.com/EthanRDoesMC/sdks.git \
        "$WORK/sdk"

    git -C "$WORK/sdk" fetch origin "$SDK_REV"

    SDK_PATH="iPhoneOS8.4.1.sdk"
    git -C "$WORK/sdk" cat-file -e "${SDK_REV}:${SDK_PATH}"

    git -C "$WORK/sdk" sparse-checkout set --cone "$SDK_PATH"
    git -C "$WORK/sdk" checkout --detach "$SDK_REV"

    mkdir -p "$(dirname "$SDK")"
    ditto "$WORK/sdk/$SDK_PATH" "$SDK"
else
    echo "SDK already installed."
fi

# Legacy SDK compatibility: IOSurface headers
mkdir -p "$SDK/usr/include"

if [ ! -e "$SDK/usr/include/IOSurface" ] &&
   [ ! -L "$SDK/usr/include/IOSurface" ]; then

    ln -s "../../System/Library/Frameworks/IOSurface.framework/Headers" \
        "$SDK/usr/include/IOSurface"
fi

test -f "$SDK/usr/include/IOSurface/IOSurfaceRef.h"

echo "IOSurface SDK compatibility: PASS"

DEP_PATHS=(
    "projects/Telegram/Build/RPCRecoveryBuild-1796909640-12504/audio-codecs"
    ".theos/toolchain/ld64-classic/ld"
    ".theos/toolchain/ld64-classic/lib"
    "projects/Telegram/Vendor/ffmpeg-4.4.9-armv7s"
    "projects/Telegram/Vendor/openssl-armv7s"
    "projects/Telegram/Vendor/webp-1.6.0-armv7s"
    "projects/Telegram/Vendor/SourceCache"
)

NEED_DEPS=0

for path in "${DEP_PATHS[@]}"; do
    if [ ! -e "$ROOT/$path" ]; then
        NEED_DEPS=1
    fi
done

if [ "$NEED_DEPS" -eq 1 ]; then
    echo "Downloading ARMv7s dependencies..."

    command -v gh >/dev/null || {
        echo "Install GitHub CLI: brew install gh"
        exit 1
    }

    gh auth status

    gh release download dependencies-v2 \
        --repo "$REPO" \
        --pattern dependencies-v2.tar.gz \
        --dir "$WORK"

    (
        cd "$WORK"
        shasum -a 256 -c "$ROOT/dependencies.sha256"
    )

    mkdir "$WORK/extracted"

    tar -xzf "$WORK/dependencies-v2.tar.gz" \
        -C "$WORK/extracted"

    for path in "${DEP_PATHS[@]}"; do
        if [ ! -e "$ROOT/$path" ]; then
            mkdir -p "$(dirname "$ROOT/$path")"
            ditto "$WORK/extracted/$path" "$ROOT/$path"
        fi
    done
fi

# Required by the existing TAPI build.
if [ ! -f /opt/homebrew/opt/zstd/lib/libzstd.1.dylib ]; then
    brew install zstd
fi

test -x "$ROOT/.theos/toolchain/ld64-classic/ld"
test -d "$SDK"

echo "=================================="
echo "Core dependencies restored."
echo "=================================="

ipaddevkit_verify_core
ipaddevkit_restore_rlottie

if [ "${1:-}" = "--verify" ]; then
    ipaddevkit_verify_all
fi
