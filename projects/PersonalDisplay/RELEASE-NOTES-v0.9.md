# PersonalDisplay 0.9.0 — Performance & Reliability candidate

**Status:** Source candidate, based on the uploaded PersonalDisplay-v0.8.zip. Portable C unit tests and the original discrete-event simulator (with corrected scenario setup and repair accounting) ran on Linux, including AddressSanitizer and UndefinedBehaviorSanitizer. The macOS/iOS Objective-C sources have NOT been compiled or tested here. The hardware acceptance gates are open. Protocol v3 wire format is unchanged. This is not a certified stable release.

## Implemented

- Phase-based frame admission (`host/pd_scheduler.h`) preserves fractional rates instead of discarding alternate frames for every rate below capture rate. No burst credits after idle; reset per transport generation.
- Receiver flow controller: require three successive busy reports before reducing capacity by 5 FPS, four clear reports before increasing by 3 FPS, with a 750 ms minimum between adjustments. Both bounded by the configured source FPS; this is a heuristic, not a measured optimal controller.
- RX-WINDOW aggregates received report intervals and frame counts; RX-LAST explicitly labels one latest 250 ms sample. Worst report p99 is NOT an aggregate percentile. UDP report loss/reordering can still affect coverage. The client-side presentation log is the more direct measurement. Draw count records only a successfully submitted unique frame; no physical scanout measurement.
- Compressed input memory ownership transferred directly to CMBlockBuffer with a custom free callback; avoids one compressed payload allocation/copy. Still allocates reassembly storage and small owner metadata. Synchronous VideoToolbox wait intentionally retained until the iOS 8 hardware's callback and in-flight behavior are verified.
- Decode queue bounded even for IDRs; stale generation output suppressed where detected; atomic decoder key-required state. TCP reports use complete writes or close the session rather than silently corrupting framing.
- Playout queue retains the original completion time separately from offer time. Gap histogram includes long gaps rather than clipping at one second, and explicitly includes idle. Active-only diagnostic still needs a controlled motion pattern.
- Transport repair: exact requested payload byte reservations (3x maximum per frame, 400 ms age limit), skip NACK if the estimated RTT cannot fit the remaining hard age limit; reject invalid packet types and inconsistent frame metadata; enforce memory ceiling when parity allocation occurs. Packet-level pacing/FEC structure preserved. These are incremental reliability changes, not a redesigned congestion controller.
- Touch: remove single-tap dependency on double-tap recognizer. Host associates close successive taps into a double/triple-click using the macOS interval and coordinate tolerance, creates explicit HID-system event sources, posts cursor movement before clicks, and gives press/release a short interval. Existing legacy dx=2 packets generate two actual click pairs. Logs on both ends. Nonblocking partial writes are completed if immediately possible, otherwise close safely; release held trackpad drag on mode change. Fullscreen Safari correctness remains unverified. No Safari-specific focus or process targeting hack.
- Touch handshake diagnostic and longer second-channel socket timeout; original protocol unchanged. Existing host reconnect, display, USB path, Dock, and power functions preserved. No promise of a clamshell/Spaces fix.
- Package metadata 0.9.0; reproducible local backup/build script and portable tests. Existing local package control file remains untouched. Source import replaces the shipped host/client files; previous local edits are in the backup.

## Test results (Linux, model only)

`tests/unit-output.txt`, `tests/sim-output-v09.txt`, `tests/sanitizer-unit.txt`, `tests/sanitizer-sim.txt` contain actual output. Scheduler admission tests cover requested rates 15 through 60 from a regular 60 Hz source. 45 FPS = 2700/3600, 60 FPS = 3600/3600. The simulator prints ten scenarios including two FEC-only controls, with zero dependency violations and zero byte mismatches. The original v0.8 simulator accidentally inherited `nonack=1` for the jitter and feedback-loss scenarios; v0.9 corrects those to enable NACK. Do not compare those scenario results as a measured improvement over v0.8. Simulation is not a radio, decoder, GPU, or display timing model. Some loss scenarios still have significant gaps. Source tests do not validate Objective-C compilation or CoreMedia lifetime on an actual device.

## Local installation

1. Stop the running host with Ctrl+C. Extract the source ZIP to a new temporary directory. Run `bash tools/build-local.sh "$HOME/Github/IpadDevKit"` from the extracted directory (or with its absolute path). This backs up the current project, copies the source, builds Mac host, builds iPad package, and reports the package path. Does not install remotely. Build errors are blockers; do not proceed after a failed build. The existing Theos linker fix is required.
2. Transfer the exact new 0.9.0 package to the iPad and install using dpkg. Verify installed version. Both endpoints should be 0.9.0 for comparable telemetry.
3. Test 1600x1200 60 Hz, fixed 8 Mbps, UDP, pacing on, touch, buffer 0. Repeat with identical content and nopacing, not concurrently. Use `tools/pattern.html` for continuous motion, then a paused and playing YouTube fullscreen video. Compare physical mouse/trackpad and both iPad input modes. Keep the logs. Repeat with USB/TCP after Wi-Fi test. `tools/bench.sh` can collect host and ping logs; optional iPad syslog depends on the actual device's logging setup.

## Not implemented / requires a separate validated step

- Fully asynchronous VT decode (bounded callback contexts, dependency/epoch ordering, drain and reset semantics), a full preallocated memory pool, and GPU/presentation clock synchronization redesign.
- Adaptive FEC, predictive congestion control, separate feedback/retransmission worker, advanced deadline scheduling, and content-aware encoding.
- Confirmed Safari fullscreen input repair, reliable input reconnect without video reconnect, Dock placement guarantees, clamshell cursor/arrangement restoration, security/pairing.
- Dual-stream native Retina, audio, Bonjour, and GUI.
- Device acceptance: stable 58–60 unique draw FPS at 1600x1200, controlled-motion p99 <=25 ms, measured motion-to-photon 30–50 ms, reliable touch and 30-minute uninterrupted session. These are targets only.

## Reference

Original Claude engineering report and v0.8 diffs are in `reference-v08/`. Apple's CMBlockBuffer API documentation describes external memory ownership and the custom FreeBlock callback: https://developer.apple.com/documentation/coremedia/cmblockbuffercreatewithmemoryblock(allocator:memoryblock:blocklength:blockallocator:customblocksource:offsettodata:datalength:flags:blockbufferout:)
