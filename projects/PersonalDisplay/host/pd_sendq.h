// pd_sendq.h — PersonalDisplay v0.9.1 paced send scheduler (plain C99, host only, NO threads inside).
//
// Replaces v0.9.0 pacing where usleep() ran on the transmit queue and, worse, on the FEEDBACK thread (retransmits
// called paceWait inline, so a paced NACK repair could delay report/IDR/PING handling).
//   * one dedicated sender thread calls pd_sq_next(); only that thread ever sleeps
//   * bounded FRAME queue (PD_SQ_FRAMES), bounded REPAIR queue (PD_SQ_REPAIRS entries + aggregate byte budget + deadline)
//   * one token bucket (global wire rate, small burst) shared by new data and repairs; a second bucket limits repair rate
//   * fair mixing: after PD_SQ_FAIR new datagrams a pending repair is served (key-frame repairs every 2nd), repairs
//     are never starved by a long IDR and never starve new frames
//   * repairs are de-duplicated per frame with a chunk bitmap, expire at their deadline, and are dropped if the frame
//     they repair is no longer referenced
// Caller serialises access with a mutex (the scheduler itself is a plain state machine, deterministic under test).
#ifndef PD_SENDQ_H
#define PD_SENDQ_H
#include "pd_proto.h"
#include <math.h>

#define PD_SQ_FRAMES   4u
#define PD_SQ_REPAIRS  16u
#define PD_SQ_FAIR     3u
#define PD_SQ_BITMAP   ((PD_MAX_CHUNKS + 7u) / 8u)

typedef struct { double tokens, last, rate, burst; int init; } PDBucket;
static inline void pdb_set(PDBucket *b, double rate, double burst) { b->rate = rate; b->burst = burst; }
static inline void pdb_refill(PDBucket *b, double now) {
    if (!b->init) { b->init = 1; b->last = now; b->tokens = b->burst; return; }
    double dt = now - b->last; if (dt < 0) dt = 0;
    b->tokens += dt * b->rate; if (b->tokens > b->burst) b->tokens = b->burst; b->last = now;
}
static inline double pdb_deficit_s(const PDBucket *b, double bytes) { return b->tokens >= bytes ? 0.0 : (bytes - b->tokens) / (b->rate > 1.0 ? b->rate : 1.0); }

typedef struct { int used; uint32_t seq, len, next, total; uint64_t pts; uint8_t key; const uint8_t *data; void *owner; double enq; } PDSJob;
typedef struct {
    int used; uint32_t seq, len, pending, cursor; uint64_t pts; uint8_t key; const uint8_t *data; void *owner; double enq, deadline;
    uint8_t req[PD_SQ_BITMAP];
} PDSRep;
// PAYLOAD OWNERSHIP (v0.9.1 final): pd_sq_next() COPIES the finished wire datagram (header + payload/parity) into `pkt` while the queue still
// holds its reference to the frame, and only then releases that reference. `pay` points INTO `pkt`, never into the frame buffer, so the caller
// can never touch frame memory after the queue let go. v0.9.1-candidate1 returned a pointer into the frame and released first (use-after-free
// when no other reference was alive; it was masked only by the host txRing reference). Do not reintroduce a pointer into `data`.
typedef struct {
    PDVHdr h; const uint8_t *pay; uint32_t n; int repair; uint8_t pkt[PD_VHDR + PD_CHUNK]; uint32_t pktLen;
} PDSOut;

typedef struct {
    PDSJob f[PD_SQ_FRAMES]; unsigned fh, fn;
    PDSRep r[PD_SQ_REPAIRS]; size_t repairBytes, repairMaxBytes;
    PDBucket pace, rep; int pacing; unsigned sinceRep; uint32_t token;
    void (*retain)(void *), (*release)(void *);
    uint64_t newDg, repDg, repExpired, repOverflow, repDeduped, repBudgetDrop, frameFull, staleFlushed, repReleased;
} PDSendQ;

static inline uint32_t pd_dg_total(uint32_t len) { uint32_t c = pd_chunks(len); return c + (c + PD_GROUP - 1u) / PD_GROUP; }
// Map datagram ordinal d within a frame to (type, chunk idx): groups of PD_GROUP data chunks then one parity.
static inline void pd_dg_at(uint32_t len, uint32_t d, uint8_t *type, uint16_t *idx) {
    uint32_t c = pd_chunks(len), g = d / (PD_GROUP + 1u), w = d % (PD_GROUP + 1u), left = c - g * PD_GROUP, cnt = left < PD_GROUP ? left : PD_GROUP;
    if (w < cnt) { *type = PD_T_DATA; *idx = (uint16_t)(g * PD_GROUP + w); } else { *type = PD_T_PARITY; *idx = (uint16_t)(g * PD_GROUP); }
}

static inline void pd_sq_init(PDSendQ *q, uint32_t token, void (*retain)(void *), void (*release)(void *)) {
    memset(q, 0, sizeof *q); q->token = token; q->retain = retain; q->release = release; q->pacing = 1; q->repairMaxBytes = 256u * 1024u;
    pdb_set(&q->pace, 5e6, 4.0 * (PD_CHUNK + PD_VHDR)); pdb_set(&q->rep, 250000.0, 262144.0);
}
static inline void pd_sq_set_rates(PDSendQ *q, double paceBytesPerS, double repairBytesPerS) { q->pace.rate = paceBytesPerS; q->rep.rate = repairBytesPerS; }
static inline unsigned pd_sq_frames(const PDSendQ *q) { return q->fn; }

static inline void pd_sq_free_rep(PDSendQ *q, PDSRep *r) {
    if (!r->used) return;
    size_t b = (size_t)r->pending * PD_CHUNK; q->repairBytes = q->repairBytes > b ? q->repairBytes - b : 0;
    if (q->release) { q->release(r->owner); }
    q->repReleased++; memset(r, 0, sizeof *r);
}
static inline void pd_sq_clear(PDSendQ *q) {
    for (unsigned i = 0; i < PD_SQ_REPAIRS; i++) pd_sq_free_rep(q, &q->r[i]);
    while (q->fn) { PDSJob *j = &q->f[q->fh]; if (q->release) q->release(j->owner); memset(j, 0, sizeof *j); q->fh = (q->fh + 1) % PD_SQ_FRAMES; q->fn--; }
    q->repairBytes = 0;
}
// Take ownership of one reference to `owner` (released when the frame has been fully handed to the socket).
static inline int pd_sq_push_frame(PDSendQ *q, uint32_t seq, uint64_t pts, int key, const uint8_t *data, uint32_t len, void *owner, double now) {
    if (q->fn >= PD_SQ_FRAMES) { q->frameFull++; return 0; }
    PDSJob *j = &q->f[(q->fh + q->fn) % PD_SQ_FRAMES];
    *j = (PDSJob){ 1, seq, len, 0, pd_dg_total(len), pts, (uint8_t)key, data, owner, now }; q->fn++; return 1;
}
// Drop frames that have not started sending when the OLDEST waiting frame is older than maxAge. Delta frames behind a
// dropped frame are useless, so every not-yet-started frame goes; the caller must then force an IDR. Returns number dropped.
static inline unsigned pd_sq_flush_stale(PDSendQ *q, double now, double maxAge) {
    if (!q->fn) { return 0; }
    PDSJob *h = &q->f[q->fh];
    if (h->next != 0 || now - h->enq <= maxAge || h->key) return 0;
    unsigned n = 0;
    while (q->fn) { PDSJob *j = &q->f[q->fh]; if (j->next) break; if (q->release) q->release(j->owner); memset(j, 0, sizeof *j); q->fh = (q->fh + 1) % PD_SQ_FRAMES; q->fn--; n++; }
    q->staleFlushed += n; return n;
}
// Queue a NACK repair. Chunk ranges are {start,count} pairs (count 0xFFFF = to the end). `owner` is retained.
// Returns number of NEW chunks queued (0 = duplicate, expired, over budget or queue full).
static inline unsigned pd_sq_repair(PDSendQ *q, double now, double maxAge, uint32_t seq, uint64_t pts, int key, const uint8_t *data, uint32_t len, void *owner,
                                    double sentAt, const uint16_t *rg, unsigned np) {
    if (np == 0 || np > 16 || now - sentAt > maxAge) return 0;
    uint32_t c = pd_chunks(len); PDSRep *r = NULL, *freeSlot = NULL;
    for (unsigned i = 0; i < PD_SQ_REPAIRS; i++) { PDSRep *x = &q->r[i]; if (x->used && x->seq == seq) { r = x; break; } if (!x->used && !freeSlot) freeSlot = x; }
    int fresh = 0;
    if (!r) { if (!freeSlot) { q->repOverflow++; return 0; } r = freeSlot; memset(r, 0, sizeof *r); r->used = 1; r->seq = seq; r->len = len; r->pts = pts; r->key = (uint8_t)key; r->data = data; r->owner = owner; r->enq = now; fresh = 1; }
    double dl = sentAt + maxAge; double soft = now + 0.250; r->deadline = dl < soft ? dl : soft;
    unsigned added = 0;
    for (unsigned i = 0; i < np; i++) {
        uint32_t s = rg[2 * i], n = rg[2 * i + 1]; if (s >= c) continue; if (n == 0xFFFFu || n > c - s) n = c - s;
        for (uint32_t k = s; k < s + n; k++) {
            if (r->req[k >> 3] & (1u << (k & 7))) { q->repDeduped++; continue; }
            if (q->repairBytes + PD_CHUNK > q->repairMaxBytes) { q->repBudgetDrop++; goto done; }
            r->req[k >> 3] |= (uint8_t)(1u << (k & 7)); r->pending++; q->repairBytes += PD_CHUNK; added++;
        }
    }
done:
    if (fresh) { if (r->pending) { if (q->retain) q->retain(owner); } else memset(r, 0, sizeof *r); }
    return added;
}

static inline PDSRep *pd_sq_pick_rep(PDSendQ *q) {
    PDSRep *best = NULL;
    for (unsigned i = 0; i < PD_SQ_REPAIRS; i++) { PDSRep *x = &q->r[i]; if (!x->used || !x->pending) continue;
        if (!best || (x->key && !best->key) || (x->key == best->key && pd_seq_lt(x->seq, best->seq))) best = x; }
    return best;
}
static inline void pd_sq_fill(PDSendQ *q, PDSOut *o, uint32_t seq, uint32_t len, uint64_t pts, int key, int retx, uint8_t type, uint16_t idx, const uint8_t *data) {
    o->h = (PDVHdr){ q->token, seq, len, pts, idx, (uint16_t)pd_chunks(len), type, (uint8_t)((key ? PD_F_KEY : 0) | (retx ? PD_F_RETX : 0)) };
    o->repair = retx; pd_pack_vhdr(o->pkt, &o->h); o->pay = o->pkt + PD_VHDR;
    if (type == PD_T_PARITY) { pd_make_parity(data, len, idx / PD_GROUP, o->pkt + PD_VHDR); o->n = PD_CHUNK; }
    else { o->n = pd_chunk_len(len, idx); memcpy(o->pkt + PD_VHDR, data + (size_t)idx * PD_CHUNK, o->n); }
    o->pktLen = PD_VHDR + o->n;
}

// One scheduling decision. Returns 1 with *o filled (caller sends it, ignoring EAGAIN: loss is repaired by NACK), or 0 with
// *waitS = how long the sender thread may sleep (token deficit, or 50 ms when idle).
static inline int pd_sq_next(PDSendQ *q, double now, PDSOut *o, double *waitS) {
    for (unsigned i = 0; i < PD_SQ_REPAIRS; i++) { PDSRep *x = &q->r[i]; if (x->used && (now > x->deadline || !x->pending)) { if (now > x->deadline && x->pending) q->repExpired += x->pending; pd_sq_free_rep(q, x); } }
    pdb_refill(&q->pace, now); pdb_refill(&q->rep, now);
    int haveFrame = q->fn > 0; PDSRep *rep = pd_sq_pick_rep(q);
    const double need = PD_CHUNK + PD_VHDR; *waitS = 0.05;
    if (!haveFrame && !rep) return 0;
    if (q->pacing && q->pace.tokens < need) { *waitS = pdb_deficit_s(&q->pace, need); if (*waitS < 0.0002) *waitS = 0.0002; return 0; }
    int doRep = 0;
    if (rep && q->rep.tokens >= (double)PD_CHUNK) {
        unsigned fair = rep->key ? PD_SQ_FAIR / 2 : PD_SQ_FAIR;   // key-frame repairs are served twice as often
        if (!haveFrame || q->sinceRep >= (fair ? fair : 1u)) doRep = 1;
    }
    if (!doRep && !haveFrame) { *waitS = pdb_deficit_s(&q->rep, PD_CHUNK) + 0.0005; return 0; }
    if (doRep) {
        uint32_t c = pd_chunks(rep->len), k = rep->cursor;
        for (uint32_t n = 0; n < c; n++, k = (k + 1) % c) if (rep->req[k >> 3] & (1u << (k & 7))) break;
        rep->req[k >> 3] &= (uint8_t)~(1u << (k & 7)); rep->pending--; rep->cursor = (k + 1) % c;
        q->repairBytes = q->repairBytes > PD_CHUNK ? q->repairBytes - PD_CHUNK : 0;
        pd_sq_fill(q, o, rep->seq, rep->len, rep->pts, rep->key, 1, PD_T_DATA, (uint16_t)k, rep->data);
        if (q->pacing) { q->pace.tokens -= (double)(o->n + PD_VHDR); }
        q->rep.tokens -= (double)o->n; q->repDg++; q->sinceRep = 0;
        if (!rep->pending) pd_sq_free_rep(q, rep);
        return 1;
    }
    PDSJob *j = &q->f[q->fh]; uint8_t type; uint16_t idx; pd_dg_at(j->len, j->next, &type, &idx);
    pd_sq_fill(q, o, j->seq, j->len, j->pts, j->key, 0, type, idx, j->data);
    if (q->pacing) q->pace.tokens -= (double)(o->n + PD_VHDR);
    q->newDg++; q->sinceRep++;
    if (++j->next >= j->total) { if (q->release) q->release(j->owner); memset(j, 0, sizeof *j); q->fh = (q->fh + 1) % PD_SQ_FRAMES; q->fn--; }
    return 1;
}
#endif
