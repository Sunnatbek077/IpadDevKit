# IpadDevKit — Unified Experience Log

**Manbalar:** `EXPERIENCE-LOG.md` (umumiy iPad 4 toolchain va sample apps) hamda `Pasted text(2).txt` (Telegram Legacy). Asl texnik tafsilotlar, buyruqlar va dalil holatlari saqlangan. Bu yangi source auditi yoki qurilma testi emas.

## 0. Yangi sessiya uchun umumiy qoidalar

- Target: iPad3,5 / iOS 8.4.1 / armv7s; host Apple Silicon M1 Pro. Xcode 27.2 va classic ld64 override saqlansin.
- Umumiy toolchain o‘zgarishlari boshqa loyihalarga ta'sir qiladi. Telegram patchlari PersonalDisplay va shared toolchain fayllariga tegmasin.
- **Deployment scope:** A qismidagi `uicache` buyruqlari tarixiy Hello/Calculator install yo‘liga tegishli. Telegram Legacy installerida global `uicache` avtomatik bajarilmasin: oldin unrelated app iconlari yo‘qolgan. A qismidagi IPA/Filza alternativalari Telegram uchun SSH-only talabini almashtirmaydi.
- IP manzillar, credential holati va artifact versiyalari tarixiy snapshot; joriy holatni tekshirish zarur. Legacy SSH algoritmlarini faqat kerakli qurilma uchun ishlatish.
- **Dalil darajalari:** DEVICE — qurilmada tasdiqlangan; CODE — source/patch darajasida; OPEN — hali yechilmagan yoki sinov kerak. Linux test, ARMv7s build va real iPad runtime natijalari alohida hisoblanadi.
- Calculator 1.9 build muvaffaqiyatli, lekin qurilmada sinovi kutilmoqda. Telegram v35/v35.1 authentication preview; v35.4 ushbu tarixda hali yaratilmagan. Eng yangi real source va build versiyasi ustuvor.
- PersonalDisplay bo‘yicha alohida texnik log bu ikki manbada berilmagan; uning holati haqida yangi benchmark da'vosi kiritilmagan.

## Mundarija

- A qism — iPad 4 build, toolchain, Hello va Calculator tajribasi (asl inglizcha matn).
- B qism — Telegram Legacy: MTProto, download, media, UI, authentication va regression checklist (asl o‘zbekcha matn).

---

# A qism — Umumiy platforma va sample apps

## iPad 4 iOS 8.4.1: build and deployment experience log

This is the reproducibility record for preparing this workspace and getting the two sample apps onto the jailbroken iPad. It records successful paths and failed experiments so a future session can start from the working state rather than rediscovering the same compatibility issue.

### Target and host

- Device identified over SSH as `iPad3,5`, the iPad 4 cellular model.
- OS: iOS 8.4.1; app CPU target: 32-bit `armv7s`.
- Host: Apple Silicon M1 Pro Mac; Xcode 27.2 remains selected. We did not downgrade Xcode.
- Existing Homebrew and Apple Command Line Tools were present.
- Jailbreak is rootful and OpenSSH is installed. AppSync Unified 116.2 was present for installing unsigned jailbreak builds.
- The iPad's network address changes. Most recently the Mac hotspot was `172.20.10.2` and iPad was `172.20.10.3`; treat both as temporary.

### What was set up

- Theos and an iOS 8.4.1 SDK are stored in `.theos/`. The SDK came from `EthanRDoesMC/sdks` and is described there as based on the 14.4 SDK; the repository warns it may have issues outside macOS.
- A standalone Apple classic `ld64` 957.1 and TAPI 1600.0.11.8 runtime were built from `tpoechtrager/cctools-port` and copied to `.theos/toolchain/ld64-classic/`.
- `libzstd.1.dylib` was copied alongside TAPI. `otool -L` still reports TAPI's zstd load path as `/opt/homebrew/opt/zstd/lib/libzstd.1.dylib`; an attempt to rewrite it to `@loader_path/libzstd.1.dylib` with `install_name_tool` failed with macOS `Operation not permitted`. The linker worked in the existing Homebrew environment, but portability to a Mac without that Homebrew zstd path is not yet verified. If making the kit portable, resolve/rewrite this dependency and rebuild a sample before removing Homebrew packages.
- The two project Makefiles choose that linker automatically and set its TAPI library path. Keep Xcode 27 selected; do not silently switch back to `ld_prime` for these legacy ARM builds.
- Projects are under `projects/`; deployment artifacts and the IP-restricted transfer server are under `deploy/` and `tools/`.

### Failure investigation and findings

1. Initial Hello iOS 8 and Calculator packages installed, but each app closed immediately when launched on the iPad.
2. The app executables were built by Xcode 27's `ld_prime`. On-device process checks reported `Illegal instruction`.
3. Inspecting the Mach-O binaries with `otool` showed modern linker sections such as `__picsymbolstub5` and `__nl_symbol_ptr`. These outputs were not compatible with the iOS 8.4.1 device's old dyld/runtime combination.
4. We tested LLVM `lld`; it did not support the required `-arch armv7` target in this setup, so it was not used.
5. We kept the current Xcode and built Apple's older classic `ld64` instead. Its output had the older `__stub_helper` and lazy symbol pointer sections expected by the device. Rebuilding both apps with it resolved the immediate process crash in direct launch checks.
6. `uiopen hello-ios8://launch` and `uiopen calculator-ios8://launch` returned success. Process checks showed the executables remained alive for at least three seconds. This verifies launch registration and process survival during the check, but is not a visual/UI review of the screen.
7. `curl`, `wget`, `python`, `python2`, `fetch`, `nc`, and `busybox` were not available on the iPad's shell PATH. Therefore the device-side `deploy/install.sh` download flow could not be used as written. Filza IPA installation or pushing `.deb` over SSH are the supported paths with this device state.

The linker failure mode matches Theos' guidance for 32-bit deployment with newer Xcode linkers: [Theos 32-bit deployment](https://theos.dev/docs/32-bit-deployment).

### Rebuild commands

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

#### Screenshot review fixes (1.4–1.5)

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

#### Calculator 1.9 build notes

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

### Install over SSH

Use the iPad's current IP. The older iOS OpenSSH server needs legacy SSH algorithm negotiation enabled with recent macOS OpenSSH clients:

```sh
SSH_LEGACY='-o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -o KexAlgorithms=+diffie-hellman-group1-sha1,diffie-hellman-group14-sha1 -o Ciphers=+aes128-cbc'
scp $SSH_LEGACY path/to/package.deb root@IPAD_IP:/tmp/app.deb
ssh $SSH_LEGACY root@IPAD_IP 'dpkg -i /tmp/app.deb && su mobile -c "/usr/bin/uicache"'
```

If shell word splitting is disabled or the client rejects the variable form, pass each `-o` option directly to `ssh`/`scp`. Verify package status with `dpkg -s com.example.hello-ios8` and `dpkg -s com.example.calculator-ios8`; verify UI launch with `uiopen hello-ios8://launch` and `uiopen calculator-ios8://launch`.

#### Credentials and SSH troubleshooting

- `alpine` was tried as the initial root password. The device then prompted the user to set a new password, and the user confirmed doing so. The new password was not provided to the Mac/session and must not be guessed or written into this repository.
- A later SSH attempt to `172.20.10.3` returned `Permission denied` for public key/password/keyboard-interactive. That means the saved prior successful install is documented, but the current root credential is not known to this workspace. Once the user supplies/sets a known credential or configures a key, rerun package status checks.
- An earlier `denied` response occurred before the user tried `alpine`; after that they confirmed the password-change prompt. If SSH reports authentication failure, distinguish it from connectivity: a timeout/refusal is network/sshd; `Permission denied` is authentication.
- For app launch failures, capture the actual process exit/status and inspect the executable architecture/load commands (`file`, `otool -l`, `otool -L`) before changing app code. In this session the linker format, rather than UIKit code, explained both crashes.

### Filza over the Mac hotspot

#### Filza IPA install reports “LaunchServicesError error 0”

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

### Verified state and remaining confirmation

- Hello 1.1 and Calculator 1.2 packages were installed in the earlier successful SSH session; both package statuses were `install ok installed` then. Calculator 1.9 is newly built, not yet installed.
- Their new classic-linker executables survived direct-startup checks; LaunchServices accepted both URL schemes.
- The latest session could not re-query the device because root SSH authentication failed after the password had been changed. The generated IPAs and package files remain in this workspace.
- The user has not yet reported a visual confirmation of both screens after the corrected builds. Ask for visual feedback only if a UI-specific adjustment is needed; do not repeat the linker investigation.

### Next project session checklist

1. Check the current iPad and Mac hotspot IP addresses.
2. Check that `.theos/toolchain/ld64-classic/ld` and the TAPI runtime exist; keep using the project Makefiles as-is.
3. If SSH is needed, use the current known root credential/key and the legacy algorithm options above. Do not assume the default `alpine` password still works.
4. Build with the two commands above, install through Filza or SSH, then verify package state and launch.
5. For 32-bit forks, first audit license/source availability and architecture/dependency support; then profile on the actual iPad 4 before optimizing. Preserve attribution and upstream changes.

---

# B qism — Telegram Legacy

## Telegram Legacy — Experience LOG

**Sana:** 2026-12-10  
**Maqsad:** yangi sessiyada avval yechilgan muammolarni takrorlamaslik va regressionlarning oldini olish.  
**Platforma:** iPad 4 / iOS 8.4.1 / ARMv7s, Objective-C + C, macOS Apple Silicon, SSH deployment.

### 0. Holat va dalillar

- `Telegram-v0.0.34.3-Source.tar.gz` — mavjud to‘liq source snapshot (App, Core, Storage, Config). Yangi sessiyada Mac'dan eksport qilingan eng so‘nggi source ustuvor.
- v0.0.35 va v0.0.35.1 — authentication preview paketlari mavjud; real login/2FA va ARMv7s build tasdiqlanmagan. v0.0.35.4 hali yaratilmagan.
- **DEVICE** — foydalanuvchi qurilmada natijani tasdiqlagan; **CODE** — mavjud patch/source yoki logdan aniqlangan, barcha runtime holatlari kafolatlanmaydi; **OPEN** — yechilmagan yoki alohida sinov kerak.
- Quyidagi tarix avvalgi suhbatdagi test natijalari, terminal loglari va mavjud ZIP patchlaridan yig‘ildi. Bu yangi qurilma testi yoki barcha eski patchlarning to‘liq auditi emas.

### 1. Asosiy invariantlar — buzilmasin

| Komponent | Saqlanishi kerak bo‘lgan holat |
|---|---|
| Download | v0.0.30.1 da 3000–3300 KiB/s sustained goodput (DEVICE); 1 GB fayl yuklash tajribasi |
| MTProto | Auth key, salt, session ID, msg_id, seq_no, ACK va retry qoidalari; media RPC main RPCni bloklamasin |
| Storage | 64-bit offset/size; contiguous disk prefix, resume journal; sparse tail yakunlangan fayl hisoblanmasin |
| Video | Native AVPlayer; to‘liq timeline; local byte-range HTTP; slow startup hali OPEN |
| Audio | OGG/Opus, native audio, bubble waveform, Play/Pause/Seek; queue va persistent audio bar source'da |
| UI | Native UIKit, iOS 8 mosligi, 60 FPS maqsad; ayrim screenshotlarda 60 FPS, universal kafolat emas |
| Security | Auth key va credential loglanmasin; mavjud sessiya ruxsatsiz o‘chirilmasin |
| Deployment | PersonalDisplay va shared toolchain o‘zgarmasin; faqat TelegramLegacy restart; rollback majburiy |

### 2. MTProto va dialog lifecycle (v0.0.21–26)

#### 2.1 Shared RPC, update sync va UI consistency
**CODE — v21-A/B/C, v22, v23.1.**
- Shared connection olti xizmatga integratsiya qilingan; push invalidation mavjud difference synchronizer'ni uyg‘otadi.
- Pagination holatini saqlash; eski refresh javobi yangi mutation/delete'ni qaytarib yubormasligi kerak.
- Delete event eski yuklangan sahifalardan ham olib tashlanadi; dirty generation o‘zgarsa eskirgan refresh qo‘llanmaydi.
- UI identity `NSIndexPath` emas, peer/message ID asosida; reusable cell har safar to‘liq reset qilinadi.
- iOS 8 da notification observer'larni explicit olib tashlash; iPad action sheet/popover anchor'lari to‘g‘ri bo‘lishi kerak.

#### 2.2 Media DC izolyatsiyasi va schema
**CODE — v23, v26.3-RPC-Fix, v26.5–26.6.**
- Main va secondary media sessiyalarini ajratish; secondary DC uchun authorization export/import va alohida auth material.
- Session retry va salt diagnostikasi qo‘shilgan; retry transport qoidalarini chetlab o‘tmasin.
- Secondary document lease'ni shared queue'dan chiqarish; config/Keychain/park state serial queue'da boshqariladi.
- `invokeWithoutUpdates` va constructor ID'larni o‘rnatilgan haqiqiy TL schema bilan tekshirish; schema mismatch bo‘lsa yozishdan oldin to‘xtash.
- `gettimeofday` diagnostika uchun ishlatilishi mumkin, deadline/correctness uchun wall-clock'ga suyanmaslik. iOS 8 SDK mosligi alohida tekshirilsin.

#### 2.3 Cache, reply/forward va qidiruv
**CODE — v24-fixed, v25, v26.1, v26.4, v26.7.**
- Foto descriptor normalizatsiyasi; bubble height va layout bitta o‘lcham funksiyasidan foydalanadi; cache key media identity'ni ham o‘z ichiga oladi.
- SQLite latest history network'dan oldin ochiladi; tasdiqlangan row'lar authoritative merge/delete/send bilan yangilanadi.
- Reply/forward metadata source peer va message ID'ni saqlaydi.
- Qidiruv faqat ekrandagi sahifa emas, to‘liq dialog index bilan ishlashi kerak; parallel duplicate indexing request'lar bo‘lmasin.
- Document cache delete qo‘shilgan; faol download va resume journal bilan moslik saqlansin.

### 3. Download Engine — eng muhim performance tajribasi

#### 3.1 64 MiB sun’iy cheklovi
**CODE + DEVICE — v26.9 va keyingi download sinovlari.**
- Oldingi document size cap olib tashlangan; 1 GB fayl ham sinalgan.
- `uint64_t` size/offset va disk space/final length validation saqlansin.
- Content type, file size yoki bandwidth uchun sun’iy limit kiritmaslik. Bounded RAM/in-flight window esa xavfsizlik va performance uchun zarur.

#### 3.2 100 KiB/s atrofidagi tezlikdan 3000–3300 KiB/s gacha
**DEVICE — v30.1.**
- Ketma-ket RPC va har chunk uchun connection ochish asosiy bottlenecklardan edi.
- v26.8–27.3: parallel batches, bounded pipeline, gradual lane scaling, per-chunk retry, worker/window diagnostikasi.
- v28: dedicated media endpoint, nonblocking coordinator, 64-bit disk ledger, haqiqiy goodput o‘lchovi.
- v30–30.1: rolling RPC window va stabil fallback; 512 KiB chunk, 8 in-flight RPC, shared fallback 6, 8 MiB transfer window, taxminan 5 MiB buffer — qurilmada kuzatilgan stabil konfiguratsiya. Aniq parametrlarni joriy source'dan tasdiqlash.
- Chunk alignment va 1 MiB boundary qoidalarini saqlash; FLOOD_WAIT bo‘lsa agressiv immediate retry qilmaslik.
- Sparse out-of-order data faqat contiguous prefix tasdiqlangandan keyin progress/resume sifatida hisoblanadi; `.part` va `.prefix` journal muhim.
- Download tezligini burst yoki HTTP cache read orqali emas, unique payload / elapsed time orqali o‘lchash.

**Regression gate:** kichik fayl + 80 MiB + 1 GiB, cancel/resume, qayta ishga tushirish, parallel chat RPC va media download, haqiqiy final file length. Stabil baseline bilan solishtirish. 3000–3300 KiB/s har qanday tarmoqda kafolat emas.

### 4. Media DC va fayl reference (v31)

#### 4.1 `FILE_REFERENCE_EXPIRED` va `Media connection unavailable`
**CODE — v31.1/v31.2; DEVICE — v31.3 connection yaxshilanishi.**
- Eskirgan `file_reference` uchun authoritative message/media metadata'ni qayta olish; cheklangan retry; diskdagi valid prefix'ni yo‘qotmaslik.
- Secondary DC endpoint fallback va server vaqt correction. iPad system clock'ini o‘zgartirmaslik.
- v31.3: endpoint race taxminan 200 ms, muvaffaqiyatli endpoint cache, 45 s atrofida connection reuse (joriy source'dan tekshirilsin).
- Connection lease'ni release qilish; network queue global state'ni transfer thread'da mutatsiya qilmaslik.
- Fayl ochilmayotganida umumiy error o‘rniga aniq local/network/RPC sababini qaytarish.

### 5. Read receipts, typing va foto (v32, v33.11)

**CODE/DEVICE — v32–32.3, v33.11 va v34 cumulative.**
- Read pointers saqlanadi, transient typing text saqlanmaydi; current/hidden search array bir xil update olishi kerak.
- Checkmark'lar Core Graphics orqali overlapping shaklda; read/unread cache va server state reconciled bo‘lishi kerak.
- Chat ochilishi va read confirmation ajratiladi; UI RPC javobini kutib qotmasin.
- v32.3: photo decoder barcha 10 storage file type variantini hisobga oladi; foydalanuvchi foto tuzatishini tasdiqlagan.
- `navigationItem.prompt` typing status'ni chat nomi tepasiga chiqarib navigation bar'ni balandlashtirgan. Yechim: `titleView`/subtitle orqali chat nomi ostida ko‘rsatish; typing tugaganda oddiy title qaytishi kerak.

### 6. Video Streaming — tajriba va hali ochiq muammo

| Versiya | Natija / saboq |
|---|---|
| v33–33.1 | AVAssetResourceLoader yo‘li, qora ekran/stuck buffering; to‘liq yechim emas |
| v33.2 | Loopback HTTP range, lekin download ~103 KiB/s regression |
| v33.3 | Streaming'ni active download vaqtida bloklash foydalanuvchi talabiga zid |
| v33.4–33.5 | Cooperative queue, disk prefix, parallel prefetch; kichik video ishladi, katta video sekin/timeout |
| v33.6 | MP4 `moov` random access va 64-bit offset; 80 MB video >1 min, 3 min timeline ~20 s |
| v33.7 | CoreMedia link xatosi; fixed paketga framework qo‘shildi; timeline ~15 s |
| v33.8 | Precise Duration + sparse disk range cache; to‘liq timeline DEVICE, 27 HTTP request va sekin startup |
| v33.9 | 64 KiB precise range optimizatsiyasi; 3 min video timeline 10 s bo‘lib qoldi — regression |
| v33.10 | v33.8 streaming moduli qaytarildi; startup sekinligi qolgan |

#### Saqlanadigan yechim
- `AVURLAssetPreferPreciseDurationAndTimingKey`, to‘g‘ri HTTP Range/HEAD semantics, sparse disk cache, cached range deduplication.
- HEAD javobi body yubormaydi; byte-range `Content-Range` va `Content-Length` haqiqiy representation'ga mos; 64-bit offset.
- `moov` atom fayl boshida ham, oxirida ham bo‘lishi mumkin; metadata seek'ni to‘liq ta’minlash.
- HTTP half-close/EOF'ni avtomatik stream cancel deb qabul qilmaslik; player yopilganda real cancel va socket cleanup.
- `CMTimeGetSeconds` uchun `-framework CoreMedia`; AVFoundation/AVKit yetarli emas.

**OPEN:** first frame 1–3 s maqsadi bajarilmagan. HTTP request count yakka o‘zi bottleneck isboti emas. v33.9 ni ko‘r-ko‘rona qaytarmaslik. Performance auditda first-frame time, RPC latency, unique bytes, cache hits, AVPlayer readiness va duration'ni birgalikda o‘lchash. Download bilan streaming birga ishlashini tekshirish.

### 7. Audio engine (v34–34.3)

#### 7.1 Native codec va installer xatolari
**DEVICE — v34 da ovozli xabarlar ishlashi tasdiqlangan.**
- `AVAudioPlayer`, `AVAudioSession`, `MediaPlayer`; OGG/Opus uchun libogg 1.3.5, libopus 1.5.2, libopusfile 0.12. Codec manbalari installer orqali olinadi; ARMv7s static build.
- OGG/Opus fon navbatida PCM'ga dekodlanadi; mavjud document download/cache pipeline ishlatiladi.
- Xato: `ImportError: cannot import name 'get_origin' from 'typing' (.../typing.py)`. Sabab: patch fayli Python stdlib `typing` bilan to‘qnashgan. Yechim: `patch_typing_ui.py` deb nomlash va `patch.py` reference'ni yangilash.
- Xato: `[FAIL] Install pkg-config with brew install pkgconf`. Yechim: `brew install pkgconf`, Homebrew bin'ni PATH'ga qo‘shish va `command -v pkg-config` bilan preflight.
- Xato: `test -f "$ZIP"` jim exit qilgan. Yechim: aniq `[FAIL] ZIP topilmadi: ...` chiqishi.
- Ishlayotgan codec library'larni har UI patch uchun qayta compile/download qilmaslik; mos arxitektura va mavjudligi tekshirilsin.

#### 7.2 Voice UI
**DEVICE — v34.1 screenshotlarda inline waveform va 60 FPS.**
- Floating player chatni yopgan, 44 FPS ko‘ringan; inline message bubble, native Play/Pause, waveform seek va duration bilan almashtirilgan.
- Mini-player navigation bar ostida layout'dan joy oladi, kontent ustiga overlay bo‘lmaydi.
- Waveform Telegram metadata asosida; redraw faqat faol bubble'da; emoji icon o‘rniga native/Core Graphics icon.

#### 7.3 Auto Continue va prefetch
**CODE — v34.2-fixed.**
- Prefetch uchun yuklash va playback start alohida yo‘l bo‘lishi kerak: keyingi fayl yuklanishi joriy audioni uzmasin.
- Original chatga bog‘langan queue, keyingi faylni fonda yuklash/dekodlash, playback rate persistence.
- Explicit Play mavjud prefetch job'ga attach bo‘lishi mumkin; transfer metadata immutable qoladi.
- Pause/close/cancel/failure vaqtida eski audio qayta ijro etilmasin. Queue end, chat switch, background va cache miss real qurilmada qayta sinalishi kerak.
- Xato: `[FAIL] TGDocument.m: anchor count 2 for @property(nonatomic,strong) NSDictionary *doc;`. Sabab: TGDocJob va streaming klassida bir xil property. Yechim: patchni faqat `TGDocJob` scope'iga bog‘lash. Global replace ishlatmaslik.
- Voice listened server status hali qo‘shilmagan; oddiy read receipt bilan bir xil emas.

#### 7.4 Persistent audio bar
**CODE — v34.3.**
- Audio bar faqat boshqa chatda emas, ovoz yoqilgan original chatda ham ko‘rinadi.
- Player mavjud bo‘lsa ko‘rinish sharti peer farqiga bog‘lanmaydi; pause vaqtida saqlanadi, queue end yoki close bilan yopilishi kerak.
- Faqat UI visibility o‘zgarishi; decoder va MTProto'ni qayta yozish kerak emas.

### 8. Authentication — keyingi sessiyaga kritik eslatma

**CODE, runtime OPEN — v35/v35.1.** Native Login/SRP 2FA, Country Picker, Resend va Password Hint paketlari mavjud. Keychain sessiyasi mavjud bo‘lsa login UI ko‘rinmaydi. Real server login, 2FA, ARMv7s build va migration tasdiqlanmagan.

**v35.4 hali yo‘q.** Uchta vazifa bir cumulative release'da: Authentication DC Migration, Secure Logout & Session Management, Multi-account & Account Switching.

- Mavjud DC2 hardcode va single-account storage'ni haqiqiy source bo‘yicha topish. Faqat login ekranida DC'ni o‘zgartirish yetmaydi: main RPC, updates, media export/import, cache va auth storage ham active account context bilan bog‘liq.
- Har account uchun alohida auth key/DC/session/cache; account switch'da eski async callback, download, audio queue va timer yangi account UI'ga qo‘llanmasin.
- Mavjud Keychain yozuvini migratsiya qilishda backup va read-back; eski sessiya tasdiqsiz o‘chirilmasin. Server logout va lokal logout natijalari aniq ajratilsin.
- Authentication RPC schema va SRP parametrlarini rasmiy TL bilan tekshirish; secret, OTP, password, auth key loglanmasin.
- Settings: Add Account, Switch Account, Logout; ikkinchi account orqali sinash, mavjud accountni sinov uchun o‘chirmaslik.
- `messages.readMessageContents` / channel-specific mos metod bilan listened status alohida keyingi vazifa; haqiqiy schema'dan tekshirish.

### 9. Build va deployment — qayta takrorlanmasin

```bash
cd "$HOME/Github/IpadDevKit/projects/Telegram"
DEVKIT="$HOME/Github/IpadDevKit"
SDK="$DEVKIT/.theos/sdks/iPhoneOS8.4.1.sdk"
LD="$DEVKIT/.theos/toolchain/ld64-classic/ld"
CRYPTO="$PWD/Vendor/openssl-armv7s"
```

- `-arch armv7s -isysroot "$SDK" -miphoneos-version-min=8.0 -O2`; C99, ObjC ARC/blocks. Actual installer'dagi source list, includes va frameworks tekshirilsin.
- UIKit, Foundation, Security, CoreFoundation, CoreGraphics, QuartzCore, ImageIO, AVFoundation, AVKit, CoreMedia; audio uchun MediaPlayer; sqlite3/z va static OpenSSL/codec libs. `ldid` va project entitlements.
- SSH legacy compatibility: `-o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa`, `scp -O`; multiplex connection bir password prompt uchun. Qurilma manzilini joriy konfiguratsiyadan olish.
- Baseline version/hash preflight, backup, source staging, build, link, signing, remote staging, faqat TelegramLegacy'ni to‘xtatish, atomic install va rollback. Xato bo‘lsa eski source/app qaytariladi.
- `uicache` yoki boshqa global SpringBoard/toolchain amallarini avtomatik bajarmaslik: avval unrelated iPad app iconlari yo‘qolgan. USB talab qilmaslik.
- Python script nomi stdlib module nomiga mos bo‘lmasin; duplicate anchor'ni class/function scope bilan tekshirish; barcha patch preflight yozishdan oldin o‘tsin.
- PASS faqat bajarilgan testga ishlatilsin. Linux C test/Python syntax/ZIP integrity != iOS ARMv7s compilation != real iPad runtime.

### 10. Diagnostika

**DEVICE — eski iPad diagnostika cheklovlari.** `syslog` topilmagan, `ps`/`logread` yo‘qligi qayd etilgan, `/var/log/asl` bo‘sh; custom ASL reader `Bus error: 10` bergan. Shu yo‘llarni qayta-qayta takrorlamaslik. App-owned file logs, aniq RPC error code, elapsed time, transfer counters va sanitized diagnostics ishlatish. Secret data chiqarmaslik.

### 11. Release acceptance checklist

- [ ] Haqiqiy current source snapshot va build version mos.
- [ ] Patch barcha target scope'larda bir marta, unrelated fayllarga tegmagan.
- [ ] Backup/rollback amalda ishlaydi; credential/cache isolation buzilmagan.
- [ ] ARMv7s compile, link, sign va SSH install muvaffaqiyatli.
- [ ] Eski account login, chat pagination, read receipt, typing va photo ishlaydi.
- [ ] Download speed, katta fayl, pause/cancel/resume, disk integrity regression yo‘q.
- [ ] Video full duration va seek, audio inline player, auto continue, persistent bar ishlaydi.
- [ ] Account switching'da boshqa account xabari/cache/queue sizib chiqmaydi.
- [ ] Real login, migration, SRP 2FA, resend, logout va qayta login sinalgan.
- [ ] ZIP haqiqatan yaratilgan, `unzip -t` bilan tekshirilgan; aniq filename va bitta install command berilgan.

### 12. Dalil manbalari (lokal artefakt nomlari)

- `Telegram-v0.0.34.3-Source.tar.gz`
- `TelegramLegacy-v0.0.26.3-RPC-Fix.zip`, `v0.0.26.9.zip`, `v0.0.28.zip`, `v0.0.30.1.zip`
- `TelegramLegacy-v0.0.31.1.zip`, `v0.0.31.2.zip`, `v0.0.31.3.zip`, `v0.0.32.3.zip`
- `TelegramLegacy-v0.0.33.7-fixed.zip`, `v0.0.33.8.zip`, `v0.0.33.9.zip`, `v0.0.33.10.zip`, `v0.0.33.11.zip`
- `TelegramLegacy-v0.0.34.zip`, `v0.0.34.1.zip`, `v0.0.34.2-fixed.zip`, `v0.0.34.3.zip`
- `TelegramLegacy-v0.0.35.zip`, `v0.0.35.1.zip`
- Suhbatdagi foydalanuvchi terminal loglari va device screenshotlari; `Pasted markdown(10).md`, `Pasted markdown(20261209-210410).md`, `Pasted markdown(20261210-081954).md`.

**Yangi sessiyaga topshiriq:** ushbu LOG'ni regression constraints sifatida o‘qi; eng yangi real source bilan solishtir; oldingi ishlagan yechimlarni bekor qilma. Bu hujjatni source o‘rnida ishlatma. Tayyor bo‘lmagan ishni tayyor deb belgilama.
