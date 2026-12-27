# TelegramLegacy — API Feature Expansion Roadmap

**Hujjat sanasi:** 2026-12-14  
**Stable baseline:** v0.52.6 (foydalanuvchi qurilmada ishlashini tasdiqlagan)  
**Target:** iPad 4 / A6X / ARMv7s / iOS 8.4.1  
**Build host:** Apple Silicon Mac, IpadDevKit, classic ld64  
**Qamrov:** v0.52.7–v0.55.0  
**Holat:** reja; quyidagi relizlar implementatsiya qilingan deb hisoblanmaydi.

## 1. Strategiya

TelegramLegacy rivojlanishi mavjud media subsystemlarini qayta-qayta yozishdan Telegram MTProto API imkoniyatlarini kengaytirishga o'tadi. Har bir reliz real foydalanuvchi funksiyasini, aniq texnik kamchilikni yoki zarur infratuzilma bosqichini hal qiladi. Ishlayotgan UI, transport, upload/download, cache va sessiya mexanizmlari regressiyasiz saqlanadi.

Oldingi suhbatdagi API auditida lokal schema Layer 225, 783 RPC metod va 1 573 konstruktor sifatida qayd etilgan. Bu sonlar ushbu hujjatni tuzishda yangidan mustaqil verifikatsiya qilinmagan; rasmiy layer va lokal schema tengligi har bir reliz preflightida qayta tekshiriladi. Schema mavjudligi funksional implementatsiya degani emas. Har bir feature uchun request serialization, response decoding, update/state handling, error handling, UI va runtime tekshiruvi kerak.

### Rasmiy manbalar

- https://core.telegram.org/api — client API hujjatlari
- https://core.telegram.org/schema — TL schema va layer
- https://core.telegram.org/schema/json — JSON schema
- https://core.telegram.org/methods — RPC metodlari
- https://core.telegram.org/schema/mtproto — MTProto schema
- https://core.telegram.org/api/files — fayl transfer protokoli
- https://core.telegram.org/api/bots — bot integratsiyasi
- https://core.telegram.org/api/end-to-end — Secret Chats

Metod nomlari quyida implementatsiya uchun boshlang'ich yo'nalish sifatida berilgan; constructor ID, flags, parametrlar, layer va javob turlari pinned schema bilan tekshirilishi shart.

## 2. Mavjud imkoniyatlar inventari

Oldingi source auditida quyidagilar mavjud deb qayd etilgan. Bu ro'yxat barcha edge case'lar ishlashini tasdiqlamaydi. Har bir relizdan oldin tegishli source fayllari qayta o'rganiladi.

| Subsystem | Mavjud asos | Rivojlanish qoidasi |
|---|---|---|
| Upload | Unified upload, coordinator, parallel/adaptive workers, checkpoint, retry, pause/resume/cancel, persistent Outbox, Upload Manager UI | Qayta yozmaslik; UI'dan boshqaruvni ajratish va aniq kamchiliklarni tuzatish |
| Media reuse | SHA-256 deduplication, persistent plist registry, cross-chat reuse, reference refresh, multiple sources | Shared transfer deb mavjud funksiyani qayta sotmaslik; faqat tasdiqlangan gap'ni tuzatish |
| Download | Parallel/adaptive download, checkpoints, DC migration, FLOOD_WAIT, memory pressure handling | Mavjud engine'ni saqlash |
| Streaming | HTTP Range lokal server, streaming reference refresh, MP4 index, playback fallback | Integratsiya va regression tekshiruvi |
| Network | Persistent connection, MTProto encryption, RPC | Yangi transport engine yozmaslik |
| Storage | SQLite local cache, photo RAM cache, storage management | Message-level indexing va migration zarur bo'lsa kengaytirish |
| Sync | Incremental update recovery, dialog/history cache | Persistent state va account isolation gap'larini tekshirish |
| Messaging | Text, rich text, reply/edit/forward, reactions, pinned messages, discussion threads, drafts, chat search | Yangi API funksiyalarini shu asosga integratsiya qilish |
| Account/UI | Login, 2FA, active sessions, privacy, blocked users, account management, themes | Ishlayotgan funksiyalarni saqlash |
| Playback | AVFoundation, FFmpeg remux, native video, audio session | A6X cheklovlari doirasida ishlash |

## 3. Release map

| Versiya | Reliz | Asosiy natija |
|---|---|---|
| 0.52.7 | Upload Engine Finalization | Mustaqil manager, katta fayllar, warning fix |
| 0.52.8 | Bot Interaction Engine | Bot tugmalari va callback |
| 0.52.9 | Advanced Messaging | Polls, quizzes, scheduled messages |
| 0.53.0 | Chat Organization | Folders, Saved Messages 2.0 |
| 0.53.1 | Forum Engine | Forum topics |
| 0.53.2 | Inline Bot Engine | Inline queries va GIF search |
| 0.53.3 | Group & Channel Management | Participants, permissions, invite links |
| 0.53.4 | Advanced Search | Global search va filters |
| 0.53.5 | Message Database | Indexed history va offline search |
| 0.53.6 | Modern Media | Custom emoji, spoilers, saved GIFs |
| 0.53.7 | Smart Messaging | Translation, transcription, checklists |
| 0.53.8 | Contacts & Location | Contacts, location sharing |
| 0.53.9 | Stories Engine | Story viewer va publishing |
| 0.54.0 | Modern Telegram Client | Integratsiya milestone |
| 0.54.1 | Synchronization | Persistent state va channel recovery |
| 0.54.2 | Notifications | APNs feasibility va notification management |
| 0.54.3 | Secret Chats | E2E encryption |
| 0.54.4 | Telegram Premium | Mos Premium imkoniyatlari |
| 0.54.5 | Telegram Business | Business funksiyalari |
| 0.54.6 | Mini Apps | Legacy WebKit feasibility |
| 0.54.7 | Voice Calls | Real-time audio feasibility |
| 0.54.8 | Video & Group Calls | Real-time communication feasibility |
| 0.54.9 | Security & Performance | To'liq audit |
| 0.55.0 | Next Generation | Barqaror funksional milestone |

## 4. Phase I — Media finalization va yangi messaging imkoniyatlari

### v0.52.7 — Upload Engine Finalization

**Baseline:** v0.52.6. Alohida v0.52.6.1 chiqarmaslik; ogohlantirishlarni shu relizda tuzatish.

- `TGConversationController.m` ichidagi Outbox/job boshqaruvini mustaqil `TGUploadManager` moduliga ajratish; UI notification va snapshot orqali ishlaydi. Mavjud `TGSendService` saqlanadi.
- Account-aware recovery: `dispatch_once` orqali bir martalik global restore o'rniga account lifecycle bilan bog'langan restore; har bir job immutable account/session identity va disk path'ga ega bo'ladi.
- Global 8 job limitini account-aware scheduling bilan qayta ko'rish; device-wide resurs limiti ham saqlanadi.
- `TGUploadWire.h` dagi oldingi auditda qayd etilgan 100 MiB fayl limitini tekshirish. Birinchi sinov targeti 512 MiB, keyingi target 2 GiB; ikkalasi ham kafolatlangan imkoniyat emas. Server part limitlari, `upload.saveFilePart`, `upload.saveBigFilePart`, disk staging, checkpoint bitmap, 64-bit file offsets, ARM32 overflow va RAM budget tekshiriladi. Butun fayl RAMga yuklanmasin. Premium limitlar alohida eligibility bilan ishlanadi.
- Album progress'ni haqiqiy baytlar asosida hisoblash; reused media uchun transfer va logical progress alohida ko'rsatiladi.
- Automatic album reference recovery: faqat aniq server rejection holatida bounded retry, avvalgi random ID'lar saqlanadi; noaniq natijada avtomatik takrorlanmaydi.
- Fast hash cache faqat o'zgarmagan ishonchli staged fayl uchun; shubhada streaming SHA-256. In-flight deduplication faqat mavjud serial coordinator auditi real gap ko'rsatsa qo'shiladi.
- Upload speed, ETA va transfer statistikasi real ACK/byte hisobidan; qiymatlar taxminiy bo'lsa belgilash.

**Build hardening (v0.52.6 logidagi 8 warning):**

| Warning | Yechim |
|---|---|
| TGAppearance.m — 2 ta CGFloat → BOOL | Explicit boolean conversion, mavjud settings semantics tekshiruvi |
| TGConversationController.m — 4 ta category/incomplete implementation | Tegishli category declaration yoki primary class implementatsiyasini tartibga keltirish |
| FFmpeg — 1 ta PIE disabled | Project-local PIC-compatible ARMv7s FFmpeg rebuild, eski konfiguratsiyani saqlash, `otool -hv` orqali MH_PIE tekshiruvi |
| TAR — 1 ta Apple provenance xattr | Mos archive options, bundle checksum va resurslar saqlanishini tekshirish |

`-Wno-*` yoki `-no_pie` bilan muammoni yashirmaslik. FFmpeg source/configuration mavjud bo'lmasa blocker sifatida yozish; shared toolchain'ga tegmaslik.

**Acceptance:** 100 MiB chegarasidan katta test fayli, pause/resume, app relaunch, account switch, album recovery, oddiy media reuse, RAM/disk monitoring, 6 compiler warning bartaraf etilishi, PIE tekshiruvi va tar metadata regressiyasi. iOS background suspension sabab uzluksiz background transfer va'da qilinmaydi.

### v0.52.8 — Bot Interaction Engine

- Incoming `reply_markup` decode: inline keyboard, reply keyboard, URL, callback, request contact/location kabi tugmalarni turlariga qarab ko'rsatish.
- `messages.getBotCallbackAnswer`, `messages.startBot`; bot commands va menu uchun tegishli bot metadata.
- Callback alert/toast, pending state, timeout, spam-tap prevention; xavfli URL va maxfiy ma'lumot ulashish oldidan tasdiq.
- Mini Apps va inline search bu relizga kirmaydi; ular keyingi bosqichlarda.
- **Acceptance:** oddiy callback, URL, reply keyboard, bot command, expired callback, offline/error, unsupported button fallback.

### v0.52.9 — Advanced Messaging

- Polls va quizzes: `inputMediaPoll`, `messages.sendMedia`, `messages.sendVote`, poll result updates; anonymous/public, multiple choice va quiz turlari schema ruxsatiga muvofiq.
- Scheduled messages: `schedule_date`, `messages.getScheduledHistory`, `messages.sendScheduledMessages`, `messages.deleteScheduledMessages`; edit/cancel va timezone handling.
- Poll renderer, composer, result refresh; scheduled queue UI. Mavjud Outbox bilan server schedule state'ni aralashtirmaslik.
- **Acceptance:** poll yaratish, ovoz berish, result sync, quiz, schedule/edit/cancel, server permission va invalid date xatolari.

## 5. Phase II — Telegram API Feature Expansion

### v0.53.0 — Chat Organization

- Custom chat folders: `messages.getDialogFilters`, `messages.updateDialogFilter`, filter ordering va inclusion/exclusion rules.
- Shared chat folders: `chatlists` namespace, invite preview/join va ruxsatlar; schema auditidan keyin.
- Saved Messages 2.0: saved dialogs, peer-based navigation va tegishli `messages.getSavedDialogs` / `messages.getSavedHistory` integratsiyasi.
- Archive va existing chat cache saqlanadi.
- **Acceptance:** folder create/edit/delete/reorder, archive bilan moslik, server sync, saved dialog navigation, account switching.

### v0.53.1 — Forum Engine

- Forum topic list, topic history va topic-specific message routing; `channels.getForumTopics`, `channels.getForumTopicsByID` va tegishli create/edit/delete metodlarini pinned schema bilan tekshirish.
- General topic, closed/hidden topic, unread/read state, topic reply va deep link.
- Existing discussion threads va forum topics'ni alohida semantika bilan boshqarish.
- **Acceptance:** topic navigation, read/send, permissions, closed topic, topic update va pagination.

### v0.53.2 — Inline Bot Engine

- `messages.getInlineBotResults`, `messages.sendInlineBotResult`; @bot query composer, result pagination, debounce/cancellation.
- GIF search, thumbnail preview, mavjud media player/cache reuse.
- Query context va location request uchun ruxsat; bot natijalarida unsupported type fallback.
- **Acceptance:** inline query, pagination, GIF/result send, stale query, bot timeout va account isolation.

### v0.53.3 — Group & Channel Management

- Participants va admin rights: `channels.getParticipants`, `channels.editAdmin`, `channels.editBanned` va basic group equivalents.
- Invite links: `messages.exportChatInvite`, `messages.getExportedChatInvites`, edit/revoke; join requests va permission checks.
- Group/channel settings, ownership-related actions faqat API ruxsati va aniq tasdiq bilan. Channel statistics mavjud huquq bo'lsa keyingi kengaytma.
- **Acceptance:** member list pagination, admin/member rights, invite create/revoke, banned participant, insufficient permissions.

### v0.53.4 — Advanced Search

- `messages.searchGlobal`, `messages.search`, media/date/sender filters; mavjud chat search'ni qayta yozmaslik.
- Pagination, debounced query, cancellation, result navigation va server-side filter semantics.
- **Acceptance:** global text/media search, filters, pagination, empty result, chatga jump, offline fallback (mavjud cache chegarasida).

### v0.53.5 — Message Database

- `TGLocalCache.m` dagi snapshot BLOB asosini audit qilish; individual message records va account/peer/message composite keys.
- SQLite transaction, schema version, idempotent migration, pagination, bounded retention; eski cache rollback uchun saqlanadi.
- Offline search: iOS 8 SQLite'da FTS mavjudligini tekshirish; bo'lmasa mos fallback index. Unicode va Uzbek/Cyrillic qidiruv testlari.
- Async operatsiyalar account identity'ni enqueue vaqtida oladi. Universal media cache va registry migratsiyasi faqat zarur bo'lsa, alohida xavfsiz transaction bilan.
- **Acceptance:** eski cache migration, offline history/search, edit/delete reconciliation, corrupt DB recovery, disk limits, multi-account isolation.

### v0.53.6 — Modern Media

- Custom emoji metadata va rendering: `messages.getCustomEmojiDocuments`; A6X uchun bounded decoded cache, unsupported animation uchun statik fallback.
- Media spoiler display/reveal va sending flags; thumbnail orqali spoiler oshkor bo'lmasligi.
- Saved GIFs: `messages.getSavedGifs`, `messages.saveGif`; mavjud GIF search bilan integratsiya.
- Oddiy download reference recovery, CDN va video quality variantlari bo'yicha oldingi audit gap'larini qayta tekshirish; xavfsiz, mos bo'lganlarini integratsiya qilish.
- **Acceptance:** emoji display, spoiler reveal/send, GIF save/remove, memory pressure, media fallback.

### v0.53.7 — Smart Messaging

- `messages.translateText`, `messages.transcribeAudio` va checklist media/update metodlari (pinned schema bo'yicha).
- Server availability, Premium entitlement, chat rights va privacy cheklovlarini hurmat qilish; lokal AI engine va'da qilinmaydi.
- Translation original text'ni almashtirmaydi; transcription pending/failure holatlari; checklist task update reconciliation.
- **Acceptance:** tarjima, transcription availability/error, checklist create/toggle, concurrent updates, permission denial.

### v0.53.8 — Contacts & Location

- `contacts.getContacts`, `contacts.importContacts`, add/delete va contact sharing (`inputMediaContact`).
- Static location sharing (`inputMediaGeoPoint`), live location imkoniyati iOS 8 background/location permission feasibility bilan.
- Contacts import opt-in; butun address book'ni yashirin upload qilmaslik. Location permission va sharing duration aniq ko'rsatiladi.
- **Acceptance:** contact list/add/delete/share, denied access, static location, live location stop/expiry (agar implementatsiya qilinsa).

### v0.53.9 — Stories Engine

- `stories.getAllStories`, `stories.getPeerStories`, `stories.getStoriesByID`, `stories.sendStory`, read/view updates.
- Viewer, prefetch va bounded decode, publishing preview, audience/privacy, expiry; mavjud upload engine reuse.
- Story albums va advanced editing schema va device feasibility bo'yicha keyingi kengaytma; unsupported media fallback.
- **Acceptance:** viewer/pagination, expiration, privacy, upload/publish/delete, offline/error, RAM pressure.

### v0.54.0 — Modern Telegram Client milestone

- v0.52.7–v0.53.9 funksiyalarini birlashtirish; navigation consistency, account switching, update handling, storage migration va security regression.
- Yagona transfer UI yoki resource coordination faqat audit bilan tasdiqlangan amaliy muammo bo'lsa; mavjud managerlarni qayta yozish shart emas.
- **Acceptance:** to'liq device regression matrix, known limitations, reproducible build, rollback va release notes.

## 6. Phase III — Core, Security va Communication

### v0.54.1 — Synchronization

- Mavjud incremental sync'ni saqlash; `updates.getState`, `updates.getDifference`, `updates.getChannelDifference` execution path'larini audit qilish.
- Account-scoped persistent pts/qts/date/seq va channel pts; transactional state/message commit, gap recovery, bounded retry.
- **Acceptance:** offline interval, missed update, channel gap, process kill/relaunch, account switch, no duplicate messages.

### v0.54.2 — Notifications

- APNs feasibility: provisioning, entitlements, topic/device token, Telegram `account.registerDevice` va unregister flow; iOS 8 va jailbreak cheklovlari.
- Chat notification settings, local alerts va badge consistency; foreground update'ni push bilan chalkashtirmaslik.
- APNs ishlashi server va signing talablariga bog'liq; doimiy background socket yoki push kafolatlanmaydi.
- **Acceptance:** permission settings, token lifecycle, logout cleanup, notification privacy va device test; APNs blocker bo'lsa hujjatlashtirish.

### v0.54.3 — Secret Chats

- Telegram E2E protocol: `messages.requestEncryption`, `messages.acceptEncryption`, `messages.sendEncrypted` va tegishli encrypted updates; layer/sequence/key exchange, rekey, replay protection, TTL.
- Key verification UI, secure storage, per-device semantics; oddiy MTProto chat bilan aralashtirmaslik. Test vectors va mustaqil security review release gate.
- **Acceptance:** interoperability, key verification, replay/invalid packet rejection, rekey, TTL, logout/key cleanup. Review o'tmaguncha secure production feature deb e'lon qilinmaydi.

### v0.54.4 — Telegram Premium

- Account entitlement va server config'ni o'qish; mos Premium media, emoji va boshqa UI features'ni integratsiya qilish.
- Payment/subscription, upload limit va entitlement'ni chetlab o'tmaslik; iOS 8 payment flow feasibility alohida.
- **Acceptance:** Premium/non-Premium hisoblar, entitlement change, server rejection, unsupported feature fallback.

### v0.54.5 — Telegram Business

- Business hours/location, quick replies, greeting/away settings va business bot capabilities'ni amaldagi schema/entitlement bo'yicha inventarizatsiya qilish.
- Server-side rules, permissions va account-specific storage; mavjud composer reuse.
- **Acceptance:** supported settings read/edit, quick reply, entitlement denial, account switch, server synchronization.

### v0.54.6 — Mini Apps

- `messages.requestWebView` va tegishli lifecycle metodlarini audit qilish; iOS 8 WebKit JS/TLS/bridge compatibility prototipi.
- Trusted origin validation, navigation policy, bridge message validation, explicit permission va no arbitrary native execution.
- Modern web features mavjud bo'lmasa unsupported/fallback UI; TLS/security tekshiruvlarini o'chirmaslik.
- **Acceptance:** supported test Mini App, close/cancel, origin isolation, malformed bridge rejection; compatibility failure release blocker sifatida qayd etiladi.

### v0.54.7 — Voice Calls

- `phone.requestCall`, `phone.acceptCall`, `phone.confirmCall`, `phone.discardCall` va call updates; signaling API bilan real media transportni alohida baholash.
- A6X/iOS 8 uchun mos real-time library, encryption, audio codec, AVAudioSession, NAT traversal va latency feasibility.
- **Acceptance:** interoperable call prototype, encryption verification, audio route, disconnect, latency/RAM/CPU benchmark. Ishlamasa feasibility report, soxta call UI emas.

### v0.54.8 — Video & Group Calls

- `phone` namespace video/group call signaling, real-time video transport va codec hardware support auditi.
- Group call join/leave, permissions, bandwidth adaptation; avval audio baseline, keyin video feasibility.
- **Acceptance:** supported prototype, actual device CPU/RAM/thermal measurements, interoperability va security. iOS 8 uchun to'liq support kafolatlanmaydi.

### v0.54.9 — Security & Performance

- MTProto packet parsing, auth key storage, session handling, account isolation, SQLite migration, file path validation, archive/deployment integrity va network error audit.
- ARM32 integer overflow, memory leak, use-after-free, UI main-thread blocking, large file memory/disk, resource pressure.
- PIE, signing, entitlements va classic linker output verification; dependency provenance va version inventory.
- **Acceptance:** critical regressiyalar yopilgan yoki ochiq blocker sifatida qayd etilgan, reproducible test logs, device profiling, rollback test.

### v0.55.0 — TelegramLegacy Next Generation

- Faqat acceptance gate'dan o'tgan funksiyalarni stable release'ga birlashtirish; feasibility-only funksiyalarni eksperimental/unsupported sifatida ko'rsatish.
- API coverage matrix, full source snapshot, patch chain, installer, migration docs, known limitations va regression evidence.
- **Acceptance:** real iPad launch/login, messaging, media, bot, folders/forum, search, storage/sync va tasdiqlangan boshqa feature'lar uchun release matrix; backup/rollback va source reproducibility.

## 7. Qoldirilgan API yo'nalishlari va scope nazorati

Payments, Stars, gifts, collectible usernames, passkeys, QR login, advanced channel statistics, story albums, stream-upload, CDN transport va multiple video qualities kabi yo'nalishlar qo'shimcha audit backlog'ida. Ularni yuqoridagi relizlarga majburan qo'shish shart emas. Mavjudligi, API eligibility, xavfsizlik, iOS 8 feasibility va foydalanuvchi qiymati tekshirilgandan keyin alohida scope tasdiqlanadi. API metodlarining hammasini implementatsiya qilish maqsad emas: ayrimlari bot/server-only, privileged yoki qurilmaga mos emas.

## 8. API coverage audit metodikasi

1. Rasmiy schema'ni sanasi, layer va SHA-256 bilan pin qilish; lokal `Schema/api.json`, `Schema/errors.json`, `Schema/mtproto.json` bilan solishtirish.
2. Namespace/method/constructor ID va flags diff; generated headers bilan moslik.
3. Source scan: `App`, `Core`, `Storage`, `UI`, generated headers, tests. Method nomi yoki numeric constructor topilishi faqat dastlabki signal.
4. Har bir feature uchun call path: UI/entrypoint → serializer → RPC → decoder → state/update → UI. Error/retry/account boundaries tekshiriladi.
5. Coverage holatlari: `SCHEMA_ONLY`, `WIRE_ONLY`, `PARTIAL`, `IMPLEMENTED_UNTESTED`, `DEVICE_PASS`, `UNSUPPORTED`, `BLOCKED`. Noma'lumni `MISSING` deb e'lon qilmaslik.
6. Har reliz oldidan gap matrix: mavjud funksiya, aniq fayl/symbol, kuzatilgan kamchilik, proposed change, acceptance test. Dublikat feature rejalari olib tashlanadi.
7. Coverage foizi faqat denominator va evidence aniq bo'lsa beriladi.

## 9. Doimiy engineering va deployment talablari

- Stable baseline `VERSION` va source hash bilan pin qilinadi. Har patch uchun forward/reverse apply check; source backup, migration backup va application rollback.
- Universal `install.sh` versiyani `VERSION`dan dinamik oladi; `BUILD_NUMBER` strategiyasi monotonic va plist bilan mos bo'lishi tekshiriladi. v0.52.6 dagi hardcoded version mismatch qaytarilmasin.
- iOS 8.4.1 SDK, ARMv7s, minimum OS 8.0, classic ld64, project-local OpenSSL/FFmpeg/WebP/Opus/Ogg. Mavjud dependency'lar tekshiriladi, keraksiz qayta yuklanmaydi.
- Explicit source manifest; `Core/RPC/rpc_auth.c` ishlatiladi, legacy `Core/RPC/rpc.c` bir vaqtda link qilinmaydi (oldingi duplicate symbol xatosi). Yangi module qo'shilsa manifest yangilanadi.
- Generated headers va bundle template version/provenance tekshiriladi; eski noto'g'ri template ishlatilmaydi.
- Bash syntax, host regression tests, ARMv7s build, link, `ldid` entitlements, Mach-O flags, plist va dependency validation alohida gate.
- OpenSSH legacy options faqat device connection uchun scoped; multiplexing, disk space preflight, staged upload, remote checksum, TelegramLegacy-only replacement va rollback.
- Global `uicache`, SpringBoard restart/respring, PersonalDisplay, shared toolchain va boshqa ilovalarga o'zgartirish taqiqlanadi. Login, Keychain, chat cache va user data o'chirilmaydi.
- Runtime crash automatic rollback mavjud bo'lmasa, manual rollback aniq yoziladi. Build PASS device runtime PASS degani emas.
- iOS 8/A6X/1 GB RAM sharoitida streaming I/O, bounded caches/workers, main-thread responsiveness; real device profiling asosida limit tanlash.

## 10. Release package standarti

```text
TelegramLegacy-vX.Y.Z-Patch/
├── install.sh
├── apply.sh
├── TelegramLegacy-vX.Y.Z.patch
├── CHANGELOG.md
├── README.md
├── Tests/
└── Docs/
    ├── RELEASE-NOTES.md
    ├── EXPERIENCE-LOG.md
    └── API-COVERAGE.md
```

`install.sh` ishlayotgan lokal konfiguratsiyani ko'r-ko'rona almashtirmaydi. Paketda installer yangilanishi kerak bo'lsa diff, backup va compatibility check bo'ladi. `apply.sh` exact baseline'ni tekshiradi, muvaffaqiyatsiz build/deploy holatida source va app holatini aniq qayd etadi. Experience Log'da real terminal xatolari, sabab, fix va tasdiqlangan natijalar saqlanadi.

## 11. Release gate va regression matrix

| Gate | Evidence |
|---|---|
| Source audit | File/symbol va gap matrix |
| Schema compatibility | Pinned layer, constructor/flags diff |
| Patch integrity | Forward/reverse check va hashes |
| Host tests | Test output, faqat bajarilgan test PASS |
| Build/link/sign | ARMv7s, classic ld64, entitlements, plist, PIE status |
| Deployment | Remote checksum, backup, atomic replacement |
| Device runtime | Launch, login/session, feature-specific tests |
| Regression | Text, media upload/download, streaming, reuse/recovery, UI, account switch |
| Failure recovery | Network failure, disk full, retry, migration/rollback |
| Documentation | Changelog, limitations, Experience Log, API coverage |

Holatlar: `PASS`, `FAIL`, `NOT TESTED`, `BLOCKED`, `NOT APPLICABLE`. Foydalanuvchining v0.52.6 ishlagani haqidagi tasdig'i umumiy baseline tasdig'i; barcha individual feature testlari avtomatik PASS emas. Keyingi relizga o'tishdan oldin kritik regressionlar hal qilinadi. Kichik warning/feature improvement alohida patch talab qilmasa navbatdagi relizga birlashtiriladi.

## 12. Hujjat chegarasi

Bu roadmap suhbatdagi so'nggi API auditini va kelishilgan reliz rejasini to'liqroq texnik specification shakliga keltiradi. Ushbu hujjat yaratishda yangi full-source/API diff yoki real iPad testi bajarilmagan. Oldingi audit topilmalari har bir relizdan oldin amaldagi source bilan qayta tasdiqlanishi kerak. Acceptance mezonlari va feasibility gate'lari rejalashtirish uchun kengaytirildi; ular implementatsiya natijasi emas. Source yoki installer o'zgartirilmagan.

**Asosiy prinsip:** mavjud funksiyani qayta yaratish emas — uning real cheklovini aniqlash yoki Telegram API'dan hali integratsiya qilinmagan imkoniyatni qo'shish.
