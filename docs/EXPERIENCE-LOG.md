# iPad 4 iOS 8.4.1: build and deployment experience log

This is the reproducibility record for preparing this workspace and getting the two sample apps onto the jailbroken iPad. It records successful paths and failed experiments so a future session can start from the working state rather than rediscovering the same compatibility issue.

## Target and host

- Device identified over SSH as `iPad3,5`, the iPad 4 cellular model.
- OS: iOS 8.4.1; app CPU target: 32-bit `armv7s`.
- Host: Apple Silicon M1 Pro Mac; Xcode 27.2 remains selected. We did not downgrade Xcode.
- Existing Homebrew and Apple Command Line Tools were present.
- Jailbreak is rootful and OpenSSH is installed. AppSync Unified 116.2 was present for installing unsigned jailbreak builds.
- The iPad's network address changes. Seen so far: `172.20.10.3` (Mac hotspot `172.20.10.2`), then `10.75.87.90` on another network, and `172.20.10.3` again on 2026-12-08. Treat every address as temporary and update `IPAD=` in the deploy script (see Calculator 2.1).

## What was set up

- Theos and an iOS 8.4.1 SDK are stored in `.theos/`. The SDK came from `EthanRDoesMC/sdks` and is described there as based on the 14.4 SDK; the repository warns it may have issues outside macOS.
- A standalone Apple classic `ld64` 957.1 and TAPI 1600.0.11.8 runtime were built from `tpoechtrager/cctools-port` and copied to `.theos/toolchain/ld64-classic/`.
- `libzstd.1.dylib` was copied alongside TAPI. `otool -L` still reports TAPI's zstd load path as `/opt/homebrew/opt/zstd/lib/libzstd.1.dylib`; an attempt to rewrite it to `@loader_path/libzstd.1.dylib` with `install_name_tool` failed with macOS `Operation not permitted`. The linker worked in the existing Homebrew environment, but portability to a Mac without that Homebrew zstd path is not yet verified. If making the kit portable, resolve/rewrite this dependency and rebuild a sample before removing Homebrew packages.
- The two project Makefiles choose that linker automatically and set its TAPI library path. Keep Xcode 27 selected; do not silently switch back to `ld_prime` for these legacy ARM builds.
- Projects are under `projects/`; deployment artifacts and the IP-restricted transfer server are under `deploy/` and `tools/`.

## Failure investigation and findings

1. Initial Hello iOS 8 and Calculator packages installed, but each app closed immediately when launched on the iPad.
2. The app executables were built by Xcode 27's `ld_prime`. On-device process checks reported `Illegal instruction`.
3. Inspecting the Mach-O binaries with `otool` showed modern linker sections such as `__picsymbolstub5` and `__nl_symbol_ptr`. These outputs were not compatible with the iOS 8.4.1 device's old dyld/runtime combination.
4. We tested LLVM `lld`; it did not support the required `-arch armv7` target in this setup, so it was not used.
5. We kept the current Xcode and built Apple's older classic `ld64` instead. Its output had the older `__stub_helper` and lazy symbol pointer sections expected by the device. Rebuilding both apps with it resolved the immediate process crash in direct launch checks.
6. `uiopen hello-ios8://launch` and `uiopen calculator-ios8://launch` returned success. Process checks showed the executables remained alive for at least three seconds. This verifies launch registration and process survival during the check, but is not a visual/UI review of the screen.
7. `curl`, `wget`, `python`, `python2`, `fetch`, `nc`, and `busybox` were not available on the iPad's shell PATH. Therefore the device-side `deploy/install.sh` download flow could not be used as written. Filza IPA installation or pushing `.deb` over SSH are the supported paths with this device state.

The linker failure mode matches Theos' guidance for 32-bit deployment with newer Xcode linkers: [Theos 32-bit deployment](https://theos.dev/docs/32-bit-deployment).

## Rebuild commands

Run from the workspace root on the Mac:

```sh
THEOS="$PWD/.theos" make -C projects/hello-ios8 clean package
THEOS="$PWD/.theos" make -C projects/calculator-ios8 clean package
```

The Makefiles set `ARCHS := armv7s`, target SDK 8.4.1, minimum iOS 8.0, and select `.theos/toolchain/ld64-classic/ld`. Do not remove that linker override unless a replacement is verified on the iPad.

Current package artifacts:

- `projects/hello-ios8/packages/com.example.hello-ios8_1.1-1+debug_iphoneos-arm.deb`
- `projects/calculator-ios8/packages/com.example.calculator-ios8_1.9_iphoneos-arm.deb` (iPad layout and optimized rapid-input responsiveness)

Calculator 1.9 has three mode layouts (Simple/Mid/Pro), precedence-aware expression evaluation, parentheses, trigonometric and inverse-trigonometric functions with DEG/RAD toggle, logarithms, powers, factorial, constants, memory keys, backspace, repeated-equals behavior, scientific-notation parsing for large results, iPad orientation-aware layout, and tap-only key activation. It is built as an optimized final package (`-Os`). The calculator is UIKit-only and adds no third-party runtime dependency.

### Screenshot review fixes (1.4–1.5)

- The user screenshots showed black status-bar text on a near-black app background, a full-screen-width grid with very wide rectangular keys, and inconsistent spacing/margins when rotating. Status bar style is now light; supported orientations are explicit in `Info.plist` and the controller opts into rotation. The view uses iOS 8 top/bottom layout guides, a centered 600-point max-width panel, circular buttons sized from available width/height, and vertically centered rows when there is free space.
- The user also reported `3492837 × 8` returning `Error` on repeated `=` and requested larger numbers. `=` now repeats the last binary operation, the parser accepts exponent notation generated for large results, and entry accepts up to 24 characters. Arithmetic uses `double`, so values beyond roughly 15–16 significant decimal digits are represented approximately; scientific notation avoids overflow of the display string but the numeric range remains finite.
- New screenshots showed that Pro mode's landscape layout had excessive horizontal spacing between small circular keys. Pro now uses six columns and fewer rows, with the keypad width and height derived together from the available key diameter; rows are centered when space permits. `UIDeviceFamily` is iPad-only (family 2).
- Version 1.5 briefly ran key actions on `UIControlEventTouchDown` and scaled buttons while pressed. The user reported that swiping across keys triggered unwanted input and the keys appeared to move. Version 1.6 activates a key only on `UIControlEventTouchUpInside`, only if the touch began on that same key; drag-exit, drag-enter, outside release, and cancellation only update highlight opacity. The press feedback does not change the button frame or transform. This intentional tap needs finger release to commit, while the highlight reacts immediately on touch-down.
- The user still observed delayed rapid taps and confirmed 1.6 retained scrolling. The keypad was hosted in a `UIScrollView`, whose `delaysContentTouches` defaults to `YES`; UIKit waits to distinguish taps from scroll gestures. Since this iPad keypad fits both orientations, 1.7 replaces the scroll view with a plain `UIView`. Buttons still activate only on touch-up-inside after touch-down on that same button, so dragging across keys does not enter digits. This removes the scroll view's arbitration delay without making a drag act as a tap.
- Source review: Apple's [`UIScrollView.delaysContentTouches`](https://developer.apple.com/documentation/uikit/uiscrollview/delayscontenttouches?language=objc) reference documents that the default is `YES` and that it delays touch-down while deciding whether the user intends to scroll; setting it to `NO` immediately forwards the touch. We removed the unnecessary scroll view entirely instead of keeping that gesture recognizer path. A Stack Overflow report independently describes `UIScrollView` delaying child-button touches for the same tap-versus-scroll decision: [UIButton highlight delay in UIScrollView](https://stackoverflow.com/questions/4854984/UIButton-not-showing-highlight-when-selector-action-is-to-push-a-new-uiviewcontr).
- The user then reported that displayed digits still lagged under rapid tapping. In 1.7, touch feedback changed each button's `alpha` through UIView animations lasting 80 ms on press and 140 ms on release. Apple documents that UIView animations temporarily disable interaction for the animated views unless `UIViewAnimationOptionAllowUserInteraction` is specified. Since the animation is cosmetic, 1.8 removes both animations and updates alpha directly. This leaves UIButton tracking available for the next tap immediately; the display and arithmetic remain synchronous on the main thread.
- The 1.7 and 1.8 build commands still used Theos' default debug schema, which compiles with `-O0`. Calculator 1.9 sets `FINALPACKAGE = 1` in its Makefile so a normal package build uses release optimization (`-Os`) and strips debug-only overhead. This is relevant for the iPad 4's A6-class CPU, even though the calculator's per-key arithmetic itself is small.
- Source: [Apple UIView interaction behavior during animations](https://developer.apple.com/documentation/uikit/uiview/isuserinteractionenabled?language=objc).
- Measurement limit: the app's arithmetic runs synchronously on the UI event thread and is only parser/math plus label updates; no network or background work runs per key. We have not measured physical touch-to-pixel latency on the iPad because the latest build has not been installed and the current SSH password is unavailable. Apple's [UI responsiveness guide](https://developer.apple.com/documentation/xcode/understanding-user-interface-responsiveness?changes=_8) separates event delivery, main-thread work, render-server work, and display refresh; code-side handler timing alone cannot claim a 1 ms screen response. A device-side Instruments trace or high-frame-rate camera comparison is needed to quantify touch-to-photon latency.

### Calculator 1.9 build notes

- `make clean package` could not remove the pre-existing Theos output tree (`Operation not permitted` on `.theos/obj`). To leave that tree intact, the successful build used a scratch output directory:

  ```sh
  mkdir -p /tmp/ipad-calculator-build /tmp/ipad-calculator-packages
  make -C projects/calculator-ios8 package \
    THEOS="$PWD/.theos" \
    _THEOS_LOCAL_DATA_DIR=/tmp/ipad-calculator-build \
    THEOS_BUILD_DIR=/tmp/ipad-calculator-build \
    THEOS_PACKAGE_DIR=/tmp/ipad-calculator-packages
  ```

- The first compile linked, then classic ld reported missing `CGAffineTransformIdentity`, `CGAffineTransformMakeScale`, `CGRectGetMaxY`, and `CGRectZero`. Explicitly linking `CoreGraphics` and `QuartzCore` in `Calculator_FRAMEWORKS` fixed this.
- The architecture-specific app directory contains the executable and debug symbols, but not the final `Info.plist`. For an IPA, package the staged `obj/debug/Calculator.app` directory (or create `Payload/Calculator.app` with its `Calculator` executable and `Info.plist`); do not package `obj/debug/armv7s/Calculator.app` directly. Exclude `Calculator.dSYM` from the IPA.
- The 1.9 app and `.deb` build completed for `armv7s`; the IPA is version 1.9/build 10. The source contains no `UIScrollView` or animated key alpha changes, and the app uses `-Os`. A visual/performance check and installation on the iPad are still pending because the current root SSH password is unknown. The LAN server is running, so Filza can fetch the new IPA using the URL below.

Current Filza artifacts:

- `deploy/hello-ios8.ipa`
- `deploy/calculator-ios8.ipa` (version 1.9)
- `deploy/app.tar` contains both app bundles.

`deploy/app.ipa` is a compatibility copy of the Hello IPA; prefer the clearly named individual IPAs.

## Install over SSH

Use the iPad's current IP. The older iOS OpenSSH server needs legacy SSH algorithm negotiation enabled with recent macOS OpenSSH clients:

```sh
SSH_LEGACY='-o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -o KexAlgorithms=+diffie-hellman-group1-sha1,diffie-hellman-group14-sha1 -o Ciphers=+aes128-cbc'
scp $SSH_LEGACY path/to/package.deb root@IPAD_IP:/tmp/app.deb
ssh $SSH_LEGACY root@IPAD_IP 'dpkg -i /tmp/app.deb && su mobile -c "/usr/bin/uicache"'
```

If shell word splitting is disabled or the client rejects the variable form, pass each `-o` option directly to `ssh`/`scp`. Verify package status with `dpkg -s com.example.hello-ios8` and `dpkg -s com.example.calculator-ios8`; verify UI launch with `uiopen hello-ios8://launch` and `uiopen calculator-ios8://launch`.

### Credentials and SSH troubleshooting

- `alpine` was tried as the initial root password. The device then prompted the user to set a new password, and the user confirmed doing so. The new password was not provided to the Mac/session and must not be guessed or written into this repository.
- A later SSH attempt to `172.20.10.3` returned `Permission denied` for public key/password/keyboard-interactive. That means the saved prior successful install is documented, but the current root credential is not known to this workspace. Once the user supplies/sets a known credential or configures a key, rerun package status checks.
- An earlier `denied` response occurred before the user tried `alpine`; after that they confirmed the password-change prompt. If SSH reports authentication failure, distinguish it from connectivity: a timeout/refusal is network/sshd; `Permission denied` is authentication.
- Update (2026-12-08): the `alpine` password was accepted again by the iPad in the Dec 2026 sessions, so the password-change prompt mentioned above did not stick, or the device was reset. Still try it only when the user says so; if it fails, treat it as an authentication problem, not a network one.
- For app launch failures, capture the actual process exit/status and inspect the executable architecture/load commands (`file`, `otool -l`, `otool -L`) before changing app code. In this session the linker format, rather than UIKit code, explained both crashes.

## Filza over the Mac hotspot

### Filza IPA install reports “LaunchServicesError error 0”

- This is a generic LaunchServices installation failure, not a calculator arithmetic or layout error. On jailbroken devices it can occur when the unsigned IPA's code signature is rejected because AppSync Unified is absent or not injected into `installd`; AppSync's upstream issue tracker documents an iOS 8.4.1 32-bit signature-validation failure with the same installer path. This is a likely cause, not a diagnosis without the device's `installd` log.
- Workaround for this rootful jailbreak build: install the Theos `.deb` package through Filza/dpkg instead of installing the IPA. The package installs the app bundle directly and refreshes the icon cache in its post-install script, avoiding LaunchServices IPA verification.
- To serve the current package, `deploy/calculator-ios8.deb` is allowlisted by `tools/serve_ipad.py`; start the IP-restricted server on port 8766 and open `http://MAC_IP:8766/calculator-ios8.deb` in Filza. Current session server: Mac `172.20.10.2`, iPad allowlist `172.20.10.3`.

The server only allows requests from the configured iPad IP and only serves an allowlist of deployment files. Start it in a persistent Mac terminal:

```sh
python3 tools/serve_ipad.py --bind MAC_IP --ipad-ip IPAD_IP
```

For the last known hotspot addresses:

```sh
python3 tools/serve_ipad.py --bind 172.20.10.2 --ipad-ip 172.20.10.3
```

On the iPad, open one of these in Filza:

```text
http://172.20.10.2:8765/hello-ios8.ipa
http://172.20.10.2:8765/calculator-ios8.ipa
```

The server is plain HTTP on the local network, not an internet-facing service. The IP allowlist is a convenience restriction, not encryption. Restart it with new addresses after hotspot changes; stop it with Ctrl-C. The latest session observed it listening on `172.20.10.2:8765`.

## Verified state and remaining confirmation

- Hello 1.1 and Calculator 1.2 packages were installed in the earlier successful SSH session; both package statuses were `install ok installed` then. Calculator 1.9 is newly built, not yet installed.
- Their new classic-linker executables survived direct-startup checks; LaunchServices accepted both URL schemes.
- The latest session could not re-query the device because root SSH authentication failed after the password had been changed. The generated IPAs and package files remain in this workspace.
- The user has not yet reported a visual confirmation of both screens after the corrected builds. Ask for visual feedback only if a UI-specific adjustment is needed; do not repeat the linker investigation.

## Calculator 2.0: the 0.5 s lag was a stale duplicate install (Dec 2026)

- Symptom: rapid taps felt ~0.5 s late even after the 1.8/1.9 fixes. Cause: an older IPA install (v1.7, built `-O0`, with alpha animations) lived at `/var/mobile/Containers/Bundle/Application/<UUID>/Calculator.app` and shadowed the newer `.deb` copy in `/Applications/Calculator.app`, so none of the later fixes ever ran. The UI looked identical, which hid it.
- Rule: the IPA (Filza) and `.deb` (dpkg) paths install into different places with the same bundle id. Use only one. After any install, check which copy runs: `ls -l /Applications/Calculator.app/Calculator` and `find /var/mobile/Containers/Bundle -name '*.app' | grep -i calc`. Remove a stale container copy with `rm -rf` on its UUID folder, then `su mobile -c /usr/bin/uicache`.
- Measured on the iPad with the in-app latency HUD (v2.0, 228 taps): handler 0.2 ms, event delivery 1.2 ms, event to next display-link frame avg 13.6 ms (max 21.4 ms), finger contact ~82 ms. The app side is fast; the remaining perceived delay is the finger staying down because keys fire on touch-up.
- 2.0 changes: pre-rendered circle background images with UIButton highlight (no `cornerRadius`/`masksToBounds`/`alpha` offscreen passes), per-button `TouchUpInside` only (the single `activePressButton` dropped taps with two fingers), cached display fonts instead of `adjustsFontSizeToFitWidth`, no `%.10g` formatting while typing digits. Also fixed: "0." / "1.50" were shown without the dot/zeros, the Simple-mode backspace key did nothing, digits after "Error" appended to the word.
- Optional build flag: `CALC_FLAGS="-DFIRE_ON_DOWN=1"` fires keys on touch-down (about 80 ms faster, but a swipe that starts on a key enters it). Flag changes need `touch main.m` so Theos recompiles.
- The SSH options must be written inline for zsh (`$SSH_OPTS` is not word-split); `uicache` already runs from the package postinst.

## Calculator 2.1 (Dec 2026): CalcCore, landscape fix, Expression and Programmer modes

Source for this version: `main.m`, `CalcCore.h`, `tests/test_core.c`, `Makefile` (`PACKAGE_VERSION = 2.1`), `Info.plist` (2.1 / build 12). Modes: Simple, Mid, Pro, Expression, Programmer.

### One-command deploy script (`/tmp/deploy.sh`)

1. Copies `main.m`, `CalcCore.h`, `Makefile`, `Info.plist` from `~/Downloads` into `projects/calculator-ios8`. The picker accepts `name`, `name (1).ext` and `name-1.ext`, and prints each pick as `main.m <- /Users/.../Downloads/main.m`.
2. Checks that `main.m` contains `CalcCore` and the `Makefile` contains `PACKAGE_VERSION = 2.1`.
3. Builds and runs the C core test on the Mac (`cc -O1 -I"$PRJ" tests/test_core.c -lm`).
4. Builds with Theos using scratch directories, so the repo's `.theos/obj` is not touched (this also avoids the `Operation not permitted` clean failure):
   ```sh
   make -C "$PRJ" clean package THEOS="$ROOT/.theos" \
     _THEOS_LOCAL_DATA_DIR=/tmp/ipad-calculator-build \
     THEOS_BUILD_DIR=/tmp/ipad-calculator-build \
     THEOS_PACKAGE_DIR=/tmp/ipad-calculator-packages
   ```
5. `scp` the `.deb` to `/tmp/app.deb`, then on the iPad: `dpkg -i /tmp/app.deb; killall Calculator; su mobile -c /usr/bin/uicache; dpkg -s com.example.calculator-ios8 | grep Version`.

SSH options (all inline, no variable word-splitting, so zsh is fine):

```text
-o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa
-o KexAlgorithms=+diffie-hellman-group1-sha1,diffie-hellman-group14-sha1
-o Ciphers=+aes128-cbc
-o ControlMaster=auto -o ControlPath=/tmp/ipad-ssh-%r@%h -o ControlPersist=120
```

The last line reuses one connection, so the password is typed once per run instead of twice (it is still asked again when the master connection has expired).

Change the target address with:

```sh
sed -i '' 's/^IPAD=.*/IPAD=172.20.10.3/' /tmp/deploy.sh
```

If SSH warns about a changed host key: `ssh-keygen -R <ip>`. `PACKAGE_VERSION` in the `Makefile` must match the `.deb` file name in the script (`..._2.1_iphoneos-arm.deb`).

### Problems found in this session

- **Stale container copy shadowing the new build (again).** The v1.7 IPA copy in `/var/mobile/Containers/Bundle/Application/<UUID>/Calculator.app` was found with `find /var/mobile/Containers/Bundle /var/containers/Bundle /var/mobile/Applications -maxdepth 4 -name '*.app' | grep -i calc`, removed with `rm -rf <UUID folder>`, and the icon cache refreshed with `su mobile -c /usr/bin/uicache`. The deploy script now runs `uicache` after every install. See the Calculator 2.0 section for the full explanation.
- **The `.deb` contains `data.tar.lzma`, not `data.tar.gz`.** Inspect it with `ar p x.deb data.tar.lzma | tar -xOf - ./Applications/Calculator.app/Calculator | strings | grep -c "<marker>"`. Grepping for a unique string from the code is a reliable way to confirm a binary is new, on the Mac build output, inside the `.deb`, and on the iPad's `/Applications/Calculator.app/Calculator`.
- **Same version reinstall.** `Unpacking ... (2.0) over (2.0)` works but hides what was installed. Bump `PACKAGE_VERSION` and `CFBundleVersion` for every build, and use `touch main.m` / `clean package` so Theos does not reuse an old object file.
- **`ps` does not exist on the iPad**, and `killall Calculator` prints `No matching processes` when the app is not running; neither is an error. Launch with `uiopen calculator-ios8://launch`.
- **Deploy script bug:** the file picker split the extension off the name and looked for `Makefile.Makefile`, reporting `Makefile` as missing from Downloads. It now matches the exact name first. The old `LATENCY_HUD` check was removed from the script.

### CalcCore.h (plain C, no UIKit)

- Tested on the Mac with `cc -fsanitize=address,undefined -I.. tests/test_core.c -lm`.
- Precedence, low to high: `or xor` < `and` < `shl shr` < `+ -` < `* / mod nCr nPr gcd lcm root` and implicit multiplication < unary `+ -` < `^` (right-associative) < `! %`.
- `-2^2 = -4`, `2^-1 = 0.5`, `2e` means 2·e, `1e3` is 1000 (an exponent is parsed only when a digit follows `e`).
- Deep parentheses: `CC_MAX_DEPTH = 400`; beyond that the result is `NAN` and the stack does not overflow.
- Earlier test failures: `(e)3` and `3(e)2` failed because implicit multiplication was missing after a closing parenthesis followed by a number. "stack smashing" was a bug in the test's own buffer (`par[400]`), not in the core.

### Layout lessons (iPad 4, 1024×768 pt)

- **Landscape:** pill-shaped keys that stretch across the width (stretchable cached image, no `cornerRadius`), key height fits the free space (cap 112), the display is 72 pt tall, and the mode selector is up to 580 pt wide. Earlier, the digits did not fit and the keys were tiny because the keypad kept the portrait circle logic.
- **Portrait:** keys are anchored to the bottom, with the expression line and display right above them; spare space stays between the mode selector and the display. Panel width up to 680, key diameter up to 132.
- Symbol keys (`÷ × − + ^ ! %`) look small in the system font, so their font is scaled up 1.3×. Key font also depends on key height and title length.
- Switching modes fully resets the calculator state (`resetState`). The DEG/RAD key now works on the second press too (before, the `RAD` title fell through to the unary handler). Mid mode no longer has a duplicate `.` key.
- Per-key work stays cheap: no `cornerRadius`, `masksToBounds`, `alpha` or UIView animations, backgrounds are cached images, and key titles use cached fonts.

### Modes

- **Expression:** keys insert text, a live preview is shown while typing, `=` evaluates; pressing an operator after `=` continues from `ans`. Keys include word operators (`mod nCr nPr gcd lcm root and or xor shl shr`), `ans`, and `,`.
- **Programmer:** HEX/DEC/OCT/BIN shown at the same time (BIN in groups of four), 8/16/32/64-bit width key (values wrap as signed), `AND OR XOR NOT SHL SHR MOD ± ⌫ =`; digit keys that do not fit the current base are disabled; divide or mod by zero shows `Error`. The wrap logic was checked in a small standalone C program; the Objective-C was not compiled against the iOS SDK.

### Checklist after every install

```sh
ssh ... root@IP "dpkg -s com.example.calculator-ios8 | grep -E 'Version|Status'"
ssh ... root@IP "ls -l /Applications/Calculator.app/Calculator; date"
ssh ... root@IP "find /var/mobile/Containers/Bundle -maxdepth 4 -name 'Calculator.app'"   # must print nothing
ssh ... root@IP "uiopen calculator-ios8://launch"
```

Expected: `Version: 2.1`, `Status: install ok installed`, and no `Calculator.app` under `/var/mobile/Containers/Bundle`.

### Open items

- Review 2.1 on the iPad, especially the Programmer tab in both orientations and the length of 64-bit BIN.
- The last Mid row (`0 · 00 · =`) is centered; it could be left-aligned.
- HEX/BIN display from the earlier chat was rebuilt as the Programmer mode; other small tweaks from that chat, whose last `main.m` was lost, were not restored.

## Next project session checklist

0. Calculator 2.1 was written without being compiled against the iOS SDK. If the first build fails, fix it (first suspect: `__builtin_mul_overflow` in the Programmer mode). Then review the Programmer tab on the iPad in both orientations.
1. Check the current iPad and Mac hotspot IP addresses.
2. Check that `.theos/toolchain/ld64-classic/ld` and the TAPI runtime exist; keep using the project Makefiles as-is.
3. If SSH is needed, use the current known root credential/key and the legacy algorithm options above. Do not assume the default `alpine` password still works.
4. Build with the two commands above, install through Filza or SSH, then verify package state and launch.
5. For 32-bit forks, first audit license/source availability and architecture/dependency support; then profile on the actual iPad 4 before optimizing. Preserve attribution and upstream changes.