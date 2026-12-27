# v0.53.1.7 experience log
- v0.53.1.6 installed and launched on iPad3,5; user observed 8–40 FPS. Runtime console unavailable (USB no device; SSH no ps/syslog/top/sample, empty ASL store).
- Corrected duplicate FPS/profiler link and per-metric main-thread NSLog; switched to app-owned buffered diagnostic file, Mach estimates, heartbeat and A/B mode. Existing unrelated animation link stays.
- Main-thread search traversal/sort and repeat maintenance call identified in exact source; instrumented instead of speculative refactor. Root cause and 60 FPS unverified. Device compilation/deployment pending.
- Preserve v0.53.1.6 responder fix, media quality, wallpaper/bubbles, all account data, dependencies and universal installer. Next performance correction must use collected data.
