#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEV="${TG_DEVKIT:-$HOME/Github/IpadDevKit}"
VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.][0-9]+)?$ ]] || { echo "Invalid VERSION" >&2; exit 1; }
# Monotonic numeric build across the project's 0.52.8.2 -> 0.52.9 -> 0.53.0 convention.
IFS=. read -r MAJOR MINOR PATCH REVISION <<< "$VERSION"
REVISION="${REVISION:-0}"
# Extended revision support, preserving legacy build numbers.
[[ "$MAJOR" =~ ^[0-9]{1,3}$ && "$MINOR" =~ ^[0-9]{1,2}$ && "$PATCH" =~ ^[0-9]$ && "$REVISION" =~ ^[0-9]{1,3}$ ]] || { echo "Unsupported build-number version format" >&2; exit 1; }

REV_NUM="$((10#$REVISION))"
BUILD_BASE="$((10#$MAJOR * 10000 + 10#$MINOR * 100 + 10#$PATCH * 10))"

if (( REV_NUM <= 9 )); then
    BUILD_NUMBER="$((BUILD_BASE + REV_NUM))"
else
    BUILD_NUMBER="$((BUILD_BASE + 9)).$((REV_NUM - 9))"
fi
SDK="$DEV/.theos/sdks/iPhoneOS8.4.1.sdk"
LD="$DEV/.theos/toolchain/ld64-classic/ld"
CRYPTO="$ROOT/Vendor/openssl-armv7s"
AUDIO="$ROOT/Build/RPCRecoveryBuild-1796909640-12504/audio-codecs"
FFMPEG="${TG_FFMPEG:-$ROOT/Vendor/ffmpeg-4.4.9-armv7s}"
WEBP="${TG_WEBP:-$ROOT/Vendor/webp-1.6.0-armv7s}"

HOST="${SSH_HOST:-192.168.100.218}"
TARGET="${SSH_USER:-root}@$HOST"
DEST="/Applications/TelegramLegacy.app"

STAMP="$(date +%Y%m%d-%H%M%S)-$$"
BUILD="$ROOT/Build/Release-$VERSION-$STAMP"
APP="$BUILD/TelegramLegacy.app"
OLDAPP="/Users/sunnatbek/Github/IpadDevKit/projects/Telegram/Build/Backup-v0.52.4-outbox-20261214-003144-15314/output/TelegramLegacy.app"

MODE="${1:-}"
case "$MODE" in ''|--build-only) test "$#" -le 1 ;; --deploy-only) test "$#" = 2 ;; *) echo 'Usage: install.sh [--build-only | --deploy-only /absolute/path/TelegramLegacy.app]' >&2; exit 2;; esac

cd "$ROOT"

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

echo "=== TelegramLegacy v$VERSION ==="
if [ "$MODE" = --deploy-only ]; then
    APP="$(cd "$2" && pwd -P)"
    BUILD="$(dirname "$APP")"
    case "$APP" in "$ROOT"/Build/Release-"$VERSION"-*/TelegramLegacy.app) ;; *) fail "Deploy-only requires a build of current VERSION in Build/Release-$VERSION-*" ;; esac
    test -f "$BUILD/telegramlegacy-build.sha256" || fail "No successful build verification record"
    PLIST="$APP/Info.plist"
    python3 "$ROOT/Tools/schema-layer225.py" verify "$ROOT/Schema/api.json" "$APP/TLSchema.json"
    test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$PLIST")" = "$VERSION" || fail "Bundle version mismatch"
    test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$PLIST")" = com.telegramlegacy || fail "Bundle identifier mismatch"
    lipo -verify_arch armv7s "$APP/TelegramLegacy"
    plutil -lint "$PLIST"
    (cd "$APP" && shasum -a 256 -c "$BUILD/telegramlegacy-build.sha256") || fail "Build verification failed"
    if [ "${TG_REQUIRE_PIE:-0}" = 1 ]; then otool -hv "$APP/TelegramLegacy" | grep -qw PIE || fail "PIE required"; fi
    echo "DEPLOY ONLY: verified existing $APP"
else
CC="$(xcrun --find clang)"
LDID="$(command -v ldid)"
echo "[1/9] Build preflight"

test "$(cat VERSION)" = "$VERSION" || fail "Version mismatch"
test -d "$SDK" || fail "SDK missing"
test -x "$LD" || fail "Classic linker missing"
test -f "$CRYPTO/lib/libcrypto.a" || fail "OpenSSL missing"
test -f "$OLDAPP/Info.plist" || fail "Bundle template missing"
test -f Config/keychain-entitlements.plist || fail "Entitlements missing"

mkdir -p "$BUILD/objects"
python3 "$ROOT/Tools/schema-layer225.py" generate "$ROOT/Schema/api.json" "$BUILD/TLSchema.json"
python3 "$ROOT/Tests/verify-forum-schema.py" "$ROOT/Schema/api.json" "$BUILD/TLSchema.json"
python3 "$ROOT/Tests/management53126-schema-test.py" "$ROOT"
python3 "$ROOT/Tests/completion53186-source-test.py" "$ROOT"
python3 "$ROOT/Tests/emoji53187-source-test.py" "$ROOT"
python3 "$ROOT/Tests/emoji53190-source-test.py" "$ROOT"
python3 "$ROOT/Tests/core53191-source-test.py" "$ROOT"
python3 "$ROOT/Tests/gui53192-source-test.py" "$ROOT"
python3 "$ROOT/Tests/gui53193-source-test.py" "$ROOT"
python3 "$ROOT/Tests/completion53199-source-test.py" "$ROOT"
python3 "$ROOT/Tests/completion531100-source-test.py" "$ROOT"
python3 "$ROOT/Tests/ui531101-source-test.py" "$ROOT"
python3 "$ROOT/Tests/ui531102-source-test.py" "$ROOT"
python3 "$ROOT/Tests/completion531103-source-test.py" "$ROOT"
python3 "$ROOT/Tests/logout531104-source-test.py" "$ROOT"
python3 "$ROOT/Tests/login531105-source-test.py" "$ROOT"
python3 "$ROOT/Tests/export531106-source-test.py" "$ROOT"
python3 "$ROOT/Tests/cache531107-source-test.py" "$ROOT"
python3 "$ROOT/Tests/share531108-source-test.py" "$ROOT"
python3 "$ROOT/Tests/completion531109-source-test.py" "$ROOT"
python3 "$ROOT/Tests/completion53188-source-test.py" "$ROOT"
python3 "$ROOT/Tests/gui53189-source-test.py" "$ROOT"
python3 "$ROOT/Tests/poll-folder53127-source-test.py" "$ROOT"
python3 "$ROOT/Tests/functional53128-source-test.py" "$ROOT"
python3 "$ROOT/Tests/responsiveness53129-source-test.py" "$ROOT"
python3 "$ROOT/Tests/activity53133-source-test.py" "$ROOT"
python3 "$ROOT/Tests/features53136-source-test.py" "$ROOT"
python3 "$ROOT/Tests/picker53137-source-test.py" "$ROOT"
python3 "$ROOT/Tests/picker53138-source-test.py" "$ROOT"
python3 "$ROOT/Tests/picker53139-source-test.py" "$ROOT"
python3 "$ROOT/Tests/picker53140-source-test.py" "$ROOT"
python3 "$ROOT/Tests/picker53141-source-test.py" "$ROOT"
python3 "$ROOT/Tests/picker53142-source-test.py" "$ROOT"
python3 "$ROOT/Tests/gif53143-source-test.py" "$ROOT"
python3 "$ROOT/Tests/gif-search53144-source-test.py" "$ROOT"

python3 "$ROOT/Tests/chat-management53119-schema-test.py" "$ROOT/Schema/api.json" "$ROOT/App/TGChatManagementWire53119.h" "$ROOT/App/TGLocalCache.m"

echo "Portable regression tests"

HOST_SDK="$(xcrun --sdk macosx --show-sdk-path)"
HOST_CC="$(xcrun --sdk macosx --find clang)"

test -d "$HOST_SDK" || fail "macOS SDK missing"
test -x "$HOST_CC" || fail "Host compiler missing"

echo "Host SDK: $HOST_SDK"
"$HOST_CC" -isysroot "$HOST_SDK" -std=c99 -Wall -Wextra -I"$ROOT/App" "$ROOT/Tests/picker53140-test.c" -lm -o "$BUILD/picker53140-test"
"$BUILD/picker53140-test"
"$HOST_CC" -isysroot "$HOST_SDK" -std=c99 -Wall -Wextra -I"$ROOT/App" -I"$ROOT/Core/TL" "$ROOT/Tests/picker53141-test.c" "$ROOT/Core/TL/tl.c" -lm -o "$BUILD/picker53141-test"
"$BUILD/picker53141-test"
"$HOST_CC" -isysroot "$HOST_SDK" -std=c99 -Wall -Wextra -I"$ROOT/App" "$ROOT/Tests/picker53142-test.c" -lm -o "$BUILD/picker53142-test"
"$BUILD/picker53142-test"
"$HOST_CC" -isysroot "$HOST_SDK" -std=c99 -Wall -Wextra -I"$ROOT/App" -I"$ROOT/Core/TL" \
    "$ROOT/Tests/update-recovery53117-test.c" "$ROOT/Core/TL/tl.c" -lsqlite3 -o "$BUILD/update-recovery53117-test"
"$BUILD/update-recovery53117-test"

# Exercise the production Objective-C decoder with every constructor and active flags.
SCHEMA_TEST_APP="$BUILD/Schema225Test.app"
mkdir -p "$SCHEMA_TEST_APP/Contents/MacOS" "$SCHEMA_TEST_APP/Contents/Resources"
cat > "$SCHEMA_TEST_APP/Contents/Info.plist" <<'PLIST225'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleExecutable</key><string>Schema225Test</string><key>CFBundleIdentifier</key><string>org.telegramlegacy.schema225test</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
PLIST225
cp "$BUILD/TLSchema.json" "$SCHEMA_TEST_APP/Contents/Resources/TLSchema.json"
python3 "$ROOT/Tests/schema225-fixtures.py" "$ROOT/Schema/api.json" "$BUILD/schema225-fixtures.json"
"$HOST_CC" -isysroot "$HOST_SDK" -std=c99 -I"$ROOT/Core/TL" -c "$ROOT/Core/TL/tl.c" -o "$BUILD/schema225-tl.o"
"$HOST_CC" -isysroot "$HOST_SDK" -fobjc-arc -fblocks -I"$ROOT/App" -I"$ROOT/Core/TL" \
    "$ROOT/Tests/schema225-decoder-test.m" "$ROOT/App/TGSchemaDecoder.m" "$BUILD/schema225-tl.o" \
    -framework Foundation -o "$SCHEMA_TEST_APP/Contents/MacOS/Schema225Test"
"$SCHEMA_TEST_APP/Contents/MacOS/Schema225Test" "$BUILD/schema225-fixtures.json"

"$HOST_CC" -isysroot "$HOST_SDK" -std=c99 -Wall -Wextra "$ROOT/Tests/login531103-code-test.c" -o "$BUILD/login531103-code-test"
"$HOST_CC" -isysroot "$HOST_SDK" -std=c99 -Wall -Wextra "$ROOT/Tests/login531105-layout-test.c" -o "$BUILD/login531105-layout-test"
"$BUILD/login531105-layout-test"
"$BUILD/login531103-code-test"
for TEST in gui53189-wire-test responsiveness53129-test functional53128-test chat-management53119-test media-reference-wire-test upload-limits-test bot-wire-test bot-ux-test advanced-messaging-wire-test context-menu-layout-test organization-wire-test forum-wire-test channel-sync53116-test keyboard-work-test render-cache-test; do
    test -f "$ROOT/Tests/$TEST.c" || fail "Missing regression test: $TEST"
    "$HOST_CC" -isysroot "$HOST_SDK" -std=c99 -Wall -Wextra -I"$ROOT/App" -I"$ROOT/Core/TL" \
        "$ROOT/Tests/$TEST.c" "$ROOT/Core/TL/tl.c" -o "$BUILD/$TEST"
    "$BUILD/$TEST"
done

INCLUDES=(
    -I"$ROOT/App"
    -I"$ROOT/Config"
    -I"$ROOT/Storage"
    -I"$CRYPTO/include"
    -I"$FFMPEG/include"
    -I"$WEBP/include"
    -I"$ROOT/Build"
    -I"$ROOT/Build/RPCRecoveryBuild-1796915228-27447"
    -I"$AUDIO/include"
    -I"$AUDIO/include/opus"
    -I"$AUDIO/include/ogg"
)

while IFS= read -r DIR; do
    INCLUDES+=("-I$DIR")
done < <(find "$ROOT/Core" -type d)

echo "[2/9] Resolving dependencies"
DEPENDENCY_START=$SECONDS

RLOTTIE="$BUILD/rlottie53159"
# Cache wrapper invokes Tools/build-rlottie53159.sh only on a miss.
bash "$ROOT/Tools/rlottie-cache53165.sh" "$ROOT" "$DEV" "$RLOTTIE"
INCLUDES+=("-I$RLOTTIE/src/inc" "-I$RLOTTIE/cmake")

LIBS=(
    "$RLOTTIE/librlottie.a"
    "$AUDIO/lib/libopusfile.a"
    "$AUDIO/lib/libopus.a"
    "$AUDIO/lib/libogg.a"
    "$CRYPTO/lib/libssl.a"
    "$CRYPTO/lib/libcrypto.a"
)

for LIB in libavformat.a libavcodec.a libavutil.a libwebp.a; do
    case "$LIB" in
        libav*) PATH_FOUND="$FFMPEG/lib/$LIB" ;;
        libwebp.a) PATH_FOUND="$WEBP/lib/$LIB" ;;
    esac
    test -f "$PATH_FOUND" || fail "Dependency missing: $PATH_FOUND"

    LIBS+=("$PATH_FOUND")
    echo "$LIB: $PATH_FOUND"
done

test -f "$WEBP/lib/libsharpyuv.a" || fail "SharpYUV missing"
LIBS+=("$WEBP/lib/libsharpyuv.a")

for HEADER in libavformat/avformat.h libavcodec/avcodec.h \
              libavutil/error.h webp/decode.h; do

    case "$HEADER" in
        libav*) HEADER_PATH="$FFMPEG/include/$HEADER" ;;
        webp/*) HEADER_PATH="$WEBP/include/$HEADER" ;;
    esac

    test -f "$HEADER_PATH" || fail "Header missing: $HEADER"

    INCLUDES+=("-I${HEADER_PATH%/$HEADER}")
done

for HEADER in $(grep -RhE '^#(import|include) "[A-Za-z0-9_]+_generated\.h"' \
    App Core Storage |
    sed -E 's/.*"([^"]+)".*/\1/' | sort -u); do

    HEADER_PATH="$(find "$ROOT/App" "$ROOT/Core" \
        "$ROOT/Config" "$ROOT/Build" \
        -type f -name "$HEADER" \
        ! -ipath '*backup*' \
        -print -quit)"

    test -n "$HEADER_PATH" || fail "Generated header missing: $HEADER"
    INCLUDES+=("-I$(dirname "$HEADER_PATH")")
done

for LIB in "${LIBS[@]}"; do
    test -f "$LIB" || fail "Missing library: $LIB"
    lipo -verify_arch armv7s "$LIB" ||
        fail "Wrong library architecture: $LIB"
done

echo "Dependency phase: $((SECONDS-DEPENDENCY_START))s"
echo "[3/9] Compiling Objective-C and C"
COMPILE_START=$SECONDS

FLAGS=(
    -arch armv7s
    -isysroot "$SDK"
    -miphoneos-version-min=8.0
    -O2
    -fblocks
    -Wno-deprecated-declarations
)

OBJECTS=()
PIDS=()
JOBS="${TG_BUILD_JOBS:-4}"
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] && (( JOBS <= 12 )) || fail "TG_BUILD_JOBS must be 1..12"
echo "Parallel compile: $JOBS jobs"
wait_batch() {
    local pid failed=0
    for pid in ${PIDS[@]+"${PIDS[@]}"}; do
        if ! wait "$pid"; then failed=1; fi
    done
    PIDS=()
    (( failed == 0 )) || fail "Compilation failed; no link or install performed"
}

while IFS= read -r SRC; do

    REL="${SRC#$ROOT/}"
    OBJ="$BUILD/objects/${REL//\//_}.o"

    echo "CC $REL"

    (
    case "$SRC" in
        *.m)
            "$CC" "${FLAGS[@]}" \
                "${INCLUDES[@]}" \
                -fobjc-arc \
                -c "$SRC" -o "$OBJ"
            ;;
        *.c)
            "$CC" "${FLAGS[@]}" \
                "${INCLUDES[@]}" \
                -std=c99 \
                -c "$SRC" -o "$OBJ"
            ;;
        *) exit 2 ;;
    esac
    ) &
    PIDS+=("$!")
    OBJECTS+=("$OBJ")
    if (( ${#PIDS[@]} >= JOBS )); then wait_batch; fi

done < <(
    cat <<EOF
$ROOT/App/TGActiveSessionsController.m
$ROOT/App/TGAdvancedMessage.m
$ROOT/App/TGAppDelegate.m
$ROOT/App/TGAppearance.m
$ROOT/App/TGAudio.m
$ROOT/App/TGAvatarRenderer.m
$ROOT/App/TGBlockedController.m
$ROOT/App/TGBotService.m
$ROOT/App/TGAdvancedMessaging.m
$ROOT/App/TGChatAvatarService.m
$ROOT/App/TGChatCell.m
$ROOT/App/TGChatsController.m
$ROOT/App/TGChatManagement53119.m
$ROOT/App/TGContextMenu.m
$ROOT/App/TGOrganization.m
$ROOT/App/TGManagement53126.m
$ROOT/App/TGPoll53127.m
$ROOT/App/TGForum.m
$ROOT/App/TGConversationController.m
$ROOT/App/TGDCHandshake.c
$ROOT/App/TGDCProtocol.c
$ROOT/App/TGDialogsService.m
$ROOT/App/TGDocument.m
$ROOT/App/TG86CDNWire.c
$ROOT/App/TGForward.m
$ROOT/App/TGHistoryService.m
$ROOT/App/TGInputPeer.m
$ROOT/App/TGLifecycle.m
$ROOT/App/TGLocalCache.m
$ROOT/App/TGLoginController.m
$ROOT/App/TGLoginSRP.c
$ROOT/App/TGMediaDC.m
$ROOT/App/TGMessageCell.m
$ROOT/App/TGNetworkQueue.m
$ROOT/App/TGPeerProfile.m
$ROOT/App/TGPhotoService.m
$ROOT/App/TGPhotoViewer.m
$ROOT/App/TGPhotoWire.c
$ROOT/App/TGPrivacyController.m
$ROOT/App/TGProfileController.m
$ROOT/App/TG80MediaCache.m
$ROOT/App/TG83MediaDisk.m
$ROOT/App/TG84Emoji.m
$ROOT/App/TG81Form.m
$ROOT/App/TG82Icon.m
$ROOT/App/TG82ChatPhoto.m
$ROOT/App/TGProfileEditController.m
$ROOT/App/TGProfileService.m
$ROOT/App/TGReadState.m
$ROOT/App/TGSchemaDecoder.m
$ROOT/App/TGSendService.m
$ROOT/App/TGSharedConnection.m
$ROOT/App/TGStickerPanel.m
$ROOT/App/TGPickerGIF53141.m
$ROOT/App/TGAnimatedSticker53145.m
$ROOT/App/TGStorageController.m
$ROOT/App/TGUpdateService.m
$ROOT/App/TGUploadManager.m
$ROOT/App/TGVideo.m
$ROOT/App/TGVoiceEncoder.m
$ROOT/App/main.m
$ROOT/Core/Crypto/client_dh.c
$ROOT/Core/Crypto/dh.c
$ROOT/Core/Crypto/pq.c
$ROOT/Core/Crypto/rsa_pad.c
$ROOT/Core/MTProto/encrypted.c
$ROOT/Core/MTProto/plain.c
$ROOT/Core/RPC/api_methods.c
$ROOT/Core/RPC/auth_api.c
$ROOT/Core/RPC/media_api.c
$ROOT/Core/RPC/profile_api.c
$ROOT/Core/RPC/rpc_auth.c
$ROOT/Core/TL/tl.c
$ROOT/Core/Transport/tcp.c
$ROOT/Storage/auth_store.c
$ROOT/Storage/login_load.c
$ROOT/Storage/login_store.c
EOF
)


wait_batch
echo "Compile phase: $((SECONDS-COMPILE_START))s"

echo "Checking compiled RPC objects..."

test -f "$BUILD/objects/Core_RPC_rpc_auth.c.o" ||
    fail "Current RPC object missing"

test ! -e "$BUILD/objects/Core_RPC_rpc.c.o" ||
    fail "Legacy RPC object unexpectedly compiled"

echo "RPC object selection: PASS"

echo "[4/9] Preparing application bundle"

cp -Rp "$OLDAPP" "$APP"
# Include upstream third-party notices in the signed application bundle.
RLOTTIE_NOTICES="$APP/ThirdPartyLicenses/RLottie"
mkdir -p "$RLOTTIE_NOTICES"
for NOTICE in "$RLOTTIE/src"/LICENSE* "$RLOTTIE/src"/COPYING*; do
    if [ -f "$NOTICE" ]; then cp "$NOTICE" "$RLOTTIE_NOTICES/"; fi
done
if [ -d "$RLOTTIE/src/licenses" ]; then cp -R "$RLOTTIE/src/licenses" "$RLOTTIE_NOTICES/"; fi
test -n "$(find "$RLOTTIE_NOTICES" -type f -print -quit)" || fail "RLottie license notices missing"
rm -f "$APP/TLSchema.json"
cp "$BUILD/TLSchema.json" "$APP/TLSchema.json"
python3 "$ROOT/Tools/schema-layer225.py" verify "$ROOT/Schema/api.json" "$APP/TLSchema.json"

PLIST="$APP/Info.plist"

/usr/libexec/PlistBuddy \
    -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"

/usr/libexec/PlistBuddy \
    -c "Set :CFBundleVersion $BUILD_NUMBER" "$PLIST"

test "$(/usr/libexec/PlistBuddy \
    -c 'Print CFBundleIdentifier' "$PLIST")" = \
    "com.telegramlegacy" || fail "Bundle identifier mismatch"

/usr/libexec/PlistBuddy -c 'Delete :NSLocationWhenInUseUsageDescription' "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c 'Add :NSLocationWhenInUseUsageDescription string Find nearby Telegram chats only when you request a search.' "$PLIST"

python3 - "$PLIST" <<'TG100_BACKGROUND_PLIST'
import plistlib, sys
path = sys.argv[1]
with open(path, "rb") as f: p = plistlib.load(f)
modes = p.get("UIBackgroundModes", [])
if not isinstance(modes, list): raise SystemExit("Invalid UIBackgroundModes")
if "fetch" not in modes: modes.append("fetch")
p["UIBackgroundModes"] = modes
with open(path, "wb") as f: plistlib.dump(p, f)
TG100_BACKGROUND_PLIST

echo "[5/9] Linking with classic ld64"

FRAMEWORKS=()

for FW in UIKit Foundation Security CoreFoundation \
    CoreGraphics QuartzCore ImageIO AVFoundation \
    AVKit CoreMedia MediaPlayer AudioToolbox \
    AssetsLibrary CoreImage CoreVideo MobileCoreServices \
    CoreText SystemConfiguration Accelerate VideoToolbox CoreLocation; do

    FRAMEWORKS+=(-framework "$FW")
done

"$CC" "${FLAGS[@]}" \
    -fuse-ld="$LD" \
    "${OBJECTS[@]}" \
    "${LIBS[@]}" \
    "${FRAMEWORKS[@]}" \
    -lobjc -lsqlite3 -lz -lm -lc++ \
    -o "$APP/TelegramLegacy"

if otool -hv "$APP/TelegramLegacy" | grep -qw PIE; then
    echo "Mach-O PIE: PASS"
else
    echo "WARNING: Mach-O PIE absent; use PIC-compatible FFmpeg via TG_FFMPEG" >&2
    if [ "${TG_REQUIRE_PIE:-0}" = 1 ]; then fail "PIE required; no deployment performed"; fi
fi

echo "[6/9] Signing and verification"

"$LDID" -S"$ROOT/Config/keychain-entitlements.plist" \
    "$APP/TelegramLegacy"

lipo -verify_arch armv7s "$APP/TelegramLegacy"

file "$APP/TelegramLegacy"
otool -L "$APP/TelegramLegacy"

plutil -lint "$PLIST"

(cd "$APP" && shasum -a 256 TelegramLegacy Info.plist TLSchema.json) > "$BUILD/telegramlegacy-build.sha256"
echo "BUILD AND SIGN: PASS"
if [ "$MODE" = --build-only ]; then echo "Build: $APP"; exit 0; fi
fi

echo "[7/9] Connecting to iPad"

SSH=(
    ssh
    -o HostKeyAlgorithms=+ssh-rsa
    -o PubkeyAcceptedAlgorithms=+ssh-rsa
    -p "${SSH_PORT:-22}"
    -o ConnectTimeout=10
)

SOCKET="/tmp/tg-build-$$.sock"

"${SSH[@]}" -M -S "$SOCKET" \
    -o ControlPersist=120 \
    -fnN "$TARGET"

STAGE=""
STAGE_CLEAN=0
REMOTE_LOCK=0
cleanup() {
    if [ "$STAGE_CLEAN" = 1 ] && [ -n "$STAGE" ]; then
        "${SSH[@]}" -n -S "$SOCKET" "$TARGET" "rm -rf '$STAGE'" >/dev/null 2>&1 || true
    fi
    if [ "$REMOTE_LOCK" = 1 ]; then
        "${SSH[@]}" -n -S "$SOCKET" "$TARGET" "rmdir /Applications/.TelegramLegacy-install-lock" >/dev/null 2>&1 || true
    fi
    "${SSH[@]}" -S "$SOCKET" -O exit \
        "$TARGET" >/dev/null 2>&1 || true
}

trap cleanup EXIT

REMOTE_SSH=("${SSH[@]}" -S "$SOCKET" "$TARGET")
REMOTE_CMD=("${SSH[@]}" -n -S "$SOCKET" "$TARGET")

"${REMOTE_CMD[@]}" \
    'test "$(id -u)" = 0 && test -d /Applications/TelegramLegacy.app'

echo "[8/9] Uploading staged bundle"

STAGE="/Applications/.TelegramLegacy-stage-$STAMP"
BACKUP="/Applications/.TelegramLegacy-backup-$STAMP"

# Preserve the active bundle and every backup until the replacement is verified.
"${REMOTE_CMD[@]}" "mkdir /Applications/.TelegramLegacy-install-lock" || fail "Another install is active (or stale lock); check the iPad before removal."
REMOTE_LOCK=1
NEEDED_KIB="$(du -sk "$APP" | awk '{print $1}')"
AVAILABLE_KIB="$("${REMOTE_CMD[@]}" "df -kP /Applications" | awk 'END {print $4}')"
[[ "$AVAILABLE_KIB" =~ ^[0-9]+$ && "$NEEDED_KIB" =~ ^[0-9]+$ ]] || fail "Cannot verify available iPad storage"
echo "Storage preflight: available ${AVAILABLE_KIB} KiB, bundle ${NEEDED_KIB} KiB"
(( AVAILABLE_KIB >= NEEDED_KIB + 4096 )) || fail "Not enough free space for staged bundle; active app retained."
"${REMOTE_CMD[@]}" "mkdir '$STAGE'"
STAGE_CLEAN=1

TRANSFER_START=$SECONDS
COPYFILE_DISABLE=1 /usr/bin/tar --format ustar --no-xattrs --no-acls --no-fflags -C "$APP" -cf - . |
    "${REMOTE_SSH[@]}" "tar -xf - -C '$STAGE'"

echo "Upload phase: $((SECONDS-TRANSFER_START))s"
VERIFY_START=$SECONDS
LOCAL_HASH="$(shasum -a 256 "$APP/TelegramLegacy" | awk '{print $1}')"

echo "Local executable SHA256: $LOCAL_HASH"

# Prefer native SHA-256 on the iPad; don't download the executable twice.
# If the old jailbreak has no SHA utility, preserve the original verification.
REMOTE_HASH="$("${REMOTE_CMD[@]}" "if command -v sha256sum >/dev/null 2>&1; then sha256sum '$STAGE/TelegramLegacy'; elif command -v shasum >/dev/null 2>&1; then shasum -a 256 '$STAGE/TelegramLegacy'; elif command -v openssl >/dev/null 2>&1; then openssl dgst -sha256 '$STAGE/TelegramLegacy'; fi" | awk '{for(i=1;i<=NF;i++) if(length($i)==64 && $i ~ /^[0-9a-fA-F]+$/) {print tolower($i); exit}}' || true)"
if [[ ! "$REMOTE_HASH" =~ ^[0-9a-f]{64}$ ]]; then
    echo "iPad SHA-256 tool unavailable; verified stream fallback"
    REMOTE_HASH="$("${REMOTE_CMD[@]}" "cat '$STAGE/TelegramLegacy'" | shasum -a 256 | awk '{print $1}')"
else
    echo "iPad native SHA-256 verification"
fi

test "$LOCAL_HASH" = "$REMOTE_HASH" ||
    fail "Transferred executable checksum mismatch"

echo "Remote checksum: PASS ($((SECONDS-VERIFY_START))s)"

echo "[9/9] Installing TelegramLegacy only"
# Preserve stage on any uncertain swap/rollback.
STAGE_CLEAN=0

"${REMOTE_SSH[@]}" /bin/sh -s -- \
    "$STAGE" "$DEST" "$BACKUP" <<'REMOTE'
set -eu

stage="$1"
dest="$2"
backup="$3"

test -x "$stage/TelegramLegacy"
test -f "$stage/Info.plist"
test -d "$dest"
test ! -e "$backup"

chown -R root:wheel "$stage"

killall TelegramLegacy 2>/dev/null || true

mv "$dest" "$backup"

if ! mv "$stage" "$dest"; then
    mv "$backup" "$dest"
    echo "INSTALL FAILED: ROLLBACK COMPLETE"
    exit 1
fi

if ! test -x "$dest/TelegramLegacy"; then
    mv "$dest" "$stage"
    mv "$backup" "$dest"
    echo "VERIFICATION FAILED: ROLLBACK COMPLETE"
    exit 1
fi

echo "TelegramLegacy bundle replaced."
echo "Previous bundle: $backup"
REMOTE

# Confirm the active installed executable, not only the staged upload.
INSTALLED_HASH="$("${REMOTE_CMD[@]}" "cat '$DEST/TelegramLegacy'" | shasum -a 256 | awk '{print $1}')"
test "$LOCAL_HASH" = "$INSTALLED_HASH" || fail "Installed executable verification failed; remote backup retained at $BACKUP"
echo "INSTALLED BINARY SHA256: PASS ($INSTALLED_HASH)"
# Only after verified installation, retain the newly created rollback bundle.
if [ "${TG_KEEP_ALL_BACKUPS:-0}" != 1 ]; then
    "${REMOTE_SSH[@]}" /bin/sh -s -- "$BACKUP" <<'RETENTION' || echo "WARNING: backup retention incomplete"
set -eu
keep="$1"
test -x /Applications/TelegramLegacy.app/TelegramLegacy
test -x "$keep/TelegramLegacy"
for dir in /Applications/.TelegramLegacy-backup-*; do
    [ -d "$dir" ] && [ ! -L "$dir" ] || continue
    [ "$dir" = "$keep" ] && continue
    case "${dir##*/}" in .TelegramLegacy-backup-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]-[0-9]*) rm -rf "$dir";; esac
done
RETENTION
fi

echo ""
echo "========================================"
echo "TelegramLegacy v$VERSION INSTALLED"
echo "Build: $APP"
echo "Device: $HOST"
echo "Remote backup: $BACKUP"
echo "========================================"
echo "Open Telegram Legacy manually to verify launch."
