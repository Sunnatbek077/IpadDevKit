# TelegramLegacy 0.53.1.27 — Poll & Folder UX
Source base: exact v0.53.1.26 candidate. The previous patch was reported installed and internal links working. No changes to TG26OpenLink or its generated schema descriptor table.

## Poll
- Dedicated reusable UIKit poll component shares the bubble's measured geometry and avoids the plain-text metric cache. Question, options, server-supplied percentages, selected/correct flags, total, solution and refresh.
- Native touch-up-inside option buttons; multiple selection submits the original opaque option bytes. Empty vector retracts only a previously chosen vote when allowed. Closed/quiz/revoting restrictions are checked against the current poll state. Server enforces membership and regional restrictions.
- Conversation and thread (forum/discussion) callbacks verify poll identity, message, account, peer and current screen. Existing scroll pan remains untouched; long press/horizontal reply routing excludes poll controls. No optimistic votes or fabricated totals.
- A decoded Updates reply lacking full poll results may trigger one read-only getPollResults on the same connection. No automatic repeated vote. Poll rows are invalidated rather than forcing a conversation history refresh. Scrolling defers row reload where necessary.
- Original context menu poll route remains in source, though long-press on poll area is excluded by control routing. Inline buttons are the primary path.

## Folders
- Long press a sidebar folder tab: themed anchor menu (no network before choosing). Edit does a fresh folder fetch. Manage/Reorder opens folder manager. Plus creates a new folder directly.
- Settings > Chat Folders: pushed native grouped table with distinct folder icons and metadata, direct tap edit, reorder handles and Done commits one updateDialogFiltersOrder preserving All/default position. Settings > Saved by Chat and Saved Tags are separate entries.
- Existing folder detail operations reused. Peer chooser now supports local search, cached avatar/initial and checkmark selection. Unknown existing selections preserved; only account-scoped known chat cache is browsed. Newly created, changed or reordered folders trigger sidebar refresh when confirmed.
- Existing basic folder creation still has its inherited 12 UTF-8 byte limit, category-based creation; explicit peer add/edit after creation. Full drag order only for custom folders, not All. No new API methods added.

## Validation and limits
Linux: 13 portable regression tests (including opaque multi-vote and empty vector), Layer 225 method/constructor/schema audit, existing context menu source check and added poll/folder integration source test. These are not UIKit runtime tests. Xcode/iOS SDK/iPad were not available in the environment. No claim that vote server acceptance, UIKit build, real gesture arbitration or 60 FPS has been measured. Multiple choice unsubmitted picks can reset on cell reuse or fresh server result. Thread background sync follows existing refresh behavior. New UI follows app's theme, not an exact reproduction of official Telegram interface.
