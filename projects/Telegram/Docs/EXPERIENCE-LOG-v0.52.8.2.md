# v0.52.8.2 engineering log
- User verified global search; BotFather returned YOU_BLOCKED_USER and scroll was poor; slash suggestions absent. No claim that all bot callbacks were verified.
- Source audit: existing full-user policy fetch populates tgBotCommands, and existing hashtag strip handles suggestions. Reuse both rather than introduce another RPC or composer engine.
- Source audit: tgBotConfigure rebuilt every inline grid on configure, prepareForReuse destroyed the grid. Retain bounded views per cell, rebind titles/enabled state, resolve callbacks from the current message, hide unused grids. Need on-device profiling to determine remaining scroll causes.
- Use existing peer action RPC for explicit user-confirmed unblock. Do not auto-send or treat an ambiguous failure as delivered.
- Preserve prior installer and deploy-only path. Host SDK regression tests must use macOS SDK on Mac, target uses iPhoneOS8.4.1 SDK. Independent SSH commands in heredoc must not consume stdin. Avoid global uicache, SpringBoard restart, shared toolchain mutation.
- Portable tests run on Linux: media-reference-wire-test, upload-limits-test, bot-wire-test, bot-ux-test. Actual target build/sign/deploy and UIKit testing remain pending.
