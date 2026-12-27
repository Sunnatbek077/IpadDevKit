// pd_proto.h — PersonalDisplay v0.9.1 portable transport core (plain C99). Wire protocol stays v3;
// v0.9.1 adds OPTIONAL extensions negotiated by PD_C_HELLO (old peers ignore unknown control types).
//
// Shared verbatim by host/ (macOS) and ipad/ (iOS 8, ARMv7s). It has NO Apple
// dependencies so the reassembly / NACK / resync logic is unit-testable on any
// machine (see tests/sim.c). Keep host/pd_proto.h and ipad/pd_proto.h identical.
//
// Contents:
//   1. Wire constants and big-endian pack/unpack
//   2. PDHist  — fixed-size log histogram (p50/p95/p99/max, no allocation)
//   3. PDReasm — receiver: out-of-order UDP reassembly, XOR-FEC, selective NACK,
//                loss deadlines, key-frame resync, bounded memory
//   4. PDTxRing — sender: bounded retransmit store
#ifndef PD_PROTO_H
#define PD_PROTO_H

#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

// ---------------------------------------------------------------- 1. wire ---
#define PD3_TCP_MAGIC   0x50443354u  // 'PD3T' host->iPad first word, TCP video
#define PD3_UDP_MAGIC   0x50443355u  // 'PD3U' host->iPad first word, UDP video
#define PD3_ACCEPT      0x50443341u  // 'PD3A' iPad->host handshake reply
#define PD3_VMAGIC      0x50445633u  // 'PDV3' UDP video datagram
#define PD3_FMAGIC      0x50444633u  // 'PDF3' UDP feedback datagram (iPad->host)
#define PD_CHUNK        1200u        // payload bytes per datagram
#define PD_GROUP        5u           // data chunks per XOR parity chunk
#define PD_VHDR         32u          // video datagram header bytes
#define PD_FHDR         16u          // feedback datagram header bytes
#define PD_MAX_FRAME    (2u*1024u*1024u)
#define PD_MAX_CHUNKS   ((PD_MAX_FRAME+PD_CHUNK-1u)/PD_CHUNK)

#define PD_T_DATA       0u
#define PD_T_PARITY     1u
#define PD_F_KEY        1u
#define PD_F_RETX       2u

// control / feedback message types (TCP: 16-byte header {type,len,a,b}; UDP: PDF3)
#define PD_C_REPORT     2u
#define PD_C_IDR        3u
#define PD_C_FRAME      4u   // TCP mode only: a=seq, payload = u64 pts + frame
#define PD_C_PING       5u
#define PD_C_BYE        6u
#define PD_C_NACK       7u   // UDP feedback only
#define PD_TCP_MAX_MSG  (PD_MAX_FRAME+64u)

// ---- v0.9.1 extension negotiation -------------------------------------------------------------
// PD_C_HELLO payload (big-endian u32 words): 0 caps, 1 version (major<<16|minor<<8|patch), 2 generation,
// 3 flags (host->iPad: bit0 = prefer async decode, bit1 = force sync decode), 4..7 session token (host->iPad; 16 bytes).
// iPad replies with its own HELLO (caps = what it implements; token words zero). A feature is active only when
// present in BOTH sets. No reply within the host's grace period => peer is treated as legacy v0.9.0.
#define PD_CAP_REPORT2   0x01u   // 28-word receiver reports
#define PD_CAP_IDR2      0x02u   // IDR request carries recovery epoch + attempt (16 bytes)
#define PD_CAP_AUX       0x04u   // session-bound input/aux channel v2 on TCP 8767 (touch + cursor sideband)
#define PD_CAP_CURSOR    0x08u   // native cursor overlay (requires PD_CAP_AUX)
#define PD_CAP_ASYNCDEC  0x10u   // iPad can decode asynchronously
#define PD_CAP_ALL       (PD_CAP_REPORT2|PD_CAP_IDR2|PD_CAP_AUX|PD_CAP_CURSOR|PD_CAP_ASYNCDEC)
#define PD_HELLO_WORDS   8u
#define PD_HF_ASYNC      1u
#define PD_HF_SYNC       2u
#define PD_VERSION_NUM   ((0u<<16)|(9u<<8)|1u)

// ---- aux channel v2 (TCP 8767). iPad->host keeps the 24-byte touch packet {EVENT,type,x,y,dx,dy}; type 11 = heartbeat.
// Host->iPad messages: {u32 PD_AUX_MAGIC, u16 type, u16 len, payload[len]}, len <= PD_AUX_MAX.
#define PD_TOUCH2_MAGIC 0x50445432u  // 'PDT2' opening word (host->iPad) followed by 16-byte session token
#define PD_AUX_MAGIC    0x50444138u  // 'PDA8'
#define PD_AUX_MAX      16400u
#define PD_AX_PING      1u   // payload: u32 hostMonoMs
#define PD_AX_CURPOS    2u   // payload: see PDCurPos (20 bytes)
#define PD_AX_CURSHAPE  3u   // payload: 20-byte header + RGBA8 premultiplied bitmap (w*h*4)
#define PD_AX_CURSTATE  4u   // payload: u32 epoch, u32 flags (bit0 overlay-requested, bit1 baked-cursor-on)
#define PD_AX_CURMAX_PX 64u
#define PD_TOUCH_HEARTBEAT 11u

#define PD_C_HELLO      8u   // v0.9.1 extension negotiation, both directions, TCP control (see PDHello)
#define PD_REPORT_WORDS    20u   // legacy v0.9.0 report size
#define PD_REPORT_WORDS_V2 28u   // v0.9.1 report: words 20..27 are cumulative/robust (see below)
// Receiver report word map (big-endian u32, ~every 250 ms):
//  0 intervalMs   1 framesCompleted  2 framesLost   3 chunksExpected  4 fecRecovered   5 retxRecovered
//  6 nacksSent    7 reasmP95Us(delta frames only)   8 decodeAvgUs  9 decodeP95Us  10 decodeMaxUs
// 11 presentedFrames 12 presentGapP99Us 13 decodeQueueMax 14 rxBytes 15 echoSeq 16 echoHoldUs
// 17 lastSeq      18 needKey         19 arrivalToDrawP95Us
// v2 (only when both peers negotiated PD_CAP_REPORT2; legacy hosts read the first 20 words and ignore the rest):
// 20 reportSeq (wraps)  21 uptimeMs (receiver monotonic since session start)  22 cumPresented  23 cumCompleted
// 24 cumLost  25 activeGapP99Us (presented gaps while the SOURCE cadence was active only)  26 stallEvents (draw gap exceeded
// source PTS gap by >33 ms)  27 vsyncMissed. Cumulative words let the host account correctly across lost/reordered reports.

static inline void pd_p32(uint8_t *p,uint32_t v){p[0]=(uint8_t)(v>>24);p[1]=(uint8_t)(v>>16);p[2]=(uint8_t)(v>>8);p[3]=(uint8_t)v;}
static inline uint32_t pd_g32(const uint8_t *p){return ((uint32_t)p[0]<<24)|((uint32_t)p[1]<<16)|((uint32_t)p[2]<<8)|p[3];}
static inline void pd_p16(uint8_t *p,uint32_t v){p[0]=(uint8_t)(v>>8);p[1]=(uint8_t)v;}
static inline uint32_t pd_g16(const uint8_t *p){return ((uint32_t)p[0]<<8)|p[1];}
static inline int pd_seq_lt(uint32_t a,uint32_t b){return (int32_t)(a-b)<0;}

typedef struct { uint32_t token,seq,len; uint64_t pts; uint16_t idx,count; uint8_t type,flags; } PDVHdr;

static inline void pd_pack_vhdr(uint8_t *o,const PDVHdr *h){
    pd_p32(o,PD3_VMAGIC);pd_p32(o+4,h->token);pd_p32(o+8,h->seq);
    pd_p32(o+12,(uint32_t)(h->pts>>32));pd_p32(o+16,(uint32_t)h->pts);
    pd_p32(o+20,h->len);pd_p16(o+24,h->idx);pd_p16(o+26,h->count);
    o[28]=h->type;o[29]=h->flags;o[30]=0;o[31]=0;
}
static inline int pd_unpack_vhdr(const uint8_t *p,size_t n,PDVHdr *h){
    if(n<PD_VHDR||pd_g32(p)!=PD3_VMAGIC)return 0;
    h->token=pd_g32(p+4);h->seq=pd_g32(p+8);
    h->pts=((uint64_t)pd_g32(p+12)<<32)|pd_g32(p+16);
    h->len=pd_g32(p+20);h->idx=(uint16_t)pd_g16(p+24);h->count=(uint16_t)pd_g16(p+26);
    h->type=p[28];h->flags=p[29];return 1;
}
static inline uint32_t pd_chunks(uint32_t len){return (len+PD_CHUNK-1u)/PD_CHUNK;}
static inline uint32_t pd_chunk_len(uint32_t len,uint32_t idx){uint32_t off=idx*PD_CHUNK;return off>=len?0:(len-off<PD_CHUNK?len-off:PD_CHUNK);}
// XOR parity of group g (zero-padded final chunk).
static inline void pd_make_parity(const uint8_t *frame,uint32_t len,uint32_t g,uint8_t *out){
    uint32_t c=pd_chunks(len),first=g*PD_GROUP,end=first+PD_GROUP<c?first+PD_GROUP:c;
    memset(out,0,PD_CHUNK);
    for(uint32_t k=first;k<end;k++){uint32_t n=pd_chunk_len(len,k);const uint8_t *s=frame+(size_t)k*PD_CHUNK;for(uint32_t j=0;j<n;j++)out[j]^=s[j];}
}

// -------------------------------------------------------------- 2. PDHist ---
// 4 buckets per octave from 0.05 ms; ~19% resolution up to ~11 s. 72 buckets.
#define PD_HB 72
typedef struct { uint32_t b[PD_HB]; uint32_t n; double sum,max; } PDHist;
static inline void pdh_clear(PDHist *h){memset(h,0,sizeof *h);}
static inline int pdh_bucket(double ms){if(!(ms>0.05))return 0;int i=(int)(log2(ms/0.05)*4.0)+1;return i<0?0:(i>=PD_HB?PD_HB-1:i);}
static inline void pdh_add(PDHist *h,double ms){if(!(ms>=0))ms=0;h->b[pdh_bucket(ms)]++;h->n++;h->sum+=ms;if(ms>h->max)h->max=ms;}
static inline double pdh_pct(const PDHist *h,double q){
    if(!h->n)return 0;
    uint32_t want=(uint32_t)ceil(q*h->n);if(!want)want=1;uint32_t acc=0;
    for(int i=0;i<PD_HB;i++){acc+=h->b[i];if(acc>=want){double up=i==0?0.05:0.05*pow(2.0,i/4.0);return up>h->max?h->max:up;}}
    return h->max;
}
static inline double pdh_avg(const PDHist *h){return h->n?h->sum/h->n:0;}

// ------------------------------------------------------------- 3. PDReasm ---
#define PD_RING 32u
typedef struct {
    uint32_t seq,len,chunks,recFEC,recRetx; uint64_t pts; uint8_t key;
    uint8_t *data;             // malloc'd; consumer free()s
    double first,complete;     // first evidence / completion (receiver clock)
} PDFrame;

typedef struct {
    void (*frame)(void *ctx,PDFrame *f);                                   // ownership of f->data transfers
    void (*nack)(void *ctx,uint32_t seq,const uint16_t *ranges,int pairs); // {start,count} pairs; count 0xFFFF = whole frame
    void (*lost)(void *ctx,uint32_t seq,int why);                          // reassembly gave up; caller must request IDR
} PDReasmCB;

#define PD_LOST_DEADLINE 1
#define PD_LOST_WINDOW   2
#define PD_LOST_EXTERNAL 3
#define PD_LOST_KEYSTALL 4

typedef struct {
    int used,known,rttSampled,nacks; uint32_t seq,len,chunks,groups,got,recFEC,recRetx;
    uint64_t pts; uint8_t key,done; uint8_t *buf,*have,*par,*parHave; size_t alloc;
    double first,last,lastNack,lastSkip;
} PDSlot;

typedef struct {
    PDSlot s[PD_RING]; int synced,anchored; uint32_t next; size_t bytes,maxBytes;
    double rtt,jit; PDReasmCB cb; void *ctx;
    int (*canDeliver)(void *ctx); uint64_t deferred, lateParity;
    uint64_t pkts,dup,late,fec,retx,nacksSent,lostFrames,depDrop,delivered,chunksExp,chunksMiss,overflow,keySkips,nackSkipped;
} PDReasm;

static inline void pdr_init(PDReasm *r,PDReasmCB cb,void *ctx,size_t maxBytes){memset(r,0,sizeof *r);r->cb=cb;r->ctx=ctx;r->maxBytes=maxBytes;r->rtt=0.012;}
static inline PDSlot *pdr_slot(PDReasm *r,uint32_t seq){return &r->s[seq&(PD_RING-1u)];}
static inline double pdr_deadline(const PDReasm *r){double d=2.5*r->rtt+0.025;return d<0.045?0.045:(d>0.110?0.110:d);}
static inline void pdr_slot_free(PDReasm *r,PDSlot *sl){
    if(!sl->used)return;
    free(sl->buf);free(sl->have);free(sl->par);free(sl->parHave);
    r->bytes-=sl->alloc;memset(sl,0,sizeof *sl);
}
static inline void pdr_free_all(PDReasm *r){for(uint32_t i=0;i<PD_RING;i++)pdr_slot_free(r,&r->s[i]);}
static inline void pdr_lose(PDReasm *r,uint32_t seq,int why){
    pdr_free_all(r);r->synced=0;r->anchored=0;r->lostFrames++;if(r->cb.lost)r->cb.lost(r->ctx,seq,why);
}
// Decoder (or anything downstream) failed: drop everything and wait for a key frame.
static inline void pdr_resync(PDReasm *r,uint32_t seq){pdr_lose(r,seq,PD_LOST_EXTERNAL);}

static inline PDSlot *pdr_open(PDReasm *r,uint32_t seq,double now){
    PDSlot *sl=pdr_slot(r,seq);if(sl->used)return sl;
    memset(sl,0,sizeof *sl);sl->used=1;sl->seq=seq;sl->first=sl->last=now;return sl;
}
static inline int pdr_learn(PDReasm *r,PDSlot *sl,uint32_t len,uint64_t pts,uint8_t key){
    uint32_t c=pd_chunks(len),g=(c+PD_GROUP-1u)/PD_GROUP;size_t need=(size_t)len+c+g;
    if(r->bytes+need+(size_t)g*PD_CHUNK>r->maxBytes){r->overflow++;return 0;}
    sl->buf=(uint8_t*)malloc(len);sl->have=(uint8_t*)calloc(c,1);sl->parHave=(uint8_t*)calloc(g,1);
    if(!sl->buf||!sl->have||!sl->parHave){free(sl->buf);free(sl->have);free(sl->parHave);sl->buf=sl->have=sl->parHave=NULL;r->overflow++;return 0;}
    sl->known=1;sl->len=len;sl->chunks=c;sl->groups=g;sl->pts=pts;sl->key=key;sl->alloc=need;r->bytes+=need;return 1;
}
static inline void pdr_fec(PDReasm *r,PDSlot *sl,uint32_t g,int viaRetx){
    if(!sl->par||!sl->parHave[g])return;
    uint32_t first=g*PD_GROUP,end=first+PD_GROUP<sl->chunks?first+PD_GROUP:sl->chunks,missing=0,cnt=0;
    for(uint32_t k=first;k<end;k++)if(!sl->have[k]){missing=k;cnt++;}
    if(cnt!=1)return;
    uint8_t tmp[PD_CHUNK];memcpy(tmp,sl->par+(size_t)g*PD_CHUNK,PD_CHUNK);
    for(uint32_t k=first;k<end;k++)if(k!=missing){uint32_t n=pd_chunk_len(sl->len,k);const uint8_t *s=sl->buf+(size_t)k*PD_CHUNK;for(uint32_t j=0;j<n;j++)tmp[j]^=s[j];}
    memcpy(sl->buf+(size_t)missing*PD_CHUNK,tmp,pd_chunk_len(sl->len,missing));
    sl->have[missing]=1;sl->got++;sl->recFEC++;r->fec++;(void)viaRetx;
}
static inline void pdr_emit(PDReasm *r,PDSlot *sl,double now){
    (void)now; /* preserve actual assembly completion, not deferred admission time */
    PDFrame f={sl->seq,sl->len,sl->chunks,sl->recFEC,sl->recRetx,sl->pts,sl->key,sl->buf,sl->first,sl->last};
    r->chunksExp+=sl->chunks;r->chunksMiss+=sl->recFEC+sl->recRetx;
    free(sl->have);free(sl->par);free(sl->parHave);r->bytes-=sl->alloc;
    memset(sl,0,sizeof *sl);r->delivered++;
    if(r->cb.frame)r->cb.frame(r->ctx,&f);else free(f.data);
}
// Deliver in order; a complete key frame ahead of an incomplete gap wins immediately.
static inline void pdr_deliver(PDReasm *r,double now){
    for(;;){
        if(r->synced){
            PDSlot *sl=pdr_slot(r,r->next);
            if(sl->used&&sl->done&&sl->seq==r->next){if(r->canDeliver&&!r->canDeliver(r->ctx)){r->deferred++;return;}uint32_t s=r->next;r->next=s+1;pdr_emit(r,sl,now);continue;}
        }
        int best=-1;
        for(uint32_t i=0;i<PD_RING;i++){PDSlot *sl=&r->s[i];
            if(sl->used&&sl->done&&sl->key&&(!r->synced||pd_seq_lt(r->next,sl->seq))){
                if(best<0||pd_seq_lt(r->s[best].seq,sl->seq))best=(int)i;}}
        if(best<0)return;
        if(r->canDeliver&&!r->canDeliver(r->ctx)){r->deferred++;return;}
        PDSlot *k=&r->s[best];uint32_t ks=k->seq;
        for(uint32_t i=0;i<PD_RING;i++){PDSlot *o=&r->s[i];if(o->used&&o!=k&&pd_seq_lt(o->seq,ks)){pdr_slot_free(r,o);if(r->synced)r->keySkips++;}}
        r->synced=1;r->anchored=1;r->next=ks+1;pdr_emit(r,k,now);
    }
}
// Feed one validated datagram (token/peer already checked by the caller).
static inline void pdr_packet(PDReasm *r,double now,const PDVHdr *h,const uint8_t *pay,uint32_t n){
    if(h->type!=PD_T_DATA&&h->type!=PD_T_PARITY)return;
    if(!h->len||h->len>PD_MAX_FRAME||h->count!=pd_chunks(h->len)||h->idx>=h->count)return;
    int parity=h->type==PD_T_PARITY,key=(h->flags&PD_F_KEY)!=0,retx=(h->flags&PD_F_RETX)!=0;
    if(parity){if(h->idx%PD_GROUP||n!=PD_CHUNK)return;}else if(n!=pd_chunk_len(h->len,h->idx))return;
    r->pkts++;uint32_t seq=h->seq;
    if(r->synced){
        int32_t d=(int32_t)(seq-r->next);
        if(d<0){if(parity)r->lateParity++;else r->late++;return;}
        if(d>=(int32_t)PD_RING)pdr_lose(r,r->next,PD_LOST_WINDOW);
        else for(uint32_t s=r->next;s!=seq;s++)pdr_open(r,s,now);
    }
    if(!r->synced){
        if(!key){r->depDrop++;return;}
        if(!r->anchored){r->next=seq;r->anchored=1;}
        int32_t d=(int32_t)(seq-r->next);
        if(d<0){if(parity)r->lateParity++;else r->late++;return;}
        if(d>=(int32_t)PD_RING){pdr_free_all(r);r->next=seq;}
    }
    PDSlot *sl=pdr_open(r,seq,now);
    if(sl->seq!=seq)return;
    if(!sl->known){if(!pdr_learn(r,sl,h->len,h->pts,(uint8_t)key))return;}
    else if(sl->len!=h->len||sl->pts!=h->pts||sl->key!=(uint8_t)key)return;
    if(sl->done){r->dup++;return;}
    if(retx&&sl->lastNack>0&&!sl->rttSampled){double s=now-sl->lastNack;if(s<0.002)s=0.002;if(s>0.1)s=0.1;r->rtt+=(s-r->rtt)/8.0;sl->rttSampled=1;}
    if(sl->got&&!retx){double gp=now-sl->last;if(gp<0.05)r->jit+=(gp-r->jit)/32.0;} // intra-frame arrival gap EWMA
    sl->last=now;
    uint32_t g=h->idx/PD_GROUP;
    if(parity){
        if(!sl->par){if(r->bytes+(size_t)sl->groups*PD_CHUNK>r->maxBytes){r->overflow++;return;}sl->par=(uint8_t*)malloc((size_t)sl->groups*PD_CHUNK);if(!sl->par){r->overflow++;return;}sl->alloc+=(size_t)sl->groups*PD_CHUNK;r->bytes+=(size_t)sl->groups*PD_CHUNK;}
        if(!sl->parHave[g]){memcpy(sl->par+(size_t)g*PD_CHUNK,pay,PD_CHUNK);sl->parHave[g]=1;}
    }else{
        if(sl->have[h->idx]){r->dup++;return;}
        memcpy(sl->buf+(size_t)h->idx*PD_CHUNK,pay,n);sl->have[h->idx]=1;sl->got++;if(retx){sl->recRetx++;r->retx++;}
    }
    pdr_fec(r,sl,g,retx);
    if(sl->got==sl->chunks){sl->done=1;sl->last=now;}
    pdr_deliver(r,now);
}
static inline void pdr_do_nack(PDReasm *r,PDSlot *sl,double now){
    uint16_t rg[32];int np=0;
    if(!sl->known){rg[0]=0;rg[1]=0xFFFFu;np=1;}
    else{
        uint32_t k=0;
        while(k<sl->chunks){
            if(sl->have[k]){k++;continue;}
            uint32_t s=k;while(k<sl->chunks&&!sl->have[k])k++;
            if(np==15){rg[np*2]=(uint16_t)s;rg[np*2+1]=(uint16_t)(sl->chunks-s);np++;break;} // cover the rest
            rg[np*2]=(uint16_t)s;rg[np*2+1]=(uint16_t)(k-s);np++;
        }
    }
    sl->lastNack=now;sl->nacks++;sl->rttSampled=0;r->nacksSent++;
    if(np&&r->cb.nack)r->cb.nack(r->ctx,sl->seq,rg,np);
}
// Call at least every ~2 ms while any slot is open (see pdr_wait).
static inline void pdr_service(PDReasm *r,double now){
    pdr_deliver(r,now); /* resume deferred completed frames even if the socket is idle */
    double nackDelay=2.5*r->jit;if(nackDelay<0.003)nackDelay=0.003;if(nackDelay>0.012)nackDelay=0.012;
    const double nackInt=fmax(0.008,1.3*r->rtt),dl=pdr_deadline(r);
    if(r->synced){ // placeholder for a wholly missing head-of-line frame
        PDSlot *h=pdr_slot(r,r->next);
        if(!h->used){for(uint32_t d=1;d<PD_RING;d++){PDSlot *a=pdr_slot(r,r->next+d);if(a->used&&a->seq==r->next+d){pdr_open(r,r->next,now);break;}}}
    }
    for(uint32_t d=0;d<PD_RING;d++){
        uint32_t seq=r->synced?r->next+d:0;PDSlot *sl;
        if(r->synced){sl=pdr_slot(r,seq);if(!sl->used||sl->seq!=seq||sl->done)continue;}
        else{sl=&r->s[d];if(!sl->used||sl->done)continue;seq=sl->seq;}
        double age=now-sl->first,idle=now-sl->last;
        if(sl->key&&!r->synced){ // large key frames trickle in: stall-based, capped at 400 ms
            if(idle>0.150||age>0.400){uint32_t s=sl->seq;pdr_slot_free(r,sl);r->lostFrames++;if(r->cb.lost)r->cb.lost(r->ctx,s,PD_LOST_KEYSTALL);continue;}
        }else if(r->synced&&(!r->canDeliver||seq==r->next)&&(idle>dl||age>0.400)){pdr_lose(r,seq,PD_LOST_DEADLINE);return;}
        /* Deadline-aware repair: a retransmit must be able to arrive before (a) the hard age limit and (b) the moment this
         * frame is declared lost (loss deadline for synced frames, stall limit for a trickling key frame). */
        double budget=(sl->key&&!r->synced)?0.150:dl, remaining=budget-idle;
        if((!r->canDeliver||sl->known||!r->synced||seq==r->next)&&idle>=nackDelay&&now-sl->lastNack>=nackInt&&sl->nacks<4){
            if(age+fmax(0.008,r->rtt)<0.400 && remaining>0.5*r->rtt)pdr_do_nack(r,sl,now);
            else if(now-sl->lastSkip>=nackInt){r->nackSkipped++;sl->lastSkip=now;} /* counted once per interval; lastNack untouched (RTT sampling) */
        }
    }
}
static inline double pdr_wait(const PDReasm *r){for(uint32_t i=0;i<PD_RING;i++)if(r->s[i].used)return 0.002;return 0.050;}

// ------------------------------------------------------------- 4. PDTxRing ---
#define PD_TXRING 64u
typedef struct { int used; uint32_t seq,len,retxBytes; uint64_t pts; uint8_t key; double sent; const uint8_t *data; void *owner; void (*release)(void*); } PDTxEnt;
typedef struct { PDTxEnt e[PD_TXRING]; size_t bytes,maxBytes; double maxAge; } PDTxRing;
static inline void pdtx_init(PDTxRing *t,size_t maxBytes,double maxAge){memset(t,0,sizeof *t);t->maxBytes=maxBytes;t->maxAge=maxAge;}
static inline void pdtx_drop(PDTxRing *t,PDTxEnt *e){if(!e->used)return;if(e->release)e->release(e->owner);t->bytes-=e->len;memset(e,0,sizeof *e);}
static inline void pdtx_clear(PDTxRing *t){for(uint32_t i=0;i<PD_TXRING;i++)pdtx_drop(t,&t->e[i]);}
static inline void pdtx_store(PDTxRing *t,uint32_t seq,uint64_t pts,uint8_t key,const uint8_t *data,uint32_t len,void *owner,void (*release)(void*),double now){
    PDTxEnt *e=&t->e[seq%PD_TXRING];pdtx_drop(t,e);
    for(uint32_t i=0;i<PD_TXRING;i++){PDTxEnt *o=&t->e[i];if(o->used&&now-o->sent>t->maxAge)pdtx_drop(t,o);}
    while(t->bytes+len>t->maxBytes){ // evict oldest
        PDTxEnt *old=NULL;for(uint32_t i=0;i<PD_TXRING;i++){PDTxEnt *o=&t->e[i];if(o->used&&(!old||pd_seq_lt(o->seq,old->seq)))old=o;}
        if(!old)break;
        pdtx_drop(t,old);
    }
    *e=(PDTxEnt){1,seq,len,0,pts,key,now,data,owner,release};t->bytes+=len;
}
static inline PDTxEnt *pdtx_find(PDTxRing *t,uint32_t seq,double now){
    PDTxEnt *e=&t->e[seq%PD_TXRING];return (e->used&&e->seq==seq&&now-e->sent<=t->maxAge)?e:NULL;
}

/* Bound requested repair bytes (including repeated ranges) before sending.
 * Charge reservations conservatively even when pacing suppresses packets. */
static inline int pdtx_reserve_repair(PDTxEnt *e,const uint16_t *rg,unsigned np,double now){
    if(!e||np==0||np>16||now-e->sent>0.400)return 0;
    uint64_t bytes=0;uint32_t c=pd_chunks(e->len);
    for(unsigned i=0;i<np;i++){
        uint32_t start=rg[2*i],count=rg[2*i+1];
        if(start>=c)continue;
        if(count==0xFFFFu||count>c-start)count=c-start;
        for(uint32_t k=start;k<start+count;k++)bytes+=pd_chunk_len(e->len,k);
    }
    if(!bytes||bytes+e->retxBytes>3ull*e->len)return 0;
    e->retxBytes+=(uint32_t)bytes;return 1;
}

// ---- v0.9.1 helpers: HELLO and cursor wire formats -----------------------------------------------
typedef struct { uint32_t caps,version,generation,flags; uint8_t token[16]; } PDHello;
static inline void pd_pack_hello(uint8_t *o,const PDHello *h){
    pd_p32(o,h->caps);pd_p32(o+4,h->version);pd_p32(o+8,h->generation);pd_p32(o+12,h->flags);memcpy(o+16,h->token,16);
}
static inline int pd_unpack_hello(const uint8_t *p,size_t n,PDHello *h){
    if(n<PD_HELLO_WORDS*4u)return 0;
    h->caps=pd_g32(p);h->version=pd_g32(p+4);h->generation=pd_g32(p+8);h->flags=pd_g32(p+12);memcpy(h->token,p+16,16);return 1;
}
// Cursor position (PD_AX_CURPOS), 20 bytes. x,y are the pointer position in 1e-6 units of the target display
// (0..1000000 inside; may be outside 0..1e6 when the pointer is on another display: flag bit1 = pointer on this display).
// ackTouch = number of touch packets the host has fully processed (for local-prediction reconciliation).
typedef struct { uint32_t epoch,seq; int32_t x,y; uint32_t ackTouch; uint8_t visible,onDisplay; } PDCurPos;
static inline void pd_pack_curpos(uint8_t *o,const PDCurPos *c){
    pd_p32(o,c->epoch);pd_p32(o+4,c->seq);pd_p32(o+8,(uint32_t)c->x);pd_p32(o+12,(uint32_t)c->y);pd_p32(o+16,c->ackTouch);
    o[20]=(uint8_t)((c->visible?1:0)|(c->onDisplay?2:0));
}
#define PD_CURPOS_LEN 21u
static inline int pd_unpack_curpos(const uint8_t *p,size_t n,PDCurPos *c){
    if(n<PD_CURPOS_LEN)return 0;
    c->epoch=pd_g32(p);c->seq=pd_g32(p+4);c->x=(int32_t)pd_g32(p+8);c->y=(int32_t)pd_g32(p+12);c->ackTouch=pd_g32(p+16);
    c->visible=(p[20]&1)!=0;c->onDisplay=(p[20]&2)!=0;return 1;
}
// Cursor shape (PD_AX_CURSHAPE): epoch, shapeId, w, h, hotX, hotY (u32 each, hotspot in bitmap pixels) then w*h*4 RGBA bytes.
#define PD_CURSHAPE_HDR 24u
static inline int pd_unpack_curshape(const uint8_t *p,size_t n,uint32_t *epoch,uint32_t *id,uint32_t *w,uint32_t *h,uint32_t *hx,uint32_t *hy){
    if(n<PD_CURSHAPE_HDR)return 0;
    *epoch=pd_g32(p);*id=pd_g32(p+4);*w=pd_g32(p+8);*h=pd_g32(p+12);*hx=pd_g32(p+16);*hy=pd_g32(p+20);
    if(!*w||!*h||*w>PD_AX_CURMAX_PX||*h>PD_AX_CURMAX_PX||*hx>=*w||*hy>=*h)return 0;
    return n==PD_CURSHAPE_HDR+(size_t)(*w)*(*h)*4u;
}
#endif
