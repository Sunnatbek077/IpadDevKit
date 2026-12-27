# v0.52.9 engineering experience

- 0.52.8.2 screenshot confirmed global search, BotFather replies and three autocomplete commands. The three-item UI was a fixed limit, not a server command limit. Use a dedicated reusable table instead of extending the emoji strip.
- Layer 225 poll creation uses inputPollAnswer and integer correct-answer indexes; server-returned pollAnswer contains opaque bytes for voting. Keep the two encodings separate. Poll hash is a long. Scheduling uses schedule_date and server scheduled queue, not local Outbox. Dates too near server time can be delivered immediately: validate both clocks and require a confirmation.
- Keep existing macOS host SDK flags, ARMv7s iOS SDK, classic linker, explicit source manifest, scoped SSH legacy options, SSH -n for commands without streamed input, tar metadata compatibility, source backup, verified deploy-only mode. No global uicache, SpringBoard restart or shared dependency changes.
- Build number uses numeric version components (0.52.8.2 = 5282, 0.52.9 = 5290, 0.53.0 = 5300). Portable tests now include Advanced Messaging wire and command matching checks. Existing PIE warning is not suppressed.
- Release candidate: portable tests are not proof of iOS runtime correctness; inspect target build log and validate on device before marking stable.
