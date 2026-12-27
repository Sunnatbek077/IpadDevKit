# Experience Log — 0.52.6 to 0.52.7

## Observed in user logs
- 0.52.5 installer rejected VERSION 0.52.6 because of a hardcoded version; dynamic version repair built and installed 0.52.6. User confirmed 0.52.6 launches/works.
- 0.52.6 build: two CGFloat-to-BOOL warnings; four class/category warnings; linker disabled PIE due to FFmpeg allformats.o absolute addressing; old iOS tar ignored Apple provenance xattr. ARMv7s, sign, executable SHA-256 transfer and install passed.
- Stage1 candidate matched only TGAppearance, stopped on unmatched category and archive anchors. Actual source export resolved both: category `TG523Media` declared before primary implementation; deployment tar uses a streaming pipeline.
- Actual account switch intentionally requires app restart. Do not invent a live-switch regression. Existing upload workers, reference registry, deduplication and checkpoint already exist.

## 0.52.7 constraints
- Preserve local SDK/toolchain and library versions; no global uicache or SpringBoard restart; no device data deletion. Actual source checksums before applying patch; keep source backup. On-device installer stages and hashes executable and backs up previous bundle before replacing TelegramLegacy only.
- Build only or deploy on Mac. Linux portable C tests are not ARMv7s build/runtime verification. PIE is unresolved until a matching PIC FFmpeg build passes Mach-O check; do not silence it with -no_pie.
- When an install fails, retain source candidate and build logs for diagnosis; previous app normally stays intact until deployment. If SSH drops during replacement, verify remote state rather than assuming success or rollback.
