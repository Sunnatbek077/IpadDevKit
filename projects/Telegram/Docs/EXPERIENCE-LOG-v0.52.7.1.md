# Experience log addendum — 0.52.7.1
- DEVICE: v0.52.7 512 MiB raw upload reported working by user. No separate integrity result supplied.
- HOST: v0.52.7 portable test failed to find assert.h/string.h; host clang uses `xcrun --sdk macosx --find clang` and explicit `-isysroot` from macOS SDK. Target SDK and linker untouched.
- SSH: iOS 8.4.1 lacks awk; parse remotely returned df output on host if needed. In heredoc-based automation, use ssh -n for commands which do not consume stdin. Never use -n when piping tar or remote script. SCP -O and scoped legacy RSA options. User confirmed 512 MiB SCP after removing heredoc stdin issue. No global uicache, SpringBoard, PersonalDisplay or shared toolchain changes.
- Build: preserve source manifest, exact source preflight and backup, ldid entitlements, classic ld64. PIE remains a separate FFmpeg PIC issue. Record actual test level; never claim device build from portable test.
