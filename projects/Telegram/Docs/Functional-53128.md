# TelegramLegacy 0.53.1.28 — functional fixes and frame pacing
Exact source baseline: 0.53.1.27. Layer 225 unchanged; 45 management descriptor methods (three new: getPeerDialogs, saveDraft, getPollVotes).

## Changes
- New Contact and Edit Contact are pushed UIKit grouped forms. Theme-aware fields and keyboard, inline validation/status, complete international number (spaces, parentheses, hyphens normalized), account-scoped confirmation. No address-book upload. Existing manual country-code entry retained; no global country directory.
- Folder tab controls reused by stable server ID; one parent long press captures ID before selection. The table's earlier chat long press rejects header touches. Correct tab/split/navigation host for anchored menu; local menu with no RPC until an explicit selection. Fixed badge reservation avoids width shifts while touching. Badge changes do not remove existing controls.
- New Folder accepts explicit cached peers or categories; title 1–12 UTF-16 code units, server ID verification before mutation. Existing management/reorder flows retained. Shared-folder join/export notifications refresh the sidebar.
- Member lists, invite lists and pending join requests refresh after confirmed actions, with no optimistic permission changes. Numeric invite limit/expiry no longer accepts nonnumeric text as zero. Some rights screens without a server-backed ancestor still require reopening.
- Main-chat supported text and simple reply draft sync: per-chat getPeerDialogs, updateDraftMessage, saveDraft, single 1.2-second debounce. Local draft conflict guard, no initial silent upload of legacy local content, no remote clearing on optimistic send. Rich text supported only for existing entity types; complex media/effect/quote drafts not overwritten. No all-chat sweep, forum draft sync or persistent retry queue; unsynced local drafts survive and can sync after editing when server state is available. Server acceptance is untested.
- Public poll voter list, paginated from server; anonymous polls do not expose a voter entry. Existing voting and refresh retained.
- Saved by Chat preview rows navigate to the matching message in normal Saved Messages; 50-row source preview still exists, full filtered chat/pagination and tag assignment are future work.
- Comment links resolve a verified forwarded discussion root, including when the URL lacks group ID. Reuses thread screen and existing bounded jump (up to eight older pages). Ordinary t.me routes preserved. Private links retain known-peer access requirements.
- Performance: first-use generic schema parse/encoding off main thread; incremental folder updates; poll config reuse; no full height-cache invalidation on poll-only result changes; recent-history persistence walks backward and stops after 80 confirmed rows. Frame sampler flags bursts >25 ms even when averaged FPS is near 60; telemetry includes worst gap and estimated drops. This is not a claimed device FPS improvement.

## Tests
Portable regression tests: 14 passed (including new draft conflict, explicit-folder and frame-gap policy). Four source architecture/schema checks passed; schema bundle verification (1573 constructors, 783 methods) and forum parity passed. Source archive installer verifies exact changed/protected file SHA-256, backs up changed files, performs atomic replacements and checks hashes; build preflight includes new regression checks.

## Limits
No Xcode/iOS SDK or iPad available in the authoring environment. UIKit compilation, gestures, actual RPC behavior, memory and frame timing are not device-verified. This patch is not a full Telegram UI recreation. No dependency, binary, or complete source tree in archive. If source has a local modification the installer stops rather than forcing an overwrite.
