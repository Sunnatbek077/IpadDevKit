// PersonalDisplay host v0.9.1 — stability & performance rewrite (builds on the v0.8/v0.9.0 bounded-latency engine).
//
// Pipeline (each arrow is a thread/queue boundary; nothing blocks the one before it):
//   ScreenCaptureKit queue --admission--> VideoToolbox --callback--> transportQueue --> UDP (paced) / TCP
//   feedbackQueue  <-- UDP feedback (NACK / receiver report / IDR request) and TCP control --> retransmit, rate control
//
// Design rules (see ENGINEERING-REPORT.md):
//   * Frames are only ever dropped BEFORE encoding (admission). An encoded frame is never silently
//     discarded while later frames are still sent, so H.264 reference chains stay intact.
//   * Every key frame travels the same path as delta frames (UDP in UDP mode). No bulk TCP write can
//     stall the video path.
//   * Loss repair order: XOR FEC -> selective NACK retransmit (bounded) -> coalesced IDR.
//   * Flow control = measured receiver reports (loss, reassembly delay, decoder capacity) + sender-side
//     backlog, not per-frame ACK gating.
//
// v0.9.1 changes (details and evidence/hypothesis split: ENGINEERING-REPORT.md):
//   * Connect/handshake use hard deadlines + cancellation (pd_net.h, pd_listener.h:pdh_client); every control write has a deadline.
//   * UDP video leaves through ONE dedicated sender thread (pd_sender.h/pd_sendq.h): bounded frame queue, bounded repair queue,
//     token-bucket pacing. Nothing on the transport/feedback queues ever sleeps for pacing.
//   * IDR requests carry a recovery epoch (pd_recover.h); the host dedupes by epoch/in-flight key/storm guard.
//   * Rate control is pd_cc.h (hysteresis, hold-down, idle-vs-collapse aware). Receiver accounting is pd_rxacct.h (cumulative counters).
//   * Input/aux channel is session-token bound, independent of video startup, and reconnects on its own (touch.h).
//   * UNTESTED ON DEVICE: this file is Objective-C and could not be compiled in the authoring environment (Linux).
#import <Cocoa/Cocoa.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <VideoToolbox/VideoToolbox.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>

#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <arpa/inet.h>
#include <unistd.h>
#include <signal.h>
#include <stdatomic.h>
#include <errno.h>
#include <mach/mach_time.h>
#include <sys/uio.h>
#include <netdb.h>
#include <pthread.h>
#include <poll.h>
#include <math.h>
#include <string.h>
#include <stdarg.h>
#include <time.h>
#include <stdlib.h>
#include <limits.h>
#include "pd_proto.h"
#include "pd_scheduler.h"
#include "pd_net.h"
#include "pd_conn.h"
#include "pd_recover.h"
#include "pd_sender.h"
#include "pd_cc.h"
#include "pd_content.h"
#include "pd_rxacct.h"
#include "pd_listener.h"
#include "pd_msg.h"

#define PD_VERSION "0.9.1.1"
#define PD_KEY_INTERVAL_S 20      // periodic self-heal IDR; loss recovery uses on-demand IDR
#define PD_MIN_IDR_GAP 0.100      // never emit IDRs closer than this
#define PD_TX_BACKLOG_FRAMES 2    // admission: frames waiting in transportQueue
#define PD_ENC_INFLIGHT 3         // admission: frames inside VideoToolbox
#define PD_TCP_BACKLOG_BYTES (96*1024)
#define PD_STALE_P_MS 250         // a not-yet-started delta frame older than this is hopeless -> resync

static double monotonicSeconds(void) { return pdn_now(); }   // single clock for host, sender thread and pd_* modules

// ---- asynchronous, bounded stderr logging: a slow terminal can never block the media path.
static dispatch_queue_t logQueue;
static atomic_int logPending;
static atomic_uint logDropped;
static int pdLog(FILE *stream,const char *format,...) {
    static dispatch_once_t once; dispatch_once(&once,^{logQueue=dispatch_queue_create("personaldisplay.log",DISPATCH_QUEUE_SERIAL);});
    char buf[900]; struct timespec ts; clock_gettime(CLOCK_REALTIME,&ts);
    struct tm tm; localtime_r(&ts.tv_sec,&tm); char stamp[32]; strftime(stamp,sizeof(stamp),"%H:%M:%S",&tm);
    int h=snprintf(buf,sizeof(buf),"[%s.%03ld] ",stamp,ts.tv_nsec/1000000); if(h<0)h=0; if(h>(int)sizeof(buf)-2)h=(int)sizeof(buf)-2;
    va_list ap; va_start(ap,format); int n=vsnprintf(buf+h,sizeof(buf)-h,format,ap); va_end(ap);
    if(atomic_load(&logPending)>=512){atomic_fetch_add(&logDropped,1);return n;}
    char *line=strdup(buf); if(!line)return n;
    atomic_fetch_add(&logPending,1);
    dispatch_async(logQueue,^{ fputs(line,stream); fflush(stream); free(line); atomic_fetch_sub(&logPending,1); });
    return n;
}
static void pdLogFlush(void){ if(logQueue) dispatch_sync(logQueue,^{}); }
#define fprintf pdLog

@interface CGVirtualDisplay : NSObject
- (instancetype)initWithDescriptor:(id)descriptor;
- (BOOL)applySettings:(id)settings;
- (CGDirectDisplayID)displayID;
@end

@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)width
                       height:(unsigned int)height
                  refreshRate:(double)refreshRate;
@end

// ------------------------------------------------------------------ state ---
static int sock = -1;                       // TCP control (and TCP video in tcp mode); non-blocking, deadline I/O only
static volatile int connCancel = 0;         // set by transportFail()/teardown: wakes every deadline wait on this generation
#define PD_CTL_DEADLINE_S 1.0               // one control message must be written within this
#define PD_TCPV_DEADLINE_S 2.0              // one TCP-mode video frame
#define PD_CONNECT_S 3.0
#define PD_HANDSHAKE_S 3.0
#define PD_HELLO_GRACE_S 2.0
static volatile sig_atomic_t stopping = 0;
static atomic_bool failed = false;
static atomic_bool closing = false;
static BOOL udpMode = YES;
static int udpSock = -1;
static uint32_t udpToken;
static BOOL adaptive = NO;
static BOOL pacingEnabled = YES;
static int paceMbpsFixed = 0;               // 0 = automatic (5x target bitrate, clamped 40..150)
static int maxBitrate = 8, minBitrate = 1, targetFPS = 60;
static atomic_int desiredKbps = 6000, appliedKbps = 6000;   // desiredKbps = congestion-controller target (pacing/repair budgets); encKbps = content-aware encoder rate (<= desiredKbps)
static atomic_int encKbps = 6000; static PDContent content; static atomic_uint_fast64_t cTotKeys, cTotKeyBytes; static uint64_t ctLastF, ctLastB, ctLastKF, ctLastKB; static atomic_uint_fast64_t cContentChanges;
static atomic_int rxCapFPS = 60;            // receiver capacity hint, updated from reports
static atomic_int encInFlight = 0, txQueued = 0;
static atomic_bool forceIDR = false, awaitingKey = false;
static atomic_uint lastKeySeq = 0; static atomic_bool haveKey = false;
static atomic_uint_fast64_t lastFeedbackNS = 0;
static dispatch_queue_t transportQueue, feedbackQueue;
static pthread_mutex_t txLock = PTHREAD_MUTEX_INITIALIZER;     // ring + send-time table
static pthread_mutex_t sockLock = PTHREAD_MUTEX_INITIALIZER;   // serialises TCP messages
static pthread_mutex_t statLock = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t paceLock = PTHREAD_MUTEX_INITIALIZER;
static PDTxRing txRing;
static PDSender sender; static BOOL senderUp = NO;                      // UDP mode only
static PDSendRec srec; static PDCC cc; static PDRxAcct racct;           // srec/cc/racct: guarded by recLock
static pthread_mutex_t recLock = PTHREAD_MUTEX_INITIALIZER;
static atomic_uint_fast64_t cTotFrames, cTotBytes, cDropQFull;           // monotonic per generation (rate-control inputs)
static uint64_t ccLastFrames, ccLastBytes; static double ccLastT;        // feedbackQueue only
static atomic_uint peerCaps; static atomic_bool helloSeen; static uint32_t peerVersion;
static uint8_t auxToken[16]; static uint32_t generationId = 0, sessionCounter = 0;
static atomic_uint_fast64_t lastRttUs;                                    // last RTT proxy (us) for IDR timing decisions
static double sendPushT[128];                                             // seq%128 -> time the frame entered the sender queue (txLock)
static atomic_int auxState;                                               // 0 none, 1 connecting, 2 up (diagnostics only)
static uint32_t nextSeq = 0;                // transportQueue only
static double sendDoneT[128]; static uint32_t sendDoneSeq[128]; static BOOL sendDoneValid[128];
static BOOL configLogged = NO;

// diagnostics
static PDHist hCap, hEnc, hQueue, hSend, hKeySend, hRtt;
static atomic_uint_fast64_t cFrames, cBytes, cKeys, cKeyBytes, cPkts, cWire, cRetxPkts, cRetxBytes, cRetxSupp, cNack, cNackMiss, cIdrReq, cIdrOK, cIdrIgn, cSendErr, cKeyPeriodic;
static atomic_uint_fast64_t dEnc, dBacklog, dCap, dDep, dStale, cCapture;
// capture profiling (P0 item 4): what ScreenCaptureKit actually delivers, independent of the encoder/transport
static PDHist hPtsGap, hCapLat; static atomic_uint_fast64_t cScStatus[8], cScAliased, cScLate, cCapFrameId;
static uint32_t lastRpt[PD_REPORT_WORDS]; static BOOL haveRpt = NO;
static uint64_t rxReportMS=0, rxPresented=0, rxFrames=0, rxLost=0;
static unsigned rxReports=0;
static uint32_t rxWorstGap=0;
static PDFlow flow;
static atomic_uint_fast64_t hbCapture=0,hbEncoder=0,hbSend=0,hbFeedback=0,hbMain=0;
static atomic_bool diagActive=false;
static void beat(atomic_uint_fast64_t *slot){atomic_store(slot,(uint64_t)(monotonicSeconds()*1e9));}
static double beatAge(atomic_uint_fast64_t *slot,double now){uint64_t t=atomic_load(slot);return t?fmax(0,(now-t/1e9)*1000):-1;}
static void hist(PDHist *h,double ms){pthread_mutex_lock(&statLock);pdh_add(h,ms);pthread_mutex_unlock(&statLock);}
static BOOL alive(void){return !stopping && !atomic_load(&closing) && !atomic_load(&failed);}

static void stopSignal(int sig) { stopping = 1; }

// Deadline write on the non-blocking control socket. A stalled peer costs at most PD_CTL_DEADLINE_S and is then reported, never hangs.
static BOOL sendAll(const void *ptr, size_t size) {
    PDNStat st = pdn_write_full(sock, ptr, size, pdn_now() + PD_CTL_DEADLINE_S, &connCancel);
    atomic_fetch_add(&cWire,(uint64_t)st.done);
    if (st.r != PDN_OK) { if (!atomic_load(&closing)) fprintf(stderr,"[TRANSPORT] control write %s after %zu/%zu bytes (errno %d)\n",pdn_str(st.r),st.done,size,st.err); return NO; }
    return YES;
}

#include "touch.h"
#include "power.h"

static void transportFail(void) {
    atomic_store(&failed, true);
    PD_STORE(&connCancel, 1);       // wake any deadline wait; the descriptor itself is closed by the generation owner only
    if (sock >= 0) shutdown(sock, SHUT_RDWR);
}

// Two-segment write (header + payload) without copying the payload; deadline-bounded.
static BOOL sendTwo(const void *a,size_t an,const void *b,size_t bn){
    PDNStat st=pdn_write2(sock,a,an,b,bn,pdn_now()+PD_TCPV_DEADLINE_S,&connCancel);
    atomic_fetch_add(&cWire,(uint64_t)st.done);
    if(st.r!=PDN_OK){ if(!atomic_load(&closing)) fprintf(stderr,"[TRANSPORT] write %s after %zu/%zu bytes (errno %d)\n",pdn_str(st.r),st.done,an+bn,st.err); return NO; }
    return YES;
}
static BOOL sendMsg(uint32_t type,uint32_t a,uint32_t b,const void *payload,size_t len){
    uint8_t h[16]; pd_p32(h,type);pd_p32(h+4,(uint32_t)len);pd_p32(h+8,a);pd_p32(h+12,b);
    pthread_mutex_lock(&sockLock);
    BOOL ok=len?sendTwo(h,16,payload,len):sendAll(h,16);
    pthread_mutex_unlock(&sockLock);
    return ok;
}

// ------------------------------------------------------------ sender thread glue ---
// Pacing/retransmit scheduling lives in pd_sender.h (one thread, bounded queues). These are its callbacks and rate policy.
static double paceRateBytes(void){
    double mbps=paceMbpsFixed?paceMbpsFixed:fmin(150.0,fmax(40.0,5.0*atomic_load(&desiredKbps)/1000.0));
    return mbps*1e6/8.0;
}
static void applySenderRates(void){
    if(!senderUp)return;
    pds_set_rates(&sender,paceRateBytes(),fmax(250000.0,0.30*atomic_load(&desiredKbps)*125.0));   // repair budget: max(2 Mbps, 30% of target)
    pds_set_pacing(&sender,pacingEnabled?1:0);
}
static void pdOwnerRetain(void *p){ CFRetain(p); }
static void pdOwnerRelease(void *p){ CFRelease(p); }
// Sender thread: a frame's last datagram left the socket.
static void onFrameSent(void *ctx,uint32_t seq,double t){
    (void)ctx; double pushed=0;
    pthread_mutex_lock(&txLock);
    sendDoneT[seq%128]=t; sendDoneSeq[seq%128]=seq; sendDoneValid[seq%128]=YES; pushed=sendPushT[seq%128];
    pthread_mutex_unlock(&txLock);
    if(pushed>0){ pthread_mutex_lock(&statLock); pdh_add(&hSend,(t-pushed)*1000); pthread_mutex_unlock(&statLock); }
    beat(&hbSend);
}
// Sender thread: not-yet-started delta frames were flushed because the link is starving; deltas behind them are useless -> resync.
static void onStaleFlushed(void *ctx,unsigned n){
    (void)ctx; atomic_fetch_add(&dStale,n); atomic_store(&awaitingKey,true); atomic_store(&forceIDR,true);
}

// ----------------------------------------------------------- transmit path ---
typedef struct { void *payload; BOOL key; uint64_t pts; double encodeMS, queuedAt; } PDTxItem;

static void transmit(PDTxItem *item) {
    @autoreleasepool {
        NSData *payload = (NSData *)CFBridgingRelease(item->payload);
        BOOL key = item->key; uint64_t pts = item->pts; double encodeMS = item->encodeMS, queuedAt = item->queuedAt;
        free(item);
        @try {
            if (!alive()) return;
            double start = monotonicSeconds(), queueMS = (start - queuedAt) * 1000;
            if (!key) {
                if (atomic_load(&awaitingKey)) { atomic_fetch_add(&dDep,1); return; }  // receiver is resyncing: delta frames are useless
                if (queueMS > PD_STALE_P_MS) {   // hopeless backlog: resync cleanly instead of delivering ancient frames
                    atomic_fetch_add(&dStale,1); atomic_store(&awaitingKey,true); atomic_store(&forceIDR,true); return;
                }
            }
            uint32_t seq = nextSeq++, len = (uint32_t)payload.length;
            const uint8_t *bytes = payload.bytes;
            if (key) { atomic_store(&lastKeySeq,seq); atomic_store(&haveKey,true); atomic_store(&awaitingKey,false);
                pthread_mutex_lock(&recLock); pdsr_key_sent(&srec,seq,start); pthread_mutex_unlock(&recLock); }
            BOOL ok=YES;
            if (udpMode) {
                // The ring keeps one reference for NACK service (0.40 s); the sender queue keeps its own. Both are plain CF retains of `payload`.
                pthread_mutex_lock(&txLock);
                pdtx_store(&txRing,seq,pts,(uint8_t)key,bytes,len,(void *)CFBridgingRetain(payload),pdOwnerRelease,start);
                sendPushT[seq%128]=start; sendDoneValid[seq%128]=NO;
                pthread_mutex_unlock(&txLock);
                void *qref=(void *)CFBridgingRetain(payload);
                if (!pds_push(&sender,seq,pts,key?1:0,bytes,len,qref)) {
                    CFRelease(qref); atomic_fetch_add(&cDropQFull,1);   // sender queue full: this frame will never reach the wire -> resync cleanly
                    atomic_store(&awaitingKey,true); atomic_store(&forceIDR,true);
                    fprintf(stderr,"[TRANSPORT] sender queue full at seq %u; forcing IDR\n",seq); return;
                }
            } else {
                uint8_t pre[8]; pd_p32(pre,(uint32_t)(pts>>32)); pd_p32(pre+4,(uint32_t)pts);
                uint8_t h[16+8]; pd_p32(h,PD_C_FRAME); pd_p32(h+4,len+8); pd_p32(h+8,seq); pd_p32(h+12,0); memcpy(h+16,pre,8);
                pthread_mutex_lock(&sockLock);
                ok = sendTwo(h,24,bytes,len);
                pthread_mutex_unlock(&sockLock);
            }
            double end = monotonicSeconds();
            if (!ok) { if (!atomic_load(&closing)) { fprintf(stderr,"[TRANSPORT] Send failed\n"); transportFail(); } return; }
            if (!udpMode) {
                beat(&hbSend);
                pthread_mutex_lock(&txLock);
                sendDoneT[seq%128]=end; sendDoneSeq[seq%128]=seq; sendDoneValid[seq%128]=YES;
                pthread_mutex_unlock(&txLock);
            }
            pthread_mutex_lock(&statLock);
            pdh_add(&hEnc,encodeMS); pdh_add(&hQueue,queueMS);
            if (!udpMode) { pdh_add(&hSend,(end-start)*1000); if (key) pdh_add(&hKeySend,(end-start)*1000); }   // UDP: queue->wire time is recorded by the sender thread
            pthread_mutex_unlock(&statLock);
            atomic_fetch_add(&cFrames,1); atomic_fetch_add(&cBytes,len); atomic_fetch_add(&cTotFrames,1); atomic_fetch_add(&cTotBytes,len);
            if (key) { atomic_fetch_add(&cKeys,1); atomic_fetch_add(&cKeyBytes,len); atomic_fetch_add(&cTotKeys,1); atomic_fetch_add(&cTotKeyBytes,len);
                fprintf(stderr,"[IDR] seq=%u bytes=%u queued=%.2f ms (%s, queue %.1f ms)\n",seq,len,(end-start)*1000,udpMode?"UDP queue":"TCP",queueMS); }
        } @finally {
            atomic_fetch_sub(&txQueued,1);
        }
    }
}

static BOOL buildPayload(CMSampleBufferRef sample,BOOL keyframe,NSMutableData *out){
    uint8_t flags = keyframe ? PD_F_KEY : 0;
    [out appendBytes:&flags length:1];
    if (keyframe) {
        const uint8_t *sps=NULL,*pps=NULL; size_t spsSize=0,ppsSize=0; int nal=0;
        CMFormatDescriptionRef fmt=CMSampleBufferGetFormatDescription(sample);
        OSStatus a=CMVideoFormatDescriptionGetH264ParameterSetAtIndex(fmt,0,&sps,&spsSize,NULL,&nal);
        OSStatus b=CMVideoFormatDescriptionGetH264ParameterSetAtIndex(fmt,1,&pps,&ppsSize,NULL,NULL);
        if (a||b||nal!=4||!spsSize||!ppsSize||spsSize>0xFFFF||ppsSize>0xFFFF) return NO;
        uint8_t sz[4]; pd_p16(sz,(uint32_t)spsSize); pd_p16(sz+2,(uint32_t)ppsSize);
        [out appendBytes:sz length:4]; [out appendBytes:sps length:spsSize]; [out appendBytes:pps length:ppsSize];
        if (!configLogged) { CMVideoDimensions d=CMVideoFormatDescriptionGetDimensions(fmt); fprintf(stderr,"[RESOLUTION] Encoded H264: %dx%d\n",d.width,d.height); configLogged=YES; }
    }
    CMBlockBufferRef block = CMSampleBufferGetDataBuffer(sample);
    if (!block) return NO;
    size_t length = CMBlockBufferGetDataLength(block);
    if (!length || length > PD_MAX_FRAME - 64) return NO;
    // One copy: the retransmit ring must outlive the VideoToolbox output buffer (holding encoder
    // buffers for hundreds of ms would starve the encoder pool).
    size_t base = out.length; [out setLength:base+length];
    return CMBlockBufferCopyDataBytes(block,0,length,(uint8_t *)out.mutableBytes+base)==noErr;
}

static void encoded(void *ref, void *frameRef, OSStatus status, VTEncodeInfoFlags flags, CMSampleBufferRef sample) {
    beat(&hbEncoder);
    atomic_fetch_sub(&encInFlight,1);
    double encodeMS = 0;
    if (frameRef) { encodeMS = (monotonicSeconds() - *(double *)frameRef) * 1000; free(frameRef); }
    if (status != noErr || !sample || !CMSampleBufferDataIsReady(sample)) {
        if (status != noErr) { NSLog(@"[ENCODER] Error: %d", (int)status); atomic_store(&failed, true); }
        return;
    }
    BOOL keyframe = YES;
    CFArrayRef att = CMSampleBufferGetSampleAttachmentsArray(sample, false);
    if (att && CFArrayGetCount(att)) keyframe = !CFDictionaryContainsKey(CFArrayGetValueAtIndex(att,0), kCMSampleAttachmentKey_NotSync);
    NSMutableData *payload = [NSMutableData dataWithCapacity:CMBlockBufferGetDataLength(CMSampleBufferGetDataBuffer(sample))+128];
    if (!buildPayload(sample,keyframe,payload)) { NSLog(@"[ENCODER] Cannot build payload; resync"); atomic_store(&forceIDR,true); atomic_store(&awaitingKey,true); return; }
    double seconds = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample));
    PDTxItem *item = malloc(sizeof *item); if (!item) return;
    *item = (PDTxItem){ (void *)CFBridgingRetain(payload), keyframe, (isfinite(seconds)&&seconds>=0)?(uint64_t)(seconds*1e6):0, encodeMS, monotonicSeconds() };
    atomic_fetch_add(&txQueued,1);
    dispatch_async(transportQueue, ^{ transmit(item); });
}

static VTCompressionSessionRef encoder = NULL;
static BOOL setProperty(CFStringRef key, CFTypeRef value) {
    OSStatus status = VTSessionSetProperty(encoder, key, value);
    if (status != noErr) { NSLog(@"[ENCODER] Property %@: %d", (__bridge NSString *)key, (int)status); return NO; }
    return YES;
}
// AverageBitRate is not a strict wire limit; DataRateLimits is {bytes, seconds}.
static void applyRateLimit(int kbps){
    long long bytes=(long long)kbps*1500LL/8;   // 1.5x headroom over one second
    NSArray *limits=@[@(bytes),@1];
    BOOL ok=setProperty(kVTCompressionPropertyKey_DataRateLimits,(__bridge CFArrayRef)limits);
    fprintf(stderr,"[RATE] target=%d kbps | 1s limit=%lld bytes | accepted=%s\n",kbps,bytes,ok?"yes":"no");
}

// ------------------------------------------------- feedback / rate control ---
static BOOL ccFloorLogged=NO;
static void handleReport(const uint32_t *w,unsigned nwords){
    double now=monotonicSeconds();
    atomic_store(&lastFeedbackNS,(uint64_t)(now*1e9));
    uint32_t frames=w[1], lost=w[2], decQMax=w[13], echoSeq=w[15], hold=w[16];
    // RTT proxy: time since the echoed frame finished sending, minus the receiver's hold time.
    pthread_mutex_lock(&txLock);
    BOOL have=sendDoneValid[echoSeq%128]&&sendDoneSeq[echoSeq%128]==echoSeq; double done=have?sendDoneT[echoSeq%128]:0;
    pthread_mutex_unlock(&txLock);
    double rttMs=0;
    pthread_mutex_lock(&statLock);
    memcpy(lastRpt,w,sizeof(lastRpt)); haveRpt=YES;
    if (have) { double rtt=(now-done)*1000-hold/1000.0; if (rtt>0 && rtt<2000) { pdh_add(&hRtt,rtt); rttMs=rtt; atomic_store(&lastRttUs,(uint64_t)(rtt*1000.0)); } }
    pthread_mutex_unlock(&statLock);
    // Exact receiver accounting (cumulative counters when the iPad negotiated REPORT2; legacy delta sums otherwise).
    pthread_mutex_lock(&recLock); pdra_add(&racct,w,nwords); pthread_mutex_unlock(&recLock);
    // Receiver capacity: if its decode queue backs up, offer fewer frames; probe back up slowly (unchanged from v0.9.0; shown in [DROP] as "receiver cap").
    int cap=atomic_load(&rxCapFPS);
    cap=pd_flow(&flow,cap,targetFPS,decQMax,frames,lost,now);
    if (cap!=atomic_load(&rxCapFPS)) { atomic_store(&rxCapFPS,cap); fprintf(stderr,"[FLOW] receiver capacity hint %d FPS (decode queue max %u)\n",cap,decQMax); }
    // Bitrate: pd_cc.h. Fixed mode is reported but never changed; an idle screen is not evidence; a delivery collapse is not idle.
    uint64_t tf=atomic_load(&cTotFrames), tb=atomic_load(&cTotBytes);
    double el=ccLastT>0?now-ccLastT:0.25; if(el<0.05)el=0.05;
    PDCCSample sm={now,w[0],frames,lost,w[6],w[7],decQMax,w[14],w[9],rttMs,(double)(tb-ccLastBytes)*8.0/el/1000.0,(uint32_t)(tf-ccLastFrames)};
    ccLastT=now; ccLastFrames=tf; ccLastBytes=tb;
    pthread_mutex_lock(&recLock); PDCCOut o=pdcc_update(&cc,&sm); pthread_mutex_unlock(&recLock);
    if (o.changed) {
        int b=atomic_load(&desiredKbps); atomic_store(&desiredKbps,o.kbps); applySenderRates();
        fprintf(stderr,"[ADAPT] bitrate %d -> %d kbps (%s) | lost=%u nacks=%u reasm p95=%.1f ms goodput=%.0f kbps queue delay %.1f ms\n",b,o.kbps,o.reason,lost,w[6],w[7]/1000.0,o.goodputKbps,o.queueDelayMs);
    }
    // Content-aware encoder rate (pd_content.h): classify from NEW-content frames/non-key bytes this interval; never above the CC target.
    {   uint64_t kf=atomic_load(&cTotKeys), kb=atomic_load(&cTotKeyBytes);
        uint32_t dF=(uint32_t)((tf-ctLastF)-(kf-ctLastKF)); uint64_t dB=(tb-ctLastB)-(kb-ctLastKB);
        ctLastF=tf; ctLastB=tb; ctLastKF=kf; ctLastKB=kb;
        pthread_mutex_lock(&recLock); int fixedCC=cc.fixed, minK=cc.minKbps; pthread_mutex_unlock(&recLock);
        int ccK=atomic_load(&desiredKbps);
        if (fixedCC) { atomic_store(&encKbps,ccK); }
        else {
            PDContentClass before=content.cls; pdc_classify(&content,now,el,dF,dB); int chg=0; int e=pdc_encoder_kbps(&content,now,ccK,minK,&chg);
            if (chg) { atomic_store(&encKbps,e); atomic_fetch_add(&cContentChanges,1); fprintf(stderr,"[CONTENT] class %s%s | %.1f new frames/s | encoder %d kbps (CC target %d kbps)\n",pdc_name(content.cls),content.cls!=before?" (changed)":"",dF/el,e,ccK); }
        }
    }
    if (o.atFloor && !ccFloorLogged) { ccFloorLogged=YES; fprintf(stderr,"[ADAPT] AT BITRATE FLOOR (%d kbps): the link cannot sustain more; quality is NOT being hidden by other means\n",o.kbps); }
    else if (!o.atFloor) ccFloorLogged=NO;
}
static void handleIDRRequest(const uint8_t *p,size_t n){
    static uint32_t legacyAttempt=0;   // feedbackQueue only
    uint32_t failedSeq=pd_g32(p), reason=pd_g32(p+4), epoch=1, attempt;
    if (n>=16) { epoch=pd_g32(p+8); attempt=pd_g32(p+12); } else attempt=legacyAttempt++;   // legacy peers: no epoch; every request is a "new" attempt
    atomic_fetch_add(&cIdrReq,1);
    double rtt=(double)atomic_load(&lastRttUs)/1e6; if (rtt<=0) rtt=0.010;
    pthread_mutex_lock(&recLock); PDSRDecision d=pdsr_request(&srec,monotonicSeconds(),epoch,attempt,failedSeq,rtt); pthread_mutex_unlock(&recLock);
    if (d==PDSR_ACCEPT) { atomic_store(&forceIDR,true); atomic_fetch_add(&cIdrOK,1); fprintf(stderr,"[IDR-REQ] accept: receiver lost seq %u (reason %u, epoch %u, attempt %u)\n",failedSeq,reason,epoch,attempt); }
    else { atomic_fetch_add(&cIdrIgn,1); static unsigned shown=0; if (shown++<20) fprintf(stderr,"[IDR-REQ] %s: seq %u epoch %u attempt %u\n",pdsr_str(d),failedSeq,epoch,attempt); }
}
static void handleNack(const uint8_t *p,size_t n){
    if (n<8||!udpMode||!senderUp) return;
    uint32_t seq=pd_g32(p), np=pd_g32(p+4); if (np==0||np>16||n<8+np*4) return;
    uint16_t rg[32]; for (uint32_t i=0;i<np;i++){rg[2*i]=(uint16_t)pd_g16(p+8+4*i);rg[2*i+1]=(uint16_t)pd_g16(p+10+4*i);}
    atomic_fetch_add(&cNack,1);
    double now=monotonicSeconds(); void *owner=NULL; const uint8_t *data=NULL; uint32_t len=0; uint64_t pts=0; BOOL key=NO; double sentAt=0;
    pthread_mutex_lock(&txLock);
    PDTxEnt *e=pdtx_find(&txRing,seq,now);
    if (e && pdtx_reserve_repair(e,rg,np,now)) { owner=e->owner; CFRetain(owner); data=e->data; len=e->len; pts=e->pts; key=e->key; sentAt=e->sent; }
    pthread_mutex_unlock(&txLock);
    if (!owner) { atomic_fetch_add(&cNackMiss,1); return; }   // expired or over its retransmit cap: receiver will resync
    // Queue the repair (bounded, deduped, deadline-expiring); the sender thread paces it. This thread NEVER sleeps.
    if (pds_repair(&sender,0.40,seq,pts,key?1:0,data,len,owner,sentAt,rg,np)==0) atomic_fetch_add(&cRetxSupp,1);
    CFRelease(owner);   // pd_sq_repair took its own reference if it kept the entry
}
static void handleHello(const uint8_t *p,size_t n){
    PDHello h; if (!pd_unpack_hello(p,n,&h)) { fprintf(stderr,"[HELLO] malformed reply ignored\n"); return; }
    atomic_store(&peerCaps,h.caps); peerVersion=h.version; atomic_store(&helloSeen,true);
    fprintf(stderr,"[HELLO] iPad v%u.%u.%u caps=0x%x (report2=%d idr2=%d aux=%d cursor=%d asyncdec=%d) generation %u\n",(h.version>>16)&0xFF,(h.version>>8)&0xFF,h.version&0xFF,h.caps,
        !!(h.caps&PD_CAP_REPORT2),!!(h.caps&PD_CAP_IDR2),!!(h.caps&PD_CAP_AUX),!!(h.caps&PD_CAP_CURSOR),!!(h.caps&PD_CAP_ASYNCDEC),h.generation);
}
static void handleFeedback(uint32_t type,const uint8_t *p,size_t n){
    atomic_store(&lastFeedbackNS,(uint64_t)(monotonicSeconds()*1e9));
    if (type==PD_C_REPORT && n>=PD_REPORT_WORDS_V2*4) { uint32_t w[PD_REPORT_WORDS_V2]; for(uint32_t i=0;i<PD_REPORT_WORDS_V2;i++)w[i]=pd_g32(p+4*i); handleReport(w,PD_REPORT_WORDS_V2); }
    else if (type==PD_C_REPORT && n>=PD_REPORT_WORDS*4) { uint32_t w[PD_REPORT_WORDS]; for(uint32_t i=0;i<PD_REPORT_WORDS;i++)w[i]=pd_g32(p+4*i); handleReport(w,PD_REPORT_WORDS); }
    else if (type==PD_C_IDR && n>=8) handleIDRRequest(p,n);
    else if (type==PD_C_NACK) handleNack(p,n);
    else if (type==PD_C_HELLO) handleHello(p,n);
}

// One thread owns all feedback: UDP datagrams (NACK/report/IDR) and TCP control (reports in tcp mode, EOF detection).
static void feedbackLoop(void){
    uint8_t dg[2048]; uint8_t *tbuf=malloc(4096); size_t tgot=0; double nextPing=monotonicSeconds()+1.0;
    while (alive()) {
        struct pollfd fds[2]; int nf=0, ui=-1;
        if (udpMode) { ui=nf; fds[nf++]=(struct pollfd){.fd=udpSock,.events=POLLIN}; }
        int ti=nf; fds[nf++]=(struct pollfd){.fd=sock,.events=POLLIN};
        int r=poll(fds,nf,100);
        if (r<0&&errno==EINTR) continue; if (r<0) break;
        beat(&hbFeedback);
        if (ui>=0 && (fds[ui].revents&POLLIN)) {
            for (int i=0;i<64;i++) {
                ssize_t n=recv(udpSock,dg,sizeof dg,MSG_DONTWAIT);
                if (n<0&&errno==EINTR) { i--; continue; }
                if (n<0) break;   // EAGAIN, or ECONNREFUSED if the peer is gone: control TCP will report it
                if (n>=(ssize_t)PD_FHDR && pd_g32(dg)==PD3_FMAGIC && pd_g32(dg+4)==udpToken) {
                    uint32_t len=pd_g32(dg+12); if (len<=(uint32_t)n-PD_FHDR) handleFeedback(pd_g32(dg+8),dg+PD_FHDR,len);
                }
            }
        }
        if (fds[ti].revents&(POLLIN|POLLHUP|POLLERR)) {
            ssize_t n=recv(sock,tbuf+tgot,4096-tgot,MSG_DONTWAIT);
            if (n<0&&(errno==EINTR||errno==EAGAIN||errno==EWOULDBLOCK)) {}
            else if (n<=0) { if (!atomic_load(&closing)) { fprintf(stderr,"[TRANSPORT] control connection closed by iPad\n"); transportFail(); } break; }
            else {
                tgot+=(size_t)n;
                while (tgot>=16) {
                    uint32_t type=pd_g32(tbuf), len=pd_g32(tbuf+4);
                    if (len>4096-16) { fprintf(stderr,"[TRANSPORT] bad control message\n"); transportFail(); break; }
                    if (tgot<16+len) break;
                    if (type==PD_C_BYE) { fprintf(stderr,"[TRANSPORT] iPad closed session\n"); transportFail(); break; }
                    handleFeedback(type,tbuf+16,len);
                    memmove(tbuf,tbuf+16+len,tgot-16-len); tgot-=16+len;
                }
            }
        }
        double now=monotonicSeconds();
        if (now>=nextPing) { nextPing=now+1.0; if (!sendMsg(PD_C_PING,0,0,NULL,0)&&!atomic_load(&closing)) { transportFail(); break; } }
    }
    free(tbuf);
}

// -------------------------------------------------------------- capture ---
@interface Capture : NSObject <SCStreamOutput, SCStreamDelegate>
@property(nonatomic) int fps;
@property(nonatomic) CVImageBufferRef lastImage;   // capture queue only; used to emit an IDR on an idle screen
@property(nonatomic) CMTime lastPTS;
- (void)reencodeForIDR;
@end

static double capLastAdmit=0, capLastIDR=0;
static PDScheduler scheduler;

@implementation Capture
- (void)dealloc { if (_lastImage) CVBufferRelease(_lastImage); }

- (BOOL)submit:(CVImageBufferRef)image pts:(CMTime)pts key:(BOOL)key now:(double)now {
    double *submitted = malloc(sizeof(double)); if (!submitted) return NO;
    *submitted = now; capLastAdmit = now;
    atomic_fetch_add(&encInFlight,1);
    NSDictionary *frameOptions=nil;
    if (key) {
        atomic_store(&forceIDR,false); atomic_store(&awaitingKey,true); capLastIDR=now;
        frameOptions=@{(__bridge NSString *)kVTEncodeFrameOptionKey_ForceKeyFrame:@YES};
    }
    OSStatus result = VTCompressionSessionEncodeFrame(encoder,image,pts,CMTimeMake(1, self.fps),(__bridge CFDictionaryRef)frameOptions,submitted,NULL);
    if (result != noErr) {
        free(submitted); atomic_fetch_sub(&encInFlight,1);
        NSLog(@"[ENCODER] Submit error: %d", (int)result);
        atomic_store(&failed, true); return NO;
    }
    return YES;
}

// A static desktop produces no capture callbacks, so an on-demand IDR would wait for the next screen change.
// Re-encode the last captured buffer instead (runs on the capture queue; PTS stays strictly increasing).
- (void)reencodeForIDR {
    double now=monotonicSeconds();
    if (!alive() || !_lastImage || !atomic_load(&forceIDR) || now-capLastIDR<PD_MIN_IDR_GAP || now-capLastAdmit<0.05) return;
    if (atomic_load(&encInFlight)>=PD_ENC_INFLIGHT) return;
    CMTime pts=CMTimeAdd(_lastPTS,CMTimeMake(1,1000)); _lastPTS=pts;
    if ([self submit:_lastImage pts:pts key:YES now:now]) fprintf(stderr,"[IDR-REQ] idle screen: re-encoding last frame as IDR\n");
}

- (void)stream:(SCStream *)stream didOutputSampleBuffer:(CMSampleBufferRef)sample ofType:(SCStreamOutputType)type {
    if (type != SCStreamOutputTypeScreen || !alive()) return;
    beat(&hbCapture);
    if (!CMSampleBufferIsValid(sample)) return;
    CVImageBufferRef image = CMSampleBufferGetImageBuffer(sample);
    if (!image) return;
    CFArrayRef array = CMSampleBufferGetSampleAttachmentsArray(sample, false);
    if (array && CFArrayGetCount(array)) {
        NSDictionary *info = (__bridge NSDictionary *)CFArrayGetValueAtIndex(array, 0);
        NSNumber *status = info[SCStreamFrameInfoStatus];
        if (status) { NSInteger st=status.integerValue; if (st>=0 && st<8) atomic_fetch_add(&cScStatus[st],1);   // SCFrameStatus: 0 complete 1 idle 2 blank 3 suspended 4 started 5 stopped
            if (st != SCFrameStatusComplete) return; }   // idle/blank: nothing changed on screen
    }
    static size_t lastW=0,lastH=0; static double lastCap=0;
    size_t cw=CVPixelBufferGetWidth(image),ch=CVPixelBufferGetHeight(image);
    if(cw!=lastW||ch!=lastH){fprintf(stderr,"[RESOLUTION] Capture buffer / encoder input: %zux%zu | pixel format %08x\n",cw,ch,(unsigned)CVPixelBufferGetPixelFormatType(image));lastW=cw;lastH=ch;}
    double now=monotonicSeconds();
    if (lastCap) hist(&hCap,(now-lastCap)*1000);   // gaps here = screen idle, not transport stalls
    lastCap=now; atomic_fetch_add(&cCapture,1);
    CMTime pts=CMSampleBufferGetPresentationTimeStamp(sample);
    atomic_fetch_add(&cCapFrameId,1);
    {   // capture profiling: SCK's own PTS cadence (is the OS delivering unique frames at 60 Hz?) and a latency PROXY (host clock minus SCK PTS)
        static double lastPtsS=-1; double ps=CMTimeGetSeconds(pts);
        if (lastPtsS>=0 && ps>lastPtsS) { double g=(ps-lastPtsS)*1000.0; hist(&hPtsGap,g); if (g>1.5*1000.0/self.fps) atomic_fetch_add(&cScLate,1); if (g<0.5*1000.0/self.fps) atomic_fetch_add(&cScAliased,1); }
        lastPtsS=ps;
        double hostS=CMTimeGetSeconds(CMClockGetTime(CMClockGetHostTimeClock())); if (hostS>ps && hostS-ps<1.0) hist(&hCapLat,(hostS-ps)*1000.0);
    }
    if (_lastImage) CVBufferRelease(_lastImage);
    _lastImage=CVBufferRetain(image); _lastPTS=pts;

    int want=atomic_load(&encKbps);
    if (want!=atomic_load(&appliedKbps)) {
        if (setProperty(kVTCompressionPropertyKey_AverageBitRate,(__bridge CFNumberRef)@(want*1000))) {
            atomic_store(&appliedKbps,want); applyRateLimit(want); fprintf(stderr,"[ADAPT] Encoder bitrate applied: %d kbps\n",want);
        } else atomic_store(&encKbps,atomic_load(&appliedKbps));
    }
    // A key frame that never emerged (encoder ignored the request) must not leave us discarding deltas forever.
    if (atomic_load(&awaitingKey) && !atomic_load(&forceIDR) && now-capLastIDR>0.5) atomic_store(&forceIDR,true);
    // ---- admission: the only place frames are dropped, always before encoding.
    BOOL wantKey = atomic_load(&forceIDR) && now-capLastIDR>=PD_MIN_IDR_GAP;
    if (!wantKey) {
        BOOL backlog = atomic_load(&txQueued)>=PD_TX_BACKLOG_FRAMES || (udpMode && senderUp && pds_queued(&sender)>=PD_SQ_FRAMES-1);   // sender-queue backlog counts too
        if (!udpMode && !backlog) { int nw=0; socklen_t l=sizeof nw; if(getsockopt(sock,SOL_SOCKET,SO_NWRITE,&nw,&l)==0 && nw>PD_TCP_BACKLOG_BYTES) backlog=YES; }
        if (backlog) { atomic_fetch_add(&dBacklog,1); return; }
        if (atomic_load(&encInFlight)>=PD_ENC_INFLIGHT) { atomic_fetch_add(&dEnc,1); return; }
    }
    if (!wantKey && !pd_schedule(&scheduler,now,atomic_load(&rxCapFPS),targetFPS)) {atomic_fetch_add(&dCap,1);return;}
    [self submit:image pts:pts key:wantKey now:now];
}
- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error {
    NSLog(@"[CAPTURE] Interrupted code=%ld %@; restart host to recover", (long)error.code,error);
    atomic_store(&failed, true);
}
@end

// ------------------------------------------------------------ diagnostics ---
static void printStats(double elapsed){
    uint64_t fr=atomic_exchange(&cFrames,0), by=atomic_exchange(&cBytes,0), ky=atomic_exchange(&cKeys,0), kb=atomic_exchange(&cKeyBytes,0);
    uint64_t wire=atomic_exchange(&cWire,0), pk=0, rp=0, rb=0, rs=atomic_exchange(&cRetxSupp,0);
    static uint64_t pDg=0,pWire=0,pRep=0,pErr=0; uint64_t sdg=0,swire=0,srepDg=0,serr=0,seagain=0,qNow=0,qMax=0,rExp=0,rOvf=0,rDup=0,rBud=0,fFull=0,stl=0;
    if (senderUp) { pthread_mutex_lock(&sender.m); sdg=sender.dgSent; swire=sender.wireBytes; srepDg=sender.q.repDg; serr=sender.sendErr; seagain=sender.eagain; qNow=sender.q.fn; qMax=sender.maxQueueFrames;
        rExp=sender.q.repExpired; rOvf=sender.q.repOverflow; rDup=sender.q.repDeduped; rBud=sender.q.repBudgetDrop; fFull=sender.q.frameFull; stl=sender.q.staleFlushed; pthread_mutex_unlock(&sender.m);
        pk=sdg-pDg; wire+=swire-pWire; rp=srepDg-pRep; rb=rp*PD_CHUNK; pDg=sdg; pWire=swire; pRep=srepDg; }
    else { pDg=pWire=pRep=pErr=0; }
    uint64_t nk=atomic_exchange(&cNack,0), nm=atomic_exchange(&cNackMiss,0), iq=atomic_exchange(&cIdrReq,0), io=atomic_exchange(&cIdrOK,0), ii=atomic_exchange(&cIdrIgn,0), se=0; if (senderUp) { se=(serr+seagain)-pErr; pErr=serr+seagain; }
    uint64_t de=atomic_exchange(&dEnc,0), db=atomic_exchange(&dBacklog,0), dc=atomic_exchange(&dCap,0), dd=atomic_exchange(&dDep,0), ds=atomic_exchange(&dStale,0), cap=atomic_exchange(&cCapture,0);
    pthread_mutex_lock(&statLock);
    PDHist c=hCap,e=hEnc,q=hQueue,s=hSend,k=hKeySend,r=hRtt,pg=hPtsGap,cl=hCapLat; uint32_t w[PD_REPORT_WORDS]; memcpy(w,lastRpt,sizeof w); BOOL hr=haveRpt;
    uint64_t rms=rxReportMS,rpresents=rxPresented,rf=rxFrames,rl=rxLost; unsigned reports=rxReports; uint32_t worstGap=rxWorstGap;
    rxReportMS=rxPresented=rxFrames=rxLost=0;rxReports=rxWorstGap=0;haveRpt=NO;
    pdh_clear(&hCap);pdh_clear(&hEnc);pdh_clear(&hQueue);pdh_clear(&hSend);pdh_clear(&hKeySend);pdh_clear(&hRtt);pdh_clear(&hPtsGap);pdh_clear(&hCapLat);
    pthread_mutex_unlock(&statLock);
    uint64_t scs[6]; for (int i=0;i<6;i++) scs[i]=atomic_exchange(&cScStatus[i],0); uint64_t late=atomic_exchange(&cScLate,0), alias=atomic_exchange(&cScAliased,0);
    fprintf(stderr,"[TX] sent %.1f FPS | media %.2f Mbps | wire %.2f Mbps | key %llu (%llu B) | target %d kbps | rx cap %d FPS | capture %.1f FPS\n",fr/elapsed,by*8.0/elapsed/1e6,wire*8.0/elapsed/1e6,(unsigned long long)ky,(unsigned long long)kb,atomic_load(&appliedKbps),atomic_load(&rxCapFPS),cap/elapsed);
    fprintf(stderr,"[DROP] before-encode: encoder busy %llu | tx backlog %llu | receiver cap %llu || after-encode: awaiting-key %llu | stale %llu | send errors %llu\n",(unsigned long long)de,(unsigned long long)db,(unsigned long long)dc,(unsigned long long)dd,(unsigned long long)ds,(unsigned long long)se);
    fprintf(stderr,"[STAGE] capture gap ms p50/p95/p99/max %.1f/%.1f/%.1f/%.1f (n=%u) | encode %.1f/%.1f/%.1f/%.1f | tx queue %.1f/%.1f/%.1f/%.1f | send %.1f/%.1f/%.1f/%.1f | key send max %.1f\n",
        pdh_pct(&c,.5),pdh_pct(&c,.95),pdh_pct(&c,.99),c.max,c.n,pdh_pct(&e,.5),pdh_pct(&e,.95),pdh_pct(&e,.99),e.max,pdh_pct(&q,.5),pdh_pct(&q,.95),pdh_pct(&q,.99),q.max,pdh_pct(&s,.5),pdh_pct(&s,.95),pdh_pct(&s,.99),s.max,k.max);
    fprintf(stderr,"[NET] RTT proxy ms p50/p95/p99/max %.1f/%.1f/%.1f/%.1f (n=%u) | NACKs %llu (miss %llu) | retx %llu pkt %llu B (suppressed %llu) | IDR req %llu ok %llu coalesced %llu | pkts %llu\n",
        pdh_pct(&r,.5),pdh_pct(&r,.95),pdh_pct(&r,.99),r.max,r.n,(unsigned long long)nk,(unsigned long long)nm,(unsigned long long)rp,(unsigned long long)rb,(unsigned long long)rs,(unsigned long long)iq,(unsigned long long)io,(unsigned long long)ii,(unsigned long long)pk);
    fprintf(stderr,"[CAPTURE-PROF] SCFrameStatus complete/idle/blank/suspended/started/stopped %llu/%llu/%llu/%llu/%llu/%llu | SCK PTS gap ms p50/p95/p99/max %.1f/%.1f/%.1f/%.1f (n=%u; >1.5 periods %llu, <0.5 period %llu) | capture latency PROXY (host clock - SCK PTS) ms p50/p95/p99 %.1f/%.1f/%.1f (not display latency)\n",
        (unsigned long long)scs[0],(unsigned long long)scs[1],(unsigned long long)scs[2],(unsigned long long)scs[3],(unsigned long long)scs[4],(unsigned long long)scs[5],
        pdh_pct(&pg,.5),pdh_pct(&pg,.95),pdh_pct(&pg,.99),pg.max,pg.n,(unsigned long long)late,(unsigned long long)alias,pdh_pct(&cl,.5),pdh_pct(&cl,.95),pdh_pct(&cl,.99));
    if (senderUp) fprintf(stderr,"[SENDER] datagrams %llu | queue frames now/max %llu/%llu | EAGAIN+errors %llu | repair (cumulative) expired %llu overflow %llu deduped %llu budget-drop %llu | queue-full %llu | stale-flushed %llu | aux %s\n",
        (unsigned long long)pk,(unsigned long long)qNow,(unsigned long long)qMax,(unsigned long long)se,(unsigned long long)rExp,(unsigned long long)rOvf,(unsigned long long)rDup,(unsigned long long)rBud,(unsigned long long)fFull,(unsigned long long)stl,atomic_load(&auxState)==2?"up":"down");
    if (hr) fprintf(stderr,"[RX-LAST] frames %u lost %u | chunks %u fec %u retx %u nacks %u | reasm p95 %.1f ms | decode avg/p95/max %.1f/%.1f/%.1f ms | presented %u (%.1f FPS) | present gap p99 %.1f ms | arrival-to-draw p95 %.1f ms | decode queue max %u | needKey %u\n",
        w[1],w[2],w[3],w[4],w[5],w[6],w[7]/1000.0,w[8]/1000.0,w[9]/1000.0,w[10]/1000.0,w[11],w[0]?w[11]*1000.0/w[0]:0,w[12]/1000.0,w[19]/1000.0,w[13],w[18]);
    pthread_mutex_lock(&recLock); PDRxWin rw=pdra_window(&racct); uint64_t idrc[5]; memcpy(idrc,srec.counts,sizeof idrc); pthread_mutex_unlock(&recLock);
    (void)rms;(void)rf;(void)rl;(void)rpresents;(void)reports;(void)worstGap;
    if(rw.reports)fprintf(stderr,"[RX-WINDOW] reports=%llu (missing %llu, reordered %llu)%s | coverage=%llu ms | completed=%llu lost=%llu | draws=%llu (%.2f FPS over coverage) | max-of-report present-gap p99=%.1f ms (NOT a global p99) | active-gap p99 max=%.1f ms | stalls=%u vsync-missed=%u\n",
        (unsigned long long)rw.reports,(unsigned long long)rw.missing,(unsigned long long)rw.reordered,rw.legacy?" [legacy 20-word reports: coverage understates wall time]":"",(unsigned long long)rw.coverageMs,(unsigned long long)rw.completed,(unsigned long long)rw.lost,(unsigned long long)rw.presented,rw.presentedFps,rw.maxOfReportP99Us/1000.0,rw.maxActiveGapP99Us/1000.0,rw.stalls,rw.vsyncMissed);
    fprintf(stderr,"[RECOVERY-HOST] IDR decisions accept/stale-epoch/in-flight/coalesced/rate-limited %llu/%llu/%llu/%llu/%llu (cumulative) | session %u generation %u | peer HELLO %s caps 0x%x\n",(unsigned long long)idrc[0],(unsigned long long)idrc[1],(unsigned long long)idrc[2],(unsigned long long)idrc[3],(unsigned long long)idrc[4],sessionCounter,generationId,atomic_load(&helloSeen)?"yes":"NO (legacy)",atomic_load(&peerCaps));
    double nowS=monotonicSeconds();
    fprintf(stderr,"[HEARTBEAT] ms since progress: capture %.0f | encoder %.0f | send %.0f | feedback %.0f | main %.0f || tx queued %d | encoder in flight %d | forceIDR %d | awaitingKey %d\n",
        beatAge(&hbCapture,nowS),beatAge(&hbEncoder,nowS),beatAge(&hbSend,nowS),beatAge(&hbFeedback,nowS),beatAge(&hbMain,nowS),atomic_load(&txQueued),atomic_load(&encInFlight),(int)atomic_load(&forceIDR),(int)atomic_load(&awaitingKey));
    unsigned long long dl=atomic_exchange(&logDropped,0); if(dl) fprintf(stderr,"[LOG] %llu log lines dropped (terminal too slow)\n",dl);
}
static void startReporter(void){
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0), ^{
        double last=monotonicSeconds();
        while(!stopping){
            usleep(500000); if(!atomic_load(&diagActive))continue;
            double now=monotonicSeconds();
            if (now-last>=2.0) { printStats(now-last); last=now; }
        }
    });
}

static void resetGeneration(int kbps){
    atomic_store(&failed,false);atomic_store(&closing,false);
    atomic_store(&encInFlight,0);atomic_store(&txQueued,0);atomic_store(&forceIDR,false);atomic_store(&awaitingKey,false);
    atomic_store(&haveKey,false);atomic_store(&lastKeySeq,0);atomic_store(&rxCapFPS,targetFPS);
    atomic_store(&hbCapture,0);atomic_store(&hbEncoder,0);atomic_store(&hbSend,0);atomic_store(&hbFeedback,0);atomic_store(&hbMain,0);
    atomic_store(&desiredKbps,kbps);atomic_store(&encKbps,kbps);atomic_store(&appliedKbps,kbps);
    atomic_store(&lastFeedbackNS,(uint64_t)(monotonicSeconds()*1e9));
    atomic_store(&cWire,0);atomic_store(&cFrames,0);atomic_store(&cBytes,0);atomic_store(&cKeys,0);atomic_store(&cKeyBytes,0);atomic_store(&cPkts,0);
    atomic_store(&dEnc,0);atomic_store(&dBacklog,0);atomic_store(&dCap,0);atomic_store(&dDep,0);atomic_store(&dStale,0);atomic_store(&cCapture,0);
    pthread_mutex_lock(&statLock);pdh_clear(&hCap);pdh_clear(&hEnc);pdh_clear(&hQueue);pdh_clear(&hSend);pdh_clear(&hKeySend);pdh_clear(&hRtt);haveRpt=NO;rxReportMS=rxPresented=rxFrames=rxLost=0;rxReports=rxWorstGap=0;pthread_mutex_unlock(&statLock);
    scheduler=(PDScheduler){0};flow=(PDFlow){0};capLastAdmit=capLastIDR=0;
    pdtx_init(&txRing,8u<<20,0.40);nextSeq=0;memset(sendDoneValid,0,sizeof sendDoneValid);
    configLogged=NO;
    generationId++; PD_STORE(&connCancel,0); ccFloorLogged=NO; ccLastT=0; ccLastFrames=ccLastBytes=0;
    atomic_store(&cTotFrames,0);atomic_store(&cTotBytes,0);atomic_store(&cTotKeys,0);atomic_store(&cTotKeyBytes,0);ctLastF=ctLastB=ctLastKF=ctLastKB=0;pdcontent_init(&content);atomic_store(&cDropQFull,0);atomic_store(&lastRttUs,0);
    atomic_store(&helloSeen,false);atomic_store(&peerCaps,0);peerVersion=0;atomic_store(&auxState,0);touchSock=-1;
    for(int i=0;i<8;i++)atomic_store(&cScStatus[i],0); atomic_store(&cScLate,0);atomic_store(&cScAliased,0);atomic_store(&cCapFrameId,0);
    pthread_mutex_lock(&statLock);pdh_clear(&hPtsGap);pdh_clear(&hCapLat);pthread_mutex_unlock(&statLock);
    pthread_mutex_lock(&recLock); pdsr_init(&srec); pdcc_init(&cc,kbps,adaptive?minBitrate*1000:kbps,adaptive?maxBitrate*1000:kbps,adaptive?0:1); pdra_init(&racct); pthread_mutex_unlock(&recLock);
    touchQueue=nil;transportQueue=nil;feedbackQueue=nil;
}

// ---- display reconfiguration / clamshell recovery (best effort, UNVERIFIED on hardware) ----
// After a lid close/open the pointer can end up on no active display. If it is not inside any active display, warp it to the
// target display's centre. Never moves a pointer that is on a valid display.
static volatile sig_atomic_t pdDisplayChanged = 0;
static void pdDisplayCB(CGDirectDisplayID d, CGDisplayChangeSummaryFlags flags, void *u){ (void)d;(void)u; if (flags & (kCGDisplayAddFlag|kCGDisplayRemoveFlag|kCGDisplayEnabledFlag|kCGDisplayDisabledFlag|kCGDisplaySetModeFlag|kCGDisplayDesktopShapeChangedFlag)) pdDisplayChanged=1; atomic_store(&curGeomDirty,1); }
static void pdCursorRecover(CGDirectDisplayID did,const char *why){
    CGEventRef e=CGEventCreate(NULL); if(!e)return; CGPoint p=CGEventGetLocation(e); CFRelease(e);
    CGDirectDisplayID found[8]; uint32_t n=0; CGGetDisplaysWithPoint(p,8,found,&n);
    if(n>0){ fprintf(stderr,"[DISPLAY] %s: pointer (%.0f,%.0f) is on %u active display(s); no recovery needed\n",why,p.x,p.y,n); return; }
    if(!CGDisplayIsActive(did)){ fprintf(stderr,"[DISPLAY] %s: pointer lost and target display %u not active yet; will retry on next change\n",why,did); return; }
    CGRect b=CGDisplayBounds(did); CGPoint c=CGPointMake(CGRectGetMidX(b),CGRectGetMidY(b));
    CGWarpMouseCursorPosition(c); CGAssociateMouseAndMouseCursorPosition(true);
    fprintf(stderr,"[DISPLAY] %s: pointer was on no active display; warped to centre of display %u (%.0f,%.0f)\n",why,did,c.x,c.y);
}
static BOOL recvAll(int fd,void *buf,size_t n){
    uint8_t *p=buf; while(n){ssize_t k=recv(fd,p,n,0);if(k<0&&errno==EINTR)continue;if(k<=0)return NO;p+=k;n-=(size_t)k;}return YES;
}

static int runGeneration(const char **argv, CGDirectDisplayID did,int w,int h,int fps,int port,int kbps,BOOL touchEnabled,BOOL keepAwake){
        __block SCDisplay *target = nil;
        for (int attempt = 0; attempt < 10 && !target && !stopping; attempt++) {
            __block BOOL done = NO;
            [SCShareableContent getShareableContentExcludingDesktopWindows:NO onScreenWindowsOnly:NO
                completionHandler:^(SCShareableContent *content, NSError *error) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        for (SCDisplay *item in content.displays) { if (item.displayID == did) { target = item; break; } }
                        if (error) NSLog(@"[CAPTURE] %@", error);
                        done = YES;
                    });
                }];
            while (!done && !stopping) [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
            if (!target) [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
        }
        if (!target) { NSLog(@"[ERROR] Display not found by ScreenCaptureKit"); return 6; }

        NSDictionary *spec = @{ (__bridge NSString *)kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: @YES };
        OSStatus result = VTCompressionSessionCreate(kCFAllocatorDefault, w, h, kCMVideoCodecType_H264,
            (__bridge CFDictionaryRef)spec, NULL, NULL, encoded, NULL, &encoder);
        if (result != noErr) { NSLog(@"[ERROR] Hardware encoder: %d", (int)result); return 7; }

        setProperty(kVTCompressionPropertyKey_RealTime, kCFBooleanTrue);
        setProperty(kVTCompressionPropertyKey_AllowFrameReordering, kCFBooleanFalse);
        setProperty(kVTCompressionPropertyKey_ProfileLevel, kVTProfileLevel_H264_Baseline_AutoLevel);
        setProperty(kVTCompressionPropertyKey_ExpectedFrameRate, (__bridge CFNumberRef)@(fps));
        setProperty(kVTCompressionPropertyKey_AverageBitRate, (__bridge CFNumberRef)@(kbps * 1000));
        applyRateLimit(kbps);
        // Loss recovery uses on-demand IDRs; the periodic one is only a self-heal. A 2 s GOP forced a large
        // key frame every 2-4 s (v0.7.7.7 logs: 37-60 IDRs per ~4 min, up to 523 KB each).
        setProperty(kVTCompressionPropertyKey_MaxKeyFrameInterval, (__bridge CFNumberRef)@(fps * PD_KEY_INTERVAL_S));
        setProperty(kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration, (__bridge CFNumberRef)@(PD_KEY_INTERVAL_S));

        result = VTCompressionSessionPrepareToEncodeFrames(encoder);
        if (result != noErr) { NSLog(@"[ERROR] Encoder prepare: %d", (int)result); return 7; }

        // ---- connect: hard deadline, cancellable, non-blocking from the first byte (v0.9.0: blocking connect + 2 s SO_RCVTIMEO reads).
        // NOTE: SO_SNDBUF is deliberately NOT set (v0.7.7.7 pinned it to 64 KB, which disables macOS autotuning).
        struct sockaddr_in addr = {0};
        addr.sin_family = AF_INET; addr.sin_port = htons(port);
        struct addrinfo hints = {0}, *resolved = NULL;
        hints.ai_family = AF_INET; hints.ai_socktype = SOCK_STREAM;
        int resolveError = getaddrinfo(argv[1], NULL, &hints, &resolved);
        if (resolveError || !resolved) { fprintf(stderr, "[CONNECT] Cannot resolve %s: %s\n", argv[1], gai_strerror(resolveError)); return 8; }
        addr.sin_addr = ((struct sockaddr_in *)resolved->ai_addr)->sin_addr;
        freeaddrinfo(resolved);
        fprintf(stderr,"[VERSION] PersonalDisplay %s (protocol v3 + HELLO extensions) | generation %u\n",PD_VERSION,generationId);
        fprintf(stderr,"[CONNECT] %s:%d | transport: %s | pacing: %s | bitrate %s %d..%d Mbps | start %d kbps\n",argv[1],port,udpMode?"UDP video + TCP control":"TCP",pacingEnabled?"on":"off",adaptive?"auto":"fixed",adaptive?minBitrate:maxBitrate,maxBitrate,kbps);
        { PDNStat cs; double t0=monotonicSeconds(); sock=pdn_connect(&addr,PD_CONNECT_S,&connCancel,&cs);
          if (sock<0) { fprintf(stderr,"[CONNECT] TCP connect failed: %s (errno %d: %s) after %.2f s [setup failure, will retry]\n",pdn_str(cs.r),cs.err,cs.err?strerror(cs.err):"-",monotonicSeconds()-t0); return 8; } }
        if (udpMode) udpToken=arc4random();
        { PDHClient hc=pdh_client(sock,udpMode?1:0,udpToken,PD_HANDSHAKE_S,&connCancel);
          if (hc.r!=PDH_OK) { fprintf(stderr,"[CONNECT] handshake failed: %s (errno %d, %zu/8 reply bytes)%s [setup failure, will retry]\n",pdh_str(hc.r),hc.err,hc.got,
                hc.r==PDH_MAGIC?"; the iPad app did not answer protocol v3 - install the matching 0.9.x iPad app":""); return 8; }
          if (udpMode) {
            uint32_t p=hc.port;
            udpSock=socket(AF_INET,SOCK_DGRAM,0); if(udpSock<0)return 8;
            struct sockaddr_in ua=addr; ua.sin_port=htons((uint16_t)p);
            int buf=1<<20; setsockopt(udpSock,SOL_SOCKET,SO_SNDBUF,&buf,sizeof(buf)); setsockopt(udpSock,SOL_SOCKET,SO_RCVBUF,&buf,sizeof(buf));
            if(connect(udpSock,(void*)&ua,sizeof(ua)))return 8;
            pdn_set_nonblock(udpSock);   // the sender thread never blocks in the kernel; a full socket buffer is counted as EAGAIN and repaired by NACK
            fprintf(stderr,"[UDP] Video datagrams to port %u | %u-byte chunks | XOR FEC %u+1 | NACK retransmit | feedback on the same UDP flow\n",p,PD_CHUNK,PD_GROUP);
          } }
        sessionCounter++;
        // ---- HELLO: extension negotiation (old iPads ignore unknown control types). Token binds the aux channel to THIS generation.
        arc4random_buf(auxToken,sizeof auxToken);
        { PDHello hh={(PD_CAP_ALL&~PD_CAP_ASYNCDEC),PD_VERSION_NUM,generationId,PD_HF_SYNC,{0}}; memcpy(hh.token,auxToken,16);   // ASYNCDEC is an iPad-side capability (informational); CURSOR enables the overlay engine (touch.h/pd_curhost.h)
          uint8_t hb[PD_HELLO_WORDS*4]; pd_pack_hello(hb,&hh);
          if (!sendMsg(PD_C_HELLO,(uint32_t)sizeof hb,generationId,hb,sizeof hb)) { fprintf(stderr,"[CONNECT] HELLO send failed\n"); return 8; } }
        if (udpMode) {
            pds_init(&sender,udpSock,udpToken,pdOwnerRetain,pdOwnerRelease,onFrameSent,onStaleFlushed,NULL);
            sender.staleAge=PD_STALE_P_MS/1000.0; senderUp=YES; applySenderRates();
            if (pds_start(&sender)!=0) { senderUp=NO; fprintf(stderr,"[ERROR] cannot start sender thread\n"); return 8; }
        }
        double helloAt=monotonicSeconds(); BOOL helloWarned=NO;   // iPad's reply is processed by feedbackLoop; the grace check runs in the main loop below
        CGDisplayRegisterReconfigurationCallback(pdDisplayCB,NULL);

        SCContentFilter *filter = [[SCContentFilter alloc] initWithDisplay:target excludingWindows:@[]];
        SCStreamConfiguration *config = [SCStreamConfiguration new];
        config.width = w; config.height = h;
        config.minimumFrameInterval = CMTimeMake(1, fps);
        config.queueDepth = 3;
        config.showsCursor = YES;
        config.capturesAudio = NO;
        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange;

        Capture *capture = [Capture new];
        capture.fps = fps;
        SCStream *stream = [[SCStream alloc] initWithFilter:filter configuration:config delegate:capture];
        dispatch_queue_t queue = dispatch_queue_create("personaldisplay.capture", DISPATCH_QUEUE_SERIAL);
        NSError *error = nil;
        if (![stream addStreamOutput:capture type:SCStreamOutputTypeScreen sampleHandlerQueue:queue error:&error]) { NSLog(@"[ERROR] %@", error); return 9; }

        transportQueue = dispatch_queue_create("personaldisplay.transport", DISPATCH_QUEUE_SERIAL);
        feedbackQueue = dispatch_queue_create("personaldisplay.feedback", DISPATCH_QUEUE_SERIAL);
        dispatch_async(feedbackQueue, ^{ feedbackLoop(); });
        // Cursor overlay: lets the cursor engine remove/restore the cursor baked into the capture (single cursor at all times).
        atomic_store(&curCapW,w);atomic_store(&curCapH,h);
        { SCStream *bakeStream=stream; SCStreamConfiguration *bakeCfg=config; _Atomic int *bakedFlag=NULL; (void)bakedFlag;
          pdBake=^BOOL(BOOL on){
            bakeCfg.showsCursor=on?YES:NO;
            dispatch_semaphore_t sem=dispatch_semaphore_create(0); __block BOOL ok=NO;
            [bakeStream updateConfiguration:bakeCfg completionHandler:^(NSError *err){ ok=(err==nil); if(err)NSLog(@"[CURSOR] updateConfiguration(showsCursor=%d) failed: %@",(int)on,err); dispatch_semaphore_signal(sem); }];
            if(dispatch_semaphore_wait(sem,dispatch_time(DISPATCH_TIME_NOW,(int64_t)(1.0*NSEC_PER_SEC)))!=0){ NSLog(@"[CURSOR] updateConfiguration timed out"); return NO; }
            return ok; }; }
        if(touchEnabled){touchQueue=dispatch_queue_create("personaldisplay.touch",DISPATCH_QUEUE_SERIAL);struct sockaddr_in taddr=addr;dispatch_async(touchQueue, ^{ touchManager(did,taddr); });}

        __block BOOL started = NO;
        [stream startCaptureWithCompletionHandler:^(NSError *error) {
            if (error) { NSLog(@"[CAPTURE] Start error: %@", error); atomic_store(&failed, true); }
            dispatch_async(dispatch_get_main_queue(), ^{ started = YES; });
        }];
        while (!started && !stopping && !atomic_load(&failed)) [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        if (!atomic_load(&failed) && !stopping) NSLog(@"[H264] Streaming started | %d kbps", kbps);

        fprintf(stderr,"[SHAPING] pacing=%s rate=%s\n",pacingEnabled?"on":"off",paceMbpsFixed?"fixed":"5x bitrate (40..150 Mbps)");
        atomic_store(&diagActive,true);
        while (!stopping && !atomic_load(&failed)) {
            beat(&hbMain);
            if(keepAwake)pdPowerTick();
            static size_t logicalW=0,logicalH=0,backW=0,backH=0;
            CGDisplayModeRef current=CGDisplayCopyDisplayMode(did);
            if(current){size_t lw=CGDisplayModeGetWidth(current),lh=CGDisplayModeGetHeight(current),bw=CGDisplayModeGetPixelWidth(current),bh=CGDisplayModeGetPixelHeight(current);
                if(lw!=logicalW||lh!=logicalH||bw!=backW||bh!=backH){fprintf(stderr,"[RESOLUTION] Display logical %zux%zu | mode pixels %zux%zu | capture configured %dx%d | refresh %.2f\n",lw,lh,bw,bh,w,h,CGDisplayModeGetRefreshRate(current));logicalW=lw;logicalH=lh;backW=bw;backH=bh;}CGDisplayModeRelease(current);}
            double now=monotonicSeconds();
            double silent=now-(double)atomic_load(&lastFeedbackNS)/1e9;
            if (!atomic_load(&helloSeen) && !helloWarned && now-helloAt>PD_HELLO_GRACE_S) { helloWarned=YES;
                fprintf(stderr,"[HELLO] no reply from iPad after %.1f s: treating peer as legacy v0.9.0 (v2 reports/IDR epochs/aux channel OFF; video continues)\n",now-helloAt); }
            if (pdDisplayChanged) { pdDisplayChanged=0; pdCursorRecover(did,"display reconfiguration"); }
            if (silent>3.0) { fprintf(stderr,"[RECOVERY] No receiver feedback for %.1f s; rebuilding session, display %u retained\n",silent,did); transportFail(); break; }
            if (atomic_load(&forceIDR)) dispatch_async(queue, ^{ [capture reencodeForIDR]; });
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        }

        atomic_store(&diagActive,false);
        // Stop only this generation. Process stop is reserved for signals.
        atomic_store(&closing,true); PD_STORE(&connCancel,1);
        CGDisplayRemoveReconfigurationCallback(pdDisplayCB,NULL);
        if (udpMode) sendMsg(PD_C_BYE,0,0,NULL,0);
        shutdown(sock,SHUT_RDWR);
        { int ts=touchSock; if(ts>=0)shutdown(ts,SHUT_RDWR); }

        pdBake=nil;   // cursor thread has ended (touchManager joins it) or will see no toggle; never touch a stopping stream
        __block BOOL stopped = NO;
        __block NSError *stopError = nil;
        [stream stopCaptureWithCompletionHandler:^(NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{ stopError = error; stopped = YES; });
        }];
        double stopDeadline=monotonicSeconds()+3.0;
        while (!stopped && monotonicSeconds()<stopDeadline) [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        if (!stopped) { NSLog(@"[RECOVERY] Capture stop timed out; refusing unsafe reuse"); return 9; }
        if(stopError) NSLog(@"[CAPTURE] Stop returned %@", stopError);
        [stream removeStreamOutput:capture type:SCStreamOutputTypeScreen error:NULL];
        dispatch_sync(queue, ^{});

        VTCompressionSessionCompleteFrames(encoder, kCMTimeInvalid);
        VTCompressionSessionInvalidate(encoder);
        CFRelease(encoder);
        encoder = NULL;

        dispatch_sync(transportQueue, ^{});
        dispatch_sync(feedbackQueue, ^{});
        if(touchQueue)dispatch_sync(touchQueue, ^{});
        if(senderUp){ pds_destroy(&sender); senderUp=NO; }   // joins the sender thread and releases every queued reference BEFORE the ring/socket go away
        pthread_mutex_lock(&txLock); pdtx_clear(&txRing); pthread_mutex_unlock(&txLock);
        close(sock);sock=-1; if(udpSock>=0){close(udpSock);udpSock=-1;}
        fprintf(stderr,"[SESSION-SUMMARY-HOST] generation %u | frames %llu | media %.1f MB | IDR accepted %llu | sender-queue-full %llu | touch channels up/down %llu/%llu | dock ok/fail %llu/%llu\n",generationId,
            (unsigned long long)atomic_load(&cTotFrames),(double)atomic_load(&cTotBytes)/1e6,(unsigned long long)srec.counts[0],(unsigned long long)atomic_load(&cDropQFull),(unsigned long long)atomic_load(&touchChannelUp),(unsigned long long)atomic_load(&touchChannelDown),(unsigned long long)atomic_load(&dockOK),(unsigned long long)atomic_load(&dockFail));

        NSLog(@"[RECOVERY] Generation ended; display %u still retained",did);
        return atomic_load(&failed)?10:0;
}

static BOOL parseIntArg(const char *name,const char *value,int low,int high,int *out){
    char *end=NULL; errno=0; long n=strtol(value,&end,10);
    if(errno || end==value || *end || n<low || n>high){
        fprintf(stderr,"[CLI] Invalid %s '%s'; expected integer %d..%d\n",name,value,low,high);return NO;
    }
    *out=(int)n;return YES;
}
int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 7 || argc > 15) {
            fprintf(stderr,
                "Usage: host IP PORT WIDTH HEIGHT FPS "
                "extend|mirror [BITRATE_MBPS] [IGNORED_WINDOW] [auto|fixed] [tcp|udp] [touch] [keepawake] [pacing|nopacing] [pace=MBPS]\n"
                "  v0.9: the ACK-window argument is accepted for command-line compatibility and ignored.\n");
            return 1;
        }
        int port,w,h,fps,bitrate=8,ignoredWindow=3;
        if(!parseIntArg("port",argv[2],1,65535,&port) ||
           !parseIntArg("width",argv[3],16,4096,&w) ||
           !parseIntArg("height",argv[4],16,4096,&h) ||
           !parseIntArg("FPS",argv[5],1,60,&fps) ||
           (argc>=8 && !parseIntArg("bitrate",argv[7],1,100,&bitrate)) ||
           (argc>=9 && !parseIntArg("ACK window",argv[8],1,8,&ignoredWindow))) return 2;
        (void)ignoredWindow;
        targetFPS=fps; atomic_store(&rxCapFPS,fps);
        if(w%2 || h%2){fprintf(stderr,"[CLI] Width and height must be even\n");return 2;}
        if(strcmp(argv[6],"extend") && strcmp(argv[6],"mirror")){fprintf(stderr,"[CLI] Expected extend or mirror\n");return 2;}
        if (argc>=10 && strcmp(argv[9],"auto") && strcmp(argv[9],"fixed")){fprintf(stderr,"[CLI] Expected auto or fixed\n");return 2;}
        adaptive = argc>=10 && !strcmp(argv[9],"auto");
        if(argc>=11 && strcmp(argv[10],"tcp") && strcmp(argv[10],"udp")){fprintf(stderr,"[CLI] Expected tcp or udp\n");return 2;}
        udpMode=argc<11 || !strcmp(argv[10],"udp");
        BOOL touchEnabled=NO,keepAwake=NO;
        for(int i=11;i<argc;i++){
            if(!strcmp(argv[i],"touch"))touchEnabled=YES;
            else if(!strcmp(argv[i],"keepawake"))keepAwake=YES;
            else if(!strcmp(argv[i],"pacing"))pacingEnabled=YES;
            else if(!strcmp(argv[i],"nopacing"))pacingEnabled=NO;
            else if(!strncmp(argv[i],"pace=",5)){int m; if(!parseIntArg("pace",argv[i]+5,5,1000,&m))return 2; paceMbpsFixed=m;pacingEnabled=YES;}
            else {fprintf(stderr,"[CLI] Unknown option: %s\n",argv[i]);return 2;}
        }
        if(touchEnabled && !AXIsProcessTrusted()){
            AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)@{(__bridge NSString*)kAXTrustedCheckOptionPrompt:@YES});
            fprintf(stderr,"[TOUCH] Grant Accessibility permission and restart host.\n");return 3;
        }
        maxBitrate=bitrate; minBitrate=1;

        if (!CGPreflightScreenCaptureAccess()) {
            CGRequestScreenCaptureAccess();
            fprintf(stderr, "Grant Screen Recording permission.\n");
            return 3;
        }

        signal(SIGPIPE, SIG_IGN);
        signal(SIGINT, stopSignal);
        signal(SIGTERM, stopSignal);

        CGDirectDisplayID did = CGMainDisplayID();
        __attribute__((objc_precise_lifetime)) CGVirtualDisplay *display = nil;

        if (!strcmp(argv[6], "extend")) {
            Class D = NSClassFromString(@"CGVirtualDisplayDescriptor");
            Class V = NSClassFromString(@"CGVirtualDisplay");
            Class M = NSClassFromString(@"CGVirtualDisplayMode");
            Class S = NSClassFromString(@"CGVirtualDisplaySettings");
            if (!D || !V || !M || !S) return 4;
            @try {
                id d = [D new];
                [d setValue:@"Personal Display H264" forKey:@"name"];
                [d setValue:@(w) forKey:@"maxPixelsWide"];
                [d setValue:@(h) forKey:@"maxPixelsHigh"];
                [d setValue:@(0x1234) forKey:@"vendorID"];
                [d setValue:@(0x5678) forKey:@"productID"];
                [d setValue:@(arc4random_uniform(2147483646) + 1) forKey:@"serialNum"];
                [d setValue:[NSValue valueWithSize:NSMakeSize(197,148)] forKey:@"sizeInMillimeters"];
                [d setValue:dispatch_get_main_queue() forKey:@"queue"];
                display = [(CGVirtualDisplay *)[V alloc] initWithDescriptor:d];
                if (!display) return 5;
                id mode = [(CGVirtualDisplayMode *)[M alloc] initWithWidth:w height:h refreshRate:fps];
                id settings = [S new];
                [settings setValue:@[mode] forKey:@"modes"];
                [settings setValue:@NO forKey:@"hiDPI"];
                if (![display applySettings:settings]) return 5;
                did = [display displayID];
            } @catch (NSException *e) { NSLog(@"[DISPLAY] %@", e); return 5; }
        } else if (strcmp(argv[6], "mirror")) {
            return 2;
        }

        if(!strcmp(argv[6],"extend")) {
            for(int attempt=0;attempt<10;attempt++){
                CGDisplayModeRef cur=CGDisplayCopyDisplayMode(did);
                BOOL matches=cur && CGDisplayModeGetWidth(cur)==(size_t)w && CGDisplayModeGetHeight(cur)==(size_t)h && CGDisplayModeGetPixelWidth(cur)==(size_t)w && CGDisplayModeGetPixelHeight(cur)==(size_t)h;
                if(cur)CGDisplayModeRelease(cur);
                if(matches){fprintf(stderr,"[RESOLUTION] Requested mode verified %dx%d\n",w,h);break;}
                CFArrayRef modes=CGDisplayCopyAllDisplayModes(did,NULL);
                if(modes){for(CFIndex j=0;j<CFArrayGetCount(modes);j++){
                    CGDisplayModeRef m=(CGDisplayModeRef)CFArrayGetValueAtIndex(modes,j);
                    double hz=CGDisplayModeGetRefreshRate(m);
                    if(CGDisplayModeGetWidth(m)==(size_t)w && CGDisplayModeGetHeight(m)==(size_t)h && CGDisplayModeGetPixelWidth(m)==(size_t)w && CGDisplayModeGetPixelHeight(m)==(size_t)h && (hz==0||fabs(hz-fps)<1.0)){
                        CGError e=CGDisplaySetDisplayMode(did,m,NULL);fprintf(stderr,"[RESOLUTION] Set mode result: %d\n",e);break;
                    }
                }CFRelease(modes);}
                [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
                if(attempt==9)fprintf(stderr,"[RESOLUTION] Requested mode not verified; check System Settings\n");
            }
        }
        NSLog(@"[DISPLAY] ID: %u | %dx%d @ %d", did, w, h, fps);

        int rc=0, retries=0; PDBackoff backoff; pdb_init(&backoff,0.5,5.0,(uint32_t)arc4random());
        int nextKbps=adaptive?MIN(6000,bitrate*1000):bitrate*1000;
        startReporter();
        fprintf(stderr,"[NETWORK] Adaptive range %d-%d Mbps | initial %d kbps | driven by receiver reports\n",adaptive?minBitrate:bitrate,maxBitrate,nextKbps);
        while(!stopping){
            if(keepAwake)pdPowerTick();
            double began=monotonicSeconds();
            @autoreleasepool {
                resetGeneration(nextKbps);
                rc=runGeneration(argv,did,w,h,fps,port,nextKbps,touchEnabled,keepAwake);
                if(rc==9)break; // stop/start failure: do not reuse potentially live capture callbacks
                if(encoder){VTCompressionSessionInvalidate(encoder);CFRelease(encoder);encoder=NULL;}
                if(senderUp){pds_destroy(&sender);senderUp=NO;}   // early-return paths: never close the UDP socket under a live sender thread
                if(sock>=0){close(sock);sock=-1;}
                if(udpSock>=0){close(udpSock);udpSock=-1;}
            }
            if(stopping || rc==0 || (rc!=8 && rc!=10))break;
            if(monotonicSeconds()-began>30){retries=0;pdb_reset(&backoff);}
            retries++;
            if(adaptive && rc==10) nextKbps=(int)fmax(minBitrate*1000,fmin(nextKbps,atomic_load(&desiredKbps))*0.85);
            else if(rc==8)fprintf(stderr,"[RECOVERY] Setup/connect failure; preserving bitrate\n");
            double delay=pdb_next(&backoff);   // capped exponential with jitter; the display ID is retained throughout
            fprintf(stderr,"[RECOVERY] Session ended: %s (rc=%d). Reconnect %d in %.1fs | retained display %u | bitrate %d kbps\n",pdx_str(rc==10?PDX_TRANSPORT:PDX_SETUP),rc,retries,delay,did,nextKbps);
            double deadline=monotonicSeconds()+delay;
            while(!stopping && monotonicSeconds()<deadline){if(keepAwake)pdPowerTick();[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];}
        }
        pdPowerRelease();
        NSLog(@"[PD] Clean shutdown");
        pdLogFlush();
        return stopping?0:rc;
    }
}
