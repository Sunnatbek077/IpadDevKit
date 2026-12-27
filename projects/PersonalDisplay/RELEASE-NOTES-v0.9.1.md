# PersonalDisplay v0.9.1 (final candidate) — release notes
Not released: Apple compilation and hardware validation are outstanding (see KNOWN-ISSUES.md).
## Included
- Sender use-after-free fixed (owned datagram copy) with regression test.
- Async VideoToolbox decode (default; `SyncDecode` forces the old path) with bounded in-flight, watchdog, bounded quarantine of abandoned controllers.
- Independent cursor engine: host cursor thread + iPad overlay with local prediction; baked cursor removed only when the overlay is ready and restored on loss; frame-pixel cursor scaling. `NoCursorOverlay` disables it.
- Adaptive playout/jitter buffer module wired into the iPad pipeline; separate unique-frame / refresh / cursor statistics.
- Content-aware encoder bitrate coordinated with congestion control (never above CC target, no collapse below 40 %/min).
- v3-compatible HELLO negotiation, token-bound aux channel v2, v2 reports/IDR2, paced sender/repair, persistent bounded iPad logs.
## Not in this release
Native Retina 2048×1536 decode (v0.10.0); idle display-link pause; Safari/YouTube fullscreen click fix.
## Changelog
See ENGINEERING-REPORT-COMPLETE.md §8.
