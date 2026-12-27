# TelegramLegacy 0.53.1.26 — combined management candidate

Base: exact 0.53.1.25 source. This is a source patch, not a prebuilt IPA.
Layer 225: 42 generated method descriptors, using the existing bundled constructor
table and account-scoped serialized RPC transport. Mutations wake update recovery.
No context-menu opening RPC is added; administration is selected from the existing
anchored menu. New screens use existing light/dark theme table/chrome functions.

## UI entry points
- Chat context menu → Administration: participants, administrator promotion/removal
  and rights, restriction/ban/unban, default permissions, own invite links, join requests.
  Existing Manage Members remains available for basic-group removals.
- Forum: add button creates topic; long press a topic to manage name, pin, close,
  General visibility, delete; move pin to top only when topic listing is complete.
- Chat Organization: long press folder to edit title, explicitly included/excluded
  peers, category filters, move to top, or delete; Saved tags row queries and renames
  reaction tags and searches tagged messages. Long press Saved by Chat entry to pin.
- Shared folder: export link (explicit group/channel peers), list/edit/revoke links,
  review new chats and join selected, hide update, leave folder and selected known chats.
- Links: username/public/private post and topic, invite preview/confirmation, shared
  folder selection, bot start confirmation, sticker pack installation confirmation,
  supported tg: equivalents. Non-Telegram URLs continue using existing external handler.
  Known Telegram hosts never use the external fallback once recognized.

## Limitations / device validation
No iOS SDK or device is available in the patch authoring environment. Linux portable
regression tests and exact schema checks passed; UIKit compilation, live RPC results,
60 FPS, and device interaction are not verified. The new generic encoder is not covered
by a runtime wire test in this environment. It refuses missing required fields and
unknown constructor/type pairs. Existing server rights are authoritative; a revoked
permission may result in a server error. Refresh before repeating uncertain mutations.

The implementation is an initial combined candidate, not full Layer 225 feature parity:
- Invite lists and join requests currently show first 100; basic groups have no server
  search, existing member removals remain in the original controller. Rights editors
  expose the individually supported schema flags but no timed restriction editor.
- Folder peers come from account-scoped known-dialog cache (unknown entries preserved).
  Sorting is move-to-top, not drag reorder. Saved tags are existing server tags; tag
  assignment/removal via reaction UI and pinned saved-source ordering are not added.
- Shared link peer replacement uses explicit folder groups/channels; leave suggestions
  are selectable only for cached peers. No paid-invite or Mini App support.
- Comment links show an in-app unsupported message; private links need known access
  hash. Sticker install confirms by title; no graphic preview. Other reserved Telegram
  routes are not all implemented. User profile vs chat routing preserves earlier behavior.
- Changes are not an official Telegram interface clone; screens are themed native lists.

Patch preserves 0.53.1.25 source preflight and backup semantics.
