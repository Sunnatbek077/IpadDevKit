# Experience log — v0.52.8

- Reconstructed source from exported 0.52.6 archive and the two exact subsequent patches. Do not assume the device has 0.52.7.1 installed.
- Preserve macOS host SDK selection (`xcrun --sdk macosx`), separate ARMv7s build, fixed source manifest and classic linker. Add new source and regression test to manifest.
- Preserve scoped legacy SSH options, non-stdin SSH commands with `-n`, no global uicache/respring, source and remote application backups.
- Existing dynamic version scheme removes dots, which would make 528 smaller than 5271. This release explicitly uses build 5280; future releases need a consistent monotonic build-number policy.
- Existing FFmpeg PIE warning remains open; don't hide with -no_pie.
- Callback API checked against https://core.telegram.org/method/messages.getBotCallbackAnswer and https://core.telegram.org/api/bots/buttons, and local Schema/api.json. No external dependency added.
