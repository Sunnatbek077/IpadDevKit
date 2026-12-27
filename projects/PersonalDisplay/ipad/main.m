#include <stdio.h>
#import <UIKit/UIKit.h>

#import <CoreMedia/CoreMedia.h>
#import <QuartzCore/QuartzCore.h>
#import <VideoToolbox/VideoToolbox.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreImage/CoreImage.h>
#import <GLKit/GLKit.h>
#import <OpenGLES/ES2/gl.h>
#import <CoreVideo/CVOpenGLESTextureCache.h>

#include <sys/socket.h>
#include <netinet/in.h>
#include <unistd.h>
#include <errno.h>
#include <netinet/tcp.h>
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <poll.h>
#include <string.h>
#include <fcntl.h>
#include <math.h>
#define PD_TOUCH_EVENT 0x50444937u
#define PD_TOUCH_PORT 8767

static NSString *wifiAddress(void) {
    struct ifaddrs *all = NULL;
    NSString *result = @"Wi-Fi IP unavailable";
    if (getifaddrs(&all) == 0) {
        for (struct ifaddrs *it = all; it; it = it->ifa_next) {
            if (!it->ifa_addr || it->ifa_addr->sa_family != AF_INET || strcmp(it->ifa_name, "en0")) continue;
            char buf[INET_ADDRSTRLEN];
            if (inet_ntop(AF_INET, &((struct sockaddr_in *)it->ifa_addr)->sin_addr, buf, sizeof(buf)))
                result = [NSString stringWithUTF8String:buf];
            break;
        }
        freeifaddrs(all);
    }
    return result;
}

#include "pd_proto.h"
#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include "pd_net.h"
#include "pd_conn.h"
#include "pd_recover.h"
#include "pd_log.h"
#include "pd_listener.h"
#include "pd_msg.h"
#include "pd_decasync.h"

// v0.9.1: persistent, bounded, rotating client log (pd_log.h: async flusher, 4 x 512 KiB) in addition to syslog (idevicesyslog).
// v0.9.0 appended to /var/mobile/PersonalDisplay-runtime.log without any bound or rotation.
static void PDLogNS(NSString *line) { pdl_printf("%s", [line UTF8String]); NSLog(@"%@", line); }
#define PDLOGF(...) PDLogNS([NSString stringWithFormat:__VA_ARGS__])
static void PDTrace(const char *message) { pdl_printf("%s", message); NSLog(@"[PD-RUNTIME] %s", message); }
#define PD_LOG_DIR "/var/mobile/Library/Logs/PersonalDisplay"

#define PD_VERSION "0.9.1.1"
#define PD_VERSION_WORD 0x000901u
#define PD_DECQ 4   // frames allowed to wait for the decoder; beyond that we resync instead of buffering

// ---- lightweight stage statistics (fixed-size histograms, no allocation, no I/O) ----
// "Rep" is reset every receiver report (~250 ms, sent to the host); "Log" every 2 s by its owner.
enum { ST_REASM, ST_KEY, ST_DEC, ST_PIPE, ST_DRAW, ST_GAP, ST_E2E, ST_AGAP, ST_N };   // ST_AGAP: presentation gaps while the source was active (<100 ms)
typedef struct { uint64_t frames, lost, rxBytes, presented, decErr, epochDrop, keyDrop, overflow, stall, vsyncMissed; } PDCtr;
static pthread_mutex_t stLock = PTHREAD_MUTEX_INITIALIZER;
static PDHist stRep[ST_N], stLog[ST_N];
static PDCtr ctrRep, ctrLog, ctrCum;   // Rep: per report window, Log: per 2 s, Cum: whole session (v2 report words 22..27)
static void stAdd(int s, double ms) { pthread_mutex_lock(&stLock); pdh_add(&stRep[s], ms); pdh_add(&stLog[s], ms); pthread_mutex_unlock(&stLock); }
static void stTake(int s, int rep, PDHist *out) { pthread_mutex_lock(&stLock); PDHist *h = rep ? &stRep[s] : &stLog[s]; *out = *h; pdh_clear(h); pthread_mutex_unlock(&stLock); }
#define CTR(field, n) do { pthread_mutex_lock(&stLock); ctrRep.field += (n); ctrLog.field += (n); ctrCum.field += (n); pthread_mutex_unlock(&stLock); } while (0)

static GLuint PDCompile(GLenum type, const char *src) {
    GLuint s = glCreateShader(type);
    glShaderSource(s, 1, &src, NULL); glCompileShader(s);
    GLint ok = 0; glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
    if (!ok) { char log[512] = {0}; glGetShaderInfoLog(s, sizeof(log), NULL, log); PDLOGF(@"[GPU] Shader error: %s", log); glDeleteShader(s); return 0; }
    return s;
}
static GLuint PDProgram(void) {
    const char *vs = "attribute vec2 pos; attribute vec2 uv; varying vec2 tc; void main(){gl_Position=vec4(pos,0.,1.);tc=uv;}";
    const char *fs = "precision mediump float; varying vec2 tc; uniform sampler2D ytex,ctex; uniform vec3 offset; uniform mat3 matrix; void main(){vec3 yuv=vec3(texture2D(ytex,tc).r,texture2D(ctex,tc).ra);gl_FragColor=vec4(matrix*(yuv-offset),1.);}";
    GLuint v=PDCompile(GL_VERTEX_SHADER,vs), f=PDCompile(GL_FRAGMENT_SHADER,fs);
    if (!v || !f) { if(v)glDeleteShader(v); if(f)glDeleteShader(f); return 0; }
    GLuint p=glCreateProgram(); glAttachShader(p,v); glAttachShader(p,f); glBindAttribLocation(p,0,"pos"); glBindAttribLocation(p,1,"uv"); glLinkProgram(p); glDeleteShader(v); glDeleteShader(f);
    GLint ok=0; glGetProgramiv(p,GL_LINK_STATUS,&ok); if(!ok){glDeleteProgram(p);return 0;} return p;
}

// ---- v0.9.1 aux/input channel (TCP 8767): persistent listener, bound to the CURRENT session token ----
// The host connects after the video session is up and sends {'PDT2', 16-byte token} (token delivered in PD_C_HELLO).
// A connection whose token does not match the current session is refused; a new matching connection replaces the old one.
static pthread_mutex_t gSessLock = PTHREAD_MUTEX_INITIALIZER;
static uint8_t gAuxToken[16]; static int gAuxTokenValid = 0;
static unsigned gAuxAccepted = 0, gAuxRejected = 0;
static PDListener gListener;

// Three retained decoded surfaces maximum, plus the surface being drawn.
#define PD_PLAYOUT_CAP 3
typedef struct { CVPixelBufferRef image; CMTime pts; } PDDecoded;
#include "pd_playout.h"
#include "pd_quarantine.h"
static void pdPBRel(void *h) { CVPixelBufferRelease((CVPixelBufferRef)h); }
@interface App : UIResponder <UIApplicationDelegate, GLKViewDelegate, UITextFieldDelegate> {
    PDPlayout pp;   // bounded jitter/playout queue (pd_playout.h, unit-tested); guarded by @synchronized(self)
    double previousArrival;
    unsigned bufferMode; // 0 = latest, 1..3 = bounded playout
    uint64_t offered, overflowDrops, lateDrops, rendered, emptyTicks;
    double reportStart, lastDraw, gapMax, residenceTotal, residenceMax, displayTotal, displayMax;
    unsigned gapOver34, gapOver50;
    double latestOffer, latestComplete;
    BOOL drewFrame;
    double ptsArr[PD_PLAYOUT_CAP], latestPts, drawPts, lastDrawPts, lastHb, lastLinkTs;
}

@property(strong, nonatomic) UIWindow *window;
@property(strong, nonatomic) UIImageView *screen;

@property(strong, nonatomic) UILabel *status;
@property(strong, nonatomic) GLKView *gpu;
@property(strong, nonatomic) CIContext *gpuCI;
@property(nonatomic) CVOpenGLESTextureCacheRef textureCache;
@property(nonatomic) GLuint yuvProgram;
@property(strong, nonatomic) CADisplayLink *displayLink;
@property(nonatomic) CVPixelBufferRef latest;
@property(nonatomic) BOOL gpuActive;
@property(nonatomic) int touchFD;
@property(nonatomic) void *auxRx;
@property(nonatomic) CGSize touchFrameSize;
@property(nonatomic) BOOL touchDragging;
@property(nonatomic) CGPoint touchLast;
@property(nonatomic) CGPoint scrollLast;
@property(nonatomic) BOOL trackpadMode;
@property(nonatomic) CGPoint cursorPoint;
@property(nonatomic) BOOL relativeDrag;
@property(nonatomic) NSUInteger modifiers;
@property(nonatomic,strong) UITextField *inputField;
@property(nonatomic,strong) UIView *toolbar;
@property(nonatomic,strong) UIView *helpPanel;
@property(nonatomic,strong) UISegmentedControl *tabs;
@property(nonatomic,strong) UIButton *modifierButton;
@property(nonatomic,strong) UIButton *modeButton;
@property(nonatomic,strong) UIButton *toolsButton;
@property(nonatomic) BOOL sessionActive;
- (void)closeTouch;
- (void)adoptTouchFD:(int)fd;
- (void)startNetwork;
- (void)runSession:(PDSessInfo *)si;
- (void)installTouchGestures;
- (void)offerFrame:(CVPixelBufferRef)frame pts:(CMTime)pts complete:(double)complete;
- (void)tick:(CADisplayLink *)link;
- (void)cursorTick:(double)now;
- (void)resetGPU:(BOOL)active;

@end


// ---- cursor overlay (iPad) -------------------------------------------------------------------------------------------------
// Host->iPad PDA8 messages are read on a dedicated thread per aux connection and deposited in a newest-wins mailbox (no main-thread
// dispatch per message); tick: (display link, 60 Hz) consumes the mailbox, runs PDCurView (prediction/reconciliation) and positions a
// CALayer above the video. The overlay is drawn only when: aux is up, host says overlay requested AND baked cursor is OFF, epoch matches,
// a shape (or built-in arrow) is installed, pointer visible and on this display. UNCOMPILED/UNTESTED ON DEVICE (ObjC).
#include "pd_cursor.h"
#include "pd_msg.h"
static pthread_mutex_t gCurLock = PTHREAD_MUTEX_INITIALIZER;
static uint32_t gCurGen;                      // bumped per aux connection; a reader of an older connection can never deposit
static struct { int posNew, shapeNew, stNew; PDCurPos pos; uint32_t sEpoch, sId, sW, sH, sHX, sHY, stEpoch, stFlags; double rxAt; uint8_t rgba[PD_AX_CURMAX_PX * PD_AX_CURMAX_PX * 4]; } gCur;
static PDCurView gCV; static CALayer *gCurLayer; static uint32_t gCurShapeId; static int gOvReq, gBaked = 1, gFallback; static double gCurRxAt, gCurLog;
static uint64_t gCurRxPos, gCurRxShape, gCurRxState, gCurRxBad, gCurDrawn, gCurHidden;
typedef struct { int fd; uint32_t gen; _Atomic int stop, eof, done; } PDAuxRx;   // fd is closed by whoever finishes second (reader exit vs closeTouch) -> no stale/reused-fd writes
static void *pdAuxRxThread(void *arg) {
    PDAuxRx *rx = arg; PDAux *a = malloc(sizeof *a); uint8_t buf[2048]; if (!a) { atomic_store_explicit(&rx->eof, 1, memory_order_release); if (atomic_exchange_explicit(&rx->done, 1, memory_order_acq_rel)) { close(rx->fd); free(rx); } return NULL; } pda_init(a);
    while (!atomic_load_explicit(&rx->stop, memory_order_acquire)) {
        struct pollfd p = { .fd = rx->fd, .events = POLLIN }; int n = poll(&p, 1, 200);
        if (n < 0 && errno == EINTR) continue; if (n < 0) break; if (!n) continue;
        ssize_t r = recv(rx->fd, buf, sizeof buf, MSG_DONTWAIT);
        if (r < 0 && (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK)) continue; if (r <= 0) break;
        size_t off = 0;
        while (off < (size_t)r) {
            size_t used = 0; int st = pda_feed(a, buf + off, (size_t)r - off, &used); off += used;
            if (st == PDM_BAD) { pthread_mutex_lock(&gCurLock); gCurRxBad++; pthread_mutex_unlock(&gCurLock); PDLOGF(@"[CURSOR] bad host message; aux receive stopped"); goto done; }
            if (st != PDM_MSG) continue;
            pthread_mutex_lock(&gCurLock);
            if (rx->gen == gCurGen) {
                if (a->type == PD_AX_CURPOS && pd_unpack_curpos(a->body, a->len, &gCur.pos)) { gCur.posNew = 1; gCurRxPos++; }
                else if (a->type == PD_AX_CURSHAPE && pd_unpack_curshape(a->body, a->len, &gCur.sEpoch, &gCur.sId, &gCur.sW, &gCur.sH, &gCur.sHX, &gCur.sHY)) {
                    memcpy(gCur.rgba, a->body + PD_CURSHAPE_HDR, (size_t)gCur.sW * gCur.sH * 4u); gCur.shapeNew = 1; gCurRxShape++; }
                else if (a->type == PD_AX_CURSTATE && a->len >= 8) { gCur.stEpoch = pd_g32(a->body); gCur.stFlags = pd_g32(a->body + 4); gCur.stNew = 1; gCurRxState++; }
                gCur.rxAt = CACurrentMediaTime();
            }
            pthread_mutex_unlock(&gCurLock);
        }
    }
done:
    free(a); if (!atomic_load_explicit(&rx->stop, memory_order_acquire)) atomic_store_explicit(&rx->eof, 1, memory_order_release);   // peer closed/error: main thread notices (cursorTick) and calls closeTouch
    if (atomic_exchange_explicit(&rx->done, 1, memory_order_acq_rel)) { close(rx->fd); free(rx); }   // closeTouch already ran: we are last, clean up
    return NULL;
}
static void pdCurHide(void) { if (gCurLayer) gCurLayer.hidden = YES; }
static CGImageRef pdCurImage(const uint8_t *rgba, uint32_t w, uint32_t h) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); uint8_t *copy = malloc((size_t)w * h * 4u); if (!copy) { CGColorSpaceRelease(cs); return NULL; }
    memcpy(copy, rgba, (size_t)w * h * 4u);
    CGContextRef cx = CGBitmapContextCreate(copy, w, h, 8, w * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big); CGColorSpaceRelease(cs);
    CGImageRef im = cx ? CGBitmapContextCreateImage(cx) : NULL; if (cx) CGContextRelease(cx); free(copy); return im;   // image holds its own copy
}
// Built-in arrow (used when the host cannot provide the system cursor image): 2x bitmap 24x32, hotspot at the tip.
static CGImageRef pdCurArrow(void) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef cx = CGBitmapContextCreate(NULL, 24, 32, 8, 0, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big); CGColorSpaceRelease(cs);
    if (!cx) return NULL;
    CGContextTranslateCTM(cx, 0, 32); CGContextScaleCTM(cx, 1, -1);      // top-left origin
    CGContextBeginPath(cx); CGContextMoveToPoint(cx, 2, 2); CGContextAddLineToPoint(cx, 2, 24); CGContextAddLineToPoint(cx, 8, 18); CGContextAddLineToPoint(cx, 13, 29); CGContextAddLineToPoint(cx, 17, 27); CGContextAddLineToPoint(cx, 12, 17); CGContextAddLineToPoint(cx, 20, 17); CGContextClosePath(cx);
    CGContextSetRGBFillColor(cx, 1, 1, 1, 1); CGContextSetRGBStrokeColor(cx, 0, 0, 0, 1); CGContextSetLineWidth(cx, 2); CGContextDrawPath(cx, kCGPathFillStroke);
    CGImageRef im = CGBitmapContextCreateImage(cx); CGContextRelease(cx); return im;
}
static void *pdAuxThread(void *arg) {
    App *app = (__bridge App *)arg; int l = -1; PDBackoff bo; pdb_init(&bo, 0.5, 3.0, 0x41555831u);
    for (;;) {
        if (l < 0) {
            l = socket(AF_INET, SOCK_STREAM, 0); int yes = 1; struct sockaddr_in a; memset(&a, 0, sizeof a);
            a.sin_family = AF_INET; a.sin_port = htons(PD_TOUCH_PORT); a.sin_addr.s_addr = htonl(INADDR_ANY);
            if (l >= 0) setsockopt(l, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof yes);
            if (l < 0 || bind(l, (struct sockaddr *)&a, sizeof a) || listen(l, 4)) {
                PDLOGF(@"[AUX] listener bind/listen failed on %d: errno %d; retrying", PD_TOUCH_PORT, errno);
                if (l >= 0) { close(l); l = -1; } usleep((useconds_t)(pdb_next(&bo) * 1e6)); continue;
            }
            pdn_set_nonblock(l); pdb_reset(&bo); PDLOGF(@"[AUX] listening on %d", PD_TOUCH_PORT);
        }
        struct pollfd pf = { .fd = l, .events = POLLIN }; if (poll(&pf, 1, 500) <= 0) continue;
        struct sockaddr_in peer; socklen_t pl = sizeof peer; int fd = accept(l, (struct sockaddr *)&peer, &pl); if (fd < 0) continue;
        pdn_tcp_prep(fd);
        uint8_t in[20]; PDNStat r = pdn_read_full(fd, in, sizeof in, pdn_now() + 2.0, NULL);
        int ok = r.r == PDN_OK && pd_g32(in) == PD_TOUCH2_MAGIC;
        if (ok) {   // the token arrives in HELLO on the video control channel; allow it a short moment to land first
            ok = 0; double dl = pdn_now() + 1.5;
            do {
                pthread_mutex_lock(&gSessLock); ok = gAuxTokenValid && memcmp(gAuxToken, in + 4, 16) == 0; pthread_mutex_unlock(&gSessLock);
                if (!ok) usleep(50000);
            } while (!ok && pdn_now() < dl);
        }
        uint8_t ready[4]; pd_p32(ready, 1);
        if (ok && pdn_write_full(fd, ready, 4, pdn_now() + 1.0, NULL).r == PDN_OK) {
            gAuxAccepted++; PDLOGF(@"[AUX] channel accepted (#%u)", gAuxAccepted);
            dispatch_async(dispatch_get_main_queue(), ^{ [app adoptTouchFD:fd]; });
        } else { gAuxRejected++; PDLOGF(@"[AUX] connection refused (read=%s, #%u)", pdn_str(r.r), gAuxRejected); close(fd); }
    }
    return NULL;
}

static void decodedFrame(
    void *ref,
    void *frameRef,
    OSStatus status,
    VTDecodeInfoFlags flags,
    CVImageBufferRef image,
    CMTime pts,
    CMTime duration
) {
    @autoreleasepool {
        if (status != noErr || !image) {
            PDLOGF(@"[VT] Decode error: %d flags=%u",
                  (int)status, (unsigned)flags);
            return;
        }

        // Retain only the output surface; no UI lock or logging on success.
        PDDecoded *out = (PDDecoded *)frameRef;
        if (out) {
            if(out->image) CVPixelBufferRelease(out->image);
            out->image=CVPixelBufferRetain(image); out->pts=pts;
        }
    }
}

// ======================= v0.8 receiver pipeline =======================
// network thread (this file's receiveV3) : poll UDP+TCP, reassemble, NACK, report, never decodes
// decode queue (serial GCD)              : VideoToolbox decode, then hands the surface to the presenter
// main thread                            : CADisplayLink + GLKView (unchanged renderer)
@class App;
// v0.9.1: asynchronous decode is the production path (PD_ASYNC_INFLIGHT frames in flight, pd_decasync.h). The synchronous path is kept as an
// explicit diagnostic fallback: `defaults write com.personal.display SyncDecode -bool YES`, or automatically after PD_WD_FALLBACK decoder-
// watchdog trips in one session. Hardware compatibility of async decode on the iPad 4 / iOS 8.4.1 is UNVERIFIED (no device here).
#define PD_ASYNC_INFLIGHT 3
#define PD_WD_LIMIT_S 0.5
#define PD_WD_FALLBACK 3
static BOOL gSyncDecode = NO;
typedef struct {
    CMVideoFormatDescriptionRef format; VTDecompressionSessionRef session;
    uint8_t params[2048]; size_t spsLen, ppsLen; atomic_bool needKey;
    pthread_mutex_t dm; PDDecA *da; int async; atomic_int rebuild; int forceSync; unsigned wdTrips, failLogs; double lastWd; uint32_t sessionGen;   // da/async guarded by dm
    uint64_t daLeaked;
} PDDec;
typedef struct PDRx {
    __unsafe_unretained App *app; __unsafe_unretained dispatch_queue_t decQ;
    int fd, udp; uint32_t token, peer; PDReasm reasm; struct sockaddr_in host; int haveHost;
    pthread_mutex_t m; int queued, qmax; uint32_t epoch; int decFail; uint32_t failSeq;   // guarded by m
    PDRecvRec rr; unsigned idrReason; atomic_int keyConfirm; uint64_t depSeen;              // network thread (keyConfirm: set by decode queue)
    PDSessInfo *si; volatile int *cancel; uint32_t caps, peerCaps; int helloSeen; uint32_t reportSeq; double tStart, lastCpu, lastCpuAt; uint64_t rssPeak;
    uint32_t echoSeq; double echoAt; double lastRx;
    uint64_t pFec, pRetx, pNacks, pChunks, pPkts, pDup, pLate, pDep, pKeySkip, pRxBytesLog; double tRepLast, tLogLast;
    PDDec dec;
} PDRx;

static BOOL fbSend(PDRx *rx, uint32_t type, const uint8_t *pl, uint32_t len) {
    uint8_t b[16 + 128]; if (len > 128) return NO;
    if (rx->udp >= 0 && rx->haveHost) {
        pd_p32(b, PD3_FMAGIC); pd_p32(b + 4, rx->token); pd_p32(b + 8, type); pd_p32(b + 12, len); memcpy(b + 16, pl, len);
        sendto(rx->udp, b, 16 + len, MSG_DONTWAIT, (struct sockaddr *)&rx->host, sizeof(rx->host));
        return YES;
    }
    pd_p32(b, type); pd_p32(b + 4, len); pd_p32(b + 8, 0); pd_p32(b + 12, 0); memcpy(b + 16, pl, len);
    PDNStat w = pdn_write_full(rx->fd, b, 16 + len, pdn_now() + 1.0, rx->cancel);   // fd is non-blocking: bounded, cancellable
    if (w.r != PDN_OK) { PDLOGF(@"[TRANSPORT] control write failed: %s (wrote %zu of %u)", pdn_str(w.r), w.done, 16 + len); shutdown(rx->fd, SHUT_RDWR); return NO; }
    return YES;
}
static void rxNack(void *c, uint32_t seq, const uint16_t *rg, int np) {
    PDRx *rx = c; uint8_t b[8 + 64]; pd_p32(b, seq); pd_p32(b + 4, (uint32_t)np);
    for (int i = 0; i < np; i++) { pd_p16(b + 8 + 4 * i, rg[2 * i]); pd_p16(b + 10 + 4 * i, rg[2 * i + 1]); }
    fbSend(rx, PD_C_NACK, b, 8 + 4 * (uint32_t)np);
}
// Recovery episodes live on the network thread only (PDRecvRec). reason: 1 loss/stall, 2 decoder/resync, 3 startup, 4 starvation.
static void rxNeedKey(PDRx *rx, uint32_t seq, unsigned reason) {
    if (!pdrr_active(&rx->rr)) { rx->idrReason = reason; PDLOGF(@"[RECOVERY-CAUSE] reason=%u seq=%u",reason,seq); }
    pdrr_need(&rx->rr, pdn_now(), seq);
}
static void rxLost(void *c, uint32_t seq, int why) { PDRx *rx = c; CTR(lost, 1); PDLOGF(@"[REASM-LOSS] seq=%u cause=%d",seq,why); rxNeedKey(rx, seq, why == PD_LOST_EXTERNAL ? 2 : 1); }

static void decFail(PDRx *rx, uint32_t seq);
// Async teardown order: (1) detach the controller from the receiver so no callback can reach it, (2) invalidate the VT session (cancels what
// is pending), (3) wait a bounded time for callbacks to retire their slots; only then free the controller. If VT never retires a frame the
// (small) controller is leaked on purpose instead of being freed under a possible late callback.
static PDQuar gDecQuar; static pthread_once_t gDecQuarOnce = PTHREAD_ONCE_INIT;
static void pdQuarInit(void) { pdq_init(&gDecQuar); }
static int pdQuarRetired(void *p) { return pdda_wait((PDDecA *)p, 0.0); }
static void pdQuarDestroy(void *p) { pdda_destroy((PDDecA *)p); free(p); }
static void decDestroy(PDDec *d) {
    PDDecA *da = NULL; pthread_mutex_lock(&d->dm); da = d->da; d->da = NULL; pthread_mutex_unlock(&d->dm);
    if (da) pdda_detach(da);
    if (d->session) {
        if (!da) VTDecompressionSessionWaitForAsynchronousFrames(d->session);   // sync mode: flush as before
        VTDecompressionSessionInvalidate(d->session); CFRelease(d->session); d->session = NULL;
    }
    if (da) {
        if (pdda_wait(da, 0.25)) { pdda_destroy(da); free(da); }
        else {   // VideoToolbox may still call back: NEVER free. Park in the bounded quarantine; reclaimed by pdq_sweep once frames retire.
            pthread_once(&gDecQuarOnce, pdQuarInit); d->daLeaked++;
            if (pdq_add(&gDecQuar, da, pdQuarRetired, pdQuarDestroy)) PDLOGF(@"[DEC] teardown: frames did not retire; controller quarantined (%u/%d parked, total abandoned %llu); async disabled when full", pdq_count(&gDecQuar), PDQ_CAP, (unsigned long long)d->daLeaked);
            else PDLOGF(@"[DEC] teardown: quarantine FULL; controller leaked (bounded: async decode is now disabled for the process). total %llu", (unsigned long long)d->daLeaked);
        }
    }
    if (d->format) { CFRelease(d->format); d->format = NULL; }
}
// ---- async glue: receiver-side ops for pd_decasync.h (called from the VT output thread under the controller lock)
static uint32_t adEpoch(void *sink) { PDRx *rx = sink; pthread_mutex_lock(&rx->m); uint32_t e = rx->epoch; pthread_mutex_unlock(&rx->m); return e; }
static void adFail(void *sink, uint32_t seq, int why) {
    PDRx *rx = sink; if (rx->dec.failLogs++ < 20) PDLOGF(@"[VT] async decode failure frame %u reason %d (1 status, 2 dropped, 3 no image)", seq, why);
    decFail(rx, seq);
}
static void adPresent(void *sink, const PDDDone *d, const void *image, int64_t pts) {
    PDRx *rx = sink; if (d->key) atomic_store(&rx->keyConfirm, 1);   // recovery confirmed only after the key frame decoded
    [rx->app offerFrame:(CVPixelBufferRef)image pts:CMTimeMake(pts, 1000000) complete:d->complete];   // offerFrame retains what it keeps
    stAdd(ST_PIPE, (CACurrentMediaTime() - d->complete) * 1000);
}
static void adStat(void *sink, double ms) { (void)sink; stAdd(ST_DEC, ms); }
static const PDDecOps kDecOps = { adEpoch, adFail, adPresent, adStat };
static void decodedFrameAsync(void *outRef, void *srcRef, OSStatus status, VTDecodeInfoFlags flags, CVImageBufferRef image, CMTime pts, CMTime dur) {
    (void)dur; @autoreleasepool {
        int64_t pv = 0; if (pts.timescale == 1000000) pv = pts.value; else if (pts.timescale > 0) pv = (int64_t)(CMTimeGetSeconds(pts) * 1e6);
        pdda_on_output((PDDecA *)outRef, (uint32_t)(uintptr_t)srcRef, (int)status, (flags & kVTDecodeInfo_FrameDropped) != 0, image, pv);
    }
}
static BOOL decMake(PDDec *d, PDRx *rx, const uint8_t *sps, size_t sl, const uint8_t *pps, size_t pl) {
    decDestroy(d);
    const uint8_t *sets[2] = { sps, pps }; size_t sizes[2] = { sl, pl };
    OSStatus result = CMVideoFormatDescriptionCreateFromH264ParameterSets(kCFAllocatorDefault, 2, sets, sizes, 4, &d->format);
    PDLOGF(@"[PD] H264 configuration: %d", (int)result);
    if (result != noErr) return NO;
    pthread_once(&gDecQuarOnce, pdQuarInit); { unsigned rc = pdq_sweep(&gDecQuar); if (rc) PDLOGF(@"[DEC] quarantine: reclaimed %u retired controller(s), %u still parked", rc, pdq_count(&gDecQuar)); }
    BOOL qFull = !pdq_room(&gDecQuar); if (qFull) PDLOGF(@"[DEC] quarantine full (%d abandoned controllers): using synchronous decode (bounded memory)", PDQ_CAP);
    BOOL async = !(gSyncDecode || d->forceSync || qFull); PDDecA *da = NULL;
    if (async) { da = calloc(1, sizeof *da); if (!da) async = NO; else pdda_init(da, &kDecOps, rx, PD_ASYNC_INFLIGHT, ++d->sessionGen); }
    VTDecompressionOutputCallbackRecord cb = async ? (VTDecompressionOutputCallbackRecord){ decodedFrameAsync, da } : (VTDecompressionOutputCallbackRecord){ decodedFrame, NULL };
    NSDictionary *attributes = @{
        (__bridge NSString *)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange),   // hardware NV12 path unchanged
        (__bridge NSString *)kCVPixelBufferOpenGLESCompatibilityKey: @YES,
        (__bridge NSString *)kCVPixelBufferIOSurfacePropertiesKey: @{}
    };
    PDTrace("Creating VT decoder");
    result = VTDecompressionSessionCreate(kCFAllocatorDefault, d->format, NULL, (__bridge CFDictionaryRef)attributes, &cb, &d->session);
    if (result != noErr || !d->session) {
        if (d->session) { VTDecompressionSessionInvalidate(d->session); CFRelease(d->session); d->session = NULL; }
        NSDictionary *fallback = @{(__bridge NSString *)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA)};
        result = VTDecompressionSessionCreate(kCFAllocatorDefault, d->format, NULL, (__bridge CFDictionaryRef)fallback, &cb, &d->session);
        PDLOGF(@"[VT] BGRA fallback: %d", (int)result);
    }
    PDLOGF(@"[VT] Session create: %d (%@ decode, max in flight %d)", (int)result, async ? @"ASYNC" : @"SYNC (diagnostic fallback)", async ? PD_ASYNC_INFLIGHT : 1);
    BOOL ok = result == noErr && d->session;
    if (!ok && da) { pdda_close(da, 0.1); pdda_destroy(da); free(da); da = NULL; }
    pthread_mutex_lock(&d->dm); d->da = ok ? da : NULL; d->async = ok && da != NULL; pthread_mutex_unlock(&d->dm);
    return ok;
}
static void decFail(PDRx *rx, uint32_t seq) {
    atomic_store(&rx->dec.needKey,true); CTR(decErr, 1);
    pthread_mutex_lock(&rx->m); rx->decFail = 1; rx->failSeq = seq; rx->epoch++; pthread_mutex_unlock(&rx->m);
}

// Ownership transfer: the custom source frees the original reassembly allocation
// when the final CoreMedia reference goes away. Construction failure is handled
// without assuming whether CoreMedia called FreeBlock before returning an error.
typedef struct { int constructing, released; } PDBlockOwner;
static void pdBlockFree(void *refCon, void *memory, size_t size) {
    (void)size; PDBlockOwner *owner=refCon;
    free(memory); owner->released=1;
    if(!owner->constructing)free(owner);
}
static OSStatus pdWrapFrame(uint8_t *data,size_t len,size_t off,CMBlockBufferRef *block) {
    PDBlockOwner *owner=calloc(1,sizeof(*owner));
    if(!owner){free(data);return -12700;}
    owner->constructing=1;
    CMBlockBufferCustomBlockSource source={0,NULL,pdBlockFree,owner};
    OSStatus status=CMBlockBufferCreateWithMemoryBlock(kCFAllocatorDefault,data,len,kCFAllocatorNull,&source,off,len-off,0,block);
    if(status!=noErr||!*block){
        if(*block){CFRelease(*block);*block=NULL;}
        if(!owner->released)free(data);
        free(owner);return status!=noErr?status:-12700;
    }
    owner->constructing=0;
    return noErr;
}
// Decode queue only. Owns f.data until pdWrapFrame transfers ownership.
static void decodeOne(PDRx *rx, PDFrame f, uint32_t epoch) {
    @autoreleasepool {
        pthread_mutex_lock(&rx->m); rx->queued--; BOOL stale = epoch != rx->epoch; pthread_mutex_unlock(&rx->m);
        if (stale) { CTR(epochDrop, 1); free(f.data); return; }
        PDDec *d = &rx->dec; const uint8_t *b = f.data; size_t len = f.len, off = 1;
        BOOL key = len >= 1 && (b[0] & PD_F_KEY);
        if (len < 1) { free(f.data); decFail(rx, f.seq); return; }
        if (atomic_exchange(&d->rebuild, 0)) { decDestroy(d); d->spsLen = 0; d->ppsLen = 0; }   // watchdog asked for a fresh VT session
        if (key) {
            if (len < 5) { free(f.data); decFail(rx, f.seq); return; }
            size_t sl = pd_g16(b + 1), pl = pd_g16(b + 3); off = 5 + sl + pl;
            if (!sl || !pl || off > len || sl + pl > sizeof(d->params)) { free(f.data); decFail(rx, f.seq); return; }
            if (!d->session || d->spsLen != sl || d->ppsLen != pl || memcmp(d->params, b + 5, sl + pl)) {
                if (!decMake(d, rx, b + 5, sl, b + 5 + sl, pl)) { free(f.data); decFail(rx, f.seq); return; }
                memcpy(d->params, b + 5, sl + pl); d->spsLen = sl; d->ppsLen = pl;
            }
        }
        if (!d->session) { free(f.data); decFail(rx, f.seq); return; }
        if (atomic_load(&d->needKey) && !key) { CTR(keyDrop, 1); free(f.data); return; }   // never decode a delta frame without its reference
        const uint8_t *nal = b + off; size_t nlen = len - off, o = 0;
        while (o + 4 <= nlen) { uint32_t n = pd_g32(nal + o); o += 4; if (!n || n > nlen - o) break; o += n; }
        if (!nlen || o != nlen) { free(f.data); decFail(rx, f.seq); return; }

        CMBlockBufferRef block = NULL;
        OSStatus result = pdWrapFrame(f.data, len, off, &block);
        if (result != noErr) { decFail(rx, f.seq); return; }
        CMSampleBufferRef sample = NULL;
        CMSampleTimingInfo timing = { kCMTimeInvalid, CMTimeMake((int64_t)f.pts, 1000000), kCMTimeInvalid };
        size_t sampleSize = nlen;
        result = CMSampleBufferCreateReady(kCFAllocatorDefault, block, d->format, 1, 1, &timing, 1, &sampleSize, &sample);
        CFRelease(block);
        if (result != noErr || !sample) { if(sample)CFRelease(sample); decFail(rx, f.seq); return; }
        CFArrayRef attachments = CMSampleBufferGetSampleAttachmentsArray(sample, true);
        if (attachments && CFArrayGetCount(attachments)) {
            CFMutableDictionaryRef dict = (CFMutableDictionaryRef)CFArrayGetValueAtIndex(attachments, 0);
            CFDictionarySetValue(dict, kCMSampleAttachmentKey_DisplayImmediately, kCFBooleanTrue);
            CFDictionarySetValue(dict, kCMSampleAttachmentKey_NotSync, key ? kCFBooleanFalse : kCFBooleanTrue);
        }
        BOOL async; PDDecA *da; pthread_mutex_lock(&d->dm); async = d->async; da = d->da; pthread_mutex_unlock(&d->dm);
        if (async && da) {
            // ---- production path: bounded asynchronous decode. Submission order == decode order == presentation order.
            uint32_t token = pdda_submit_begin(da, f.seq, (uint8_t)key, f.complete, epoch, 0.040);
            if (!token) { CFRelease(sample); PDLOGF(@"[VT] no free decode slot within 40 ms (in flight %u): decoder stalled, resyncing", pdds_inflight(&da->slots)); decFail(rx, f.seq); return; }
            if (key) atomic_store(&d->needKey, false);   // the decoder now has its reference; deltas behind it are valid (a failed key re-arms needKey via decFail)
            VTDecodeInfoFlags info = 0;
            result = VTDecompressionSessionDecodeFrame(d->session, sample, kVTDecodeFrame_EnableAsynchronousDecompression, (void *)(uintptr_t)token, &info);
            CFRelease(sample);   // VideoToolbox retains the sample (and so the compressed block) until the frame completes
            if (result != noErr) { pdda_submit_failed(da, token); PDLOGF(@"[VT] DecodeFrame submit failed: %d", (int)result); decFail(rx, f.seq); }
            return;   // completion (present / stats / failure) happens in decodedFrameAsync -> pdda_on_output
        }
        // ---- diagnostic fallback: synchronous decode (v0.9.0 behaviour: wait for every frame)
        double t0 = CACurrentMediaTime();
        VTDecodeInfoFlags info = 0; PDDecoded decoded = {0};
        result = VTDecompressionSessionDecodeFrame(d->session, sample, 0, &decoded, &info);
        OSStatus waitStatus = VTDecompressionSessionWaitForAsynchronousFrames(d->session);
        CFRelease(sample);
        double t1 = CACurrentMediaTime();
        uint32_t seq = f.seq; double complete = f.complete;
        if (result != noErr || waitStatus != noErr || !decoded.image) {
            PDLOGF(@"[VT] Decode failed: %d wait %d image %d", (int)result, (int)waitStatus, decoded.image != NULL);
            if (decoded.image) CVPixelBufferRelease(decoded.image);
            decFail(rx, seq); return;
        }
        pthread_mutex_lock(&rx->m); BOOL stillCurrent=(epoch==rx->epoch);
        if(key && stillCurrent){atomic_store(&d->needKey,false);atomic_store(&rx->keyConfirm,1);}   // recovery confirmed only after the key frame decoded
        pthread_mutex_unlock(&rx->m);
        if(stillCurrent)[rx->app offerFrame:decoded.image pts:decoded.pts complete:complete];
        CVPixelBufferRelease(decoded.image);
        stAdd(ST_DEC, (t1 - t0) * 1000); stAdd(ST_PIPE, (CACurrentMediaTime() - complete) * 1000);
    }
}

// Network thread: hand a complete, in-order frame to the decoder with bounded queueing.
static void rxDeliver(PDRx *rx, PDFrame *f) {
    CTR(frames, 1);
    stAdd(f->key ? ST_KEY : ST_REASM, (f->complete - f->first) * 1000);
    rx->echoSeq = f->seq; rx->echoAt = f->complete;
    pthread_mutex_lock(&rx->m);
    if(rx->decFail){pthread_mutex_unlock(&rx->m);CTR(epochDrop,1);free(f->data);return;}
    if (f->key && rx->queued > 0) rx->epoch++;          // a key frame supersedes everything still waiting
    if (rx->queued >= PD_DECQ) {              // decoder cannot keep up: resync instead of growing latency
        rx->epoch++; rx->decFail = 1; rx->failSeq = f->seq;atomic_store(&rx->dec.needKey,true);
        pthread_mutex_unlock(&rx->m); CTR(overflow, 1); free(f->data); return;
    }
    rx->queued++; if (rx->queued > rx->qmax) rx->qmax = rx->queued;
    uint32_t ep = rx->epoch; pthread_mutex_unlock(&rx->m);
    PDFrame copy = *f;
    dispatch_async(rx->decQ, ^{ decodeOne(rx, copy, ep); });
}
static int rxCanDeliver(void *c) { PDRx *rx=c; pthread_mutex_lock(&rx->m); int ok=!rx->decFail && rx->queued<PD_DECQ; pthread_mutex_unlock(&rx->m); return ok; }
static void rxFrameCB(void *c, PDFrame *f) { rxDeliver((PDRx *)c, f); }

static void rxReport(PDRx *rx, double now) {
    uint32_t w[PD_REPORT_WORDS_V2] = {0}; PDHist reasm, dec, gap, e2e, agap;
    stTake(ST_REASM, 1, &reasm); stTake(ST_DEC, 1, &dec); stTake(ST_GAP, 1, &gap); stTake(ST_E2E, 1, &e2e);
    stTake(ST_AGAP, 1, &agap); stTake(ST_KEY, 1, &(PDHist){0}); stTake(ST_PIPE, 1, &(PDHist){0}); stTake(ST_DRAW, 1, &(PDHist){0});
    pthread_mutex_lock(&stLock); PDCtr c = ctrRep; memset(&ctrRep, 0, sizeof ctrRep); pthread_mutex_unlock(&stLock);
    pthread_mutex_lock(&rx->m); int qmax = rx->qmax; rx->qmax = rx->queued; pthread_mutex_unlock(&rx->m);
    PDReasm *r = &rx->reasm;
    w[0] = (uint32_t)((now - rx->tRepLast) * 1000); w[1] = (uint32_t)c.frames; w[2] = (uint32_t)c.lost;
    w[3] = (uint32_t)(r->chunksExp - rx->pChunks); w[4] = (uint32_t)(r->fec - rx->pFec); w[5] = (uint32_t)(r->retx - rx->pRetx); w[6] = (uint32_t)(r->nacksSent - rx->pNacks);
    w[7] = (uint32_t)(pdh_pct(&reasm, .95) * 1000); w[8] = (uint32_t)(pdh_avg(&dec) * 1000); w[9] = (uint32_t)(pdh_pct(&dec, .95) * 1000); w[10] = (uint32_t)(dec.max * 1000);
    w[11] = (uint32_t)c.presented; w[12] = (uint32_t)(pdh_pct(&gap, .99) * 1000); w[13] = (uint32_t)qmax; w[14] = (uint32_t)c.rxBytes;
    w[15] = rx->echoSeq; w[16] = rx->echoSeq == 0xFFFFFFFFu ? 0 : (uint32_t)((now - rx->echoAt) * 1e6);
    w[17] = r->next - 1; w[18] = ((rx->udp>=0 && !r->synced) || atomic_load(&rx->dec.needKey)) ? 1 : 0; w[19] = (uint32_t)(pdh_pct(&e2e, .95) * 1000);
    rx->pChunks = r->chunksExp; rx->pFec = r->fec; rx->pRetx = r->retx; rx->pNacks = r->nacksSent; rx->echoSeq = 0xFFFFFFFFu; rx->tRepLast = now;
    // v2 words (only when HELLO negotiated PD_CAP_REPORT2; a legacy host gets the unchanged 20-word report)
    pthread_mutex_lock(&stLock); PDCtr cum = ctrCum; pthread_mutex_unlock(&stLock);
    w[20] = rx->reportSeq++; w[21] = (uint32_t)((now - rx->tStart) * 1000); w[22] = (uint32_t)cum.presented; w[23] = (uint32_t)cum.frames; w[24] = (uint32_t)cum.lost;
    w[25] = (uint32_t)(pdh_pct(&agap, .99) * 1000); w[26] = (uint32_t)cum.stall; w[27] = (uint32_t)cum.vsyncMissed;
    uint32_t nw = (rx->caps & PD_CAP_REPORT2) ? PD_REPORT_WORDS_V2 : PD_REPORT_WORDS;
    uint8_t b[PD_REPORT_WORDS_V2 * 4]; for (uint32_t i = 0; i < nw; i++) pd_p32(b + 4 * i, w[i]);
    fbSend(rx, PD_C_REPORT, b, nw * 4);
}
static void rxHello(PDRx *rx, const uint8_t *p, size_t n) {
    PDHello h; if (!pd_unpack_hello(p, n, &h)) { PDLOGF(@"[HELLO] malformed host hello ignored (%zu bytes)", n); return; }
    rx->peerCaps = h.caps; rx->helloSeen = 1;
    rx->caps = h.caps & (PD_CAP_REPORT2 | PD_CAP_IDR2 | PD_CAP_AUX);
    if ((h.caps & PD_CAP_CURSOR) && (h.caps & PD_CAP_AUX) && ![[NSUserDefaults standardUserDefaults] boolForKey:@"NoCursorOverlay"]) rx->caps |= PD_CAP_CURSOR;   // overlay cursor (ASYNCDEC stays informational)
    pthread_mutex_lock(&gSessLock); memcpy(gAuxToken, h.token, 16); gAuxTokenValid = (rx->caps & PD_CAP_AUX) ? 1 : 0; pthread_mutex_unlock(&gSessLock);
    PDHello r; memset(&r, 0, sizeof r); r.caps = rx->caps | (gSyncDecode ? 0 : PD_CAP_ASYNCDEC); r.version = PD_VERSION_WORD;
    r.generation = h.generation; r.flags = PD_HF_SYNC; // ASYNCDEC is informational
    uint8_t b[16 + PD_HELLO_WORDS * 4]; pd_p32(b, PD_C_HELLO); pd_p32(b + 4, PD_HELLO_WORDS * 4); pd_p32(b + 8, 0); pd_p32(b + 12, 0); pd_pack_hello(b + 16, &r);
    PDNStat w = pdn_write_full(rx->fd, b, sizeof b, pdn_now() + 1.0, rx->cancel);
    PDLOGF(@"[HELLO] host v%u.%u.%u caps=0x%x -> negotiated 0x%x (report2=%d idr2=%d aux=%d); reply %s", (h.version >> 16) & 0xFF, (h.version >> 8) & 0xFF, h.version & 0xFF, h.caps, rx->caps,
        !!(rx->caps & PD_CAP_REPORT2), !!(rx->caps & PD_CAP_IDR2), !!(rx->caps & PD_CAP_AUX), pdn_str(w.r));
}
static void rxLog(PDRx *rx, double now) {
    PDHist re, ke, de, pi; stTake(ST_REASM, 0, &re); stTake(ST_KEY, 0, &ke); stTake(ST_DEC, 0, &de); stTake(ST_PIPE, 0, &pi);
    pthread_mutex_lock(&stLock); PDCtr c = ctrLog; ctrLog.frames = ctrLog.lost = ctrLog.rxBytes = ctrLog.decErr = ctrLog.epochDrop = ctrLog.keyDrop = ctrLog.overflow = 0; pthread_mutex_unlock(&stLock);
    PDReasm *r = &rx->reasm; double el = now - rx->tLogLast; rx->tLogLast = now;
    PDLOGF(@"[NET-RX] %s | frames=%llu (%.1f/s) lost=%llu | pkts=%llu dup=%llu late=%llu depDrop=%llu | FEC=%llu retx=%llu NACK=%llu keySkip=%llu | reasm ms p50/p95/p99/max %.1f/%.1f/%.1f/%.1f | key reasm max %.1f | rx %.2f Mbps | rtt est %.1f ms",
        rx->udp >= 0 ? "UDP" : "TCP", (unsigned long long)c.frames, c.frames / el, (unsigned long long)c.lost, (unsigned long long)(r->pkts - rx->pPkts), (unsigned long long)(r->dup - rx->pDup), (unsigned long long)(r->late - rx->pLate), (unsigned long long)(r->depDrop - rx->pDep),
        (unsigned long long)r->fec, (unsigned long long)r->retx, (unsigned long long)r->nacksSent, (unsigned long long)r->keySkips,
        pdh_pct(&re, .5), pdh_pct(&re, .95), pdh_pct(&re, .99), re.max, ke.max, c.rxBytes * 8.0 / el / 1e6, r->rtt * 1000);
    PDLOGF(@"[REASM-FLOW] deferred delivery checks=%llu late parity=%llu retained bytes=%lu",(unsigned long long)r->deferred,(unsigned long long)r->lateParity,(unsigned long)r->bytes);
    rx->pPkts = r->pkts; rx->pDup = r->dup; rx->pLate = r->late; rx->pDep = r->depDrop;
    {   // decoder heartbeat: slot utilisation and callback accounting (async) or mode (sync)
        pthread_mutex_lock(&rx->dec.dm); PDDecA *da = rx->dec.da;
        if (da) { PDDSlots *t = &da->slots; PDLOGF(@"[DEC-HB] ASYNC inflight=%u hiWater=%u/%u submitted=%llu completed=%llu | presented=%llu failed=%llu stale=%llu late=%llu spurious=%llu noSink=%llu full=%llu | oldest %.0f ms wdTrips=%u leaks=%llu",
            pdds_inflight(t), t->hiWater, t->maxInflight, (unsigned long long)t->submitted, (unsigned long long)t->completed, (unsigned long long)da->presented, (unsigned long long)da->failed, (unsigned long long)da->stale,
            (unsigned long long)da->late, (unsigned long long)da->spurious, (unsigned long long)da->noSink, (unsigned long long)da->submitFull, pdds_oldest_age(t, pdn_now()) * 1000, rx->dec.wdTrips, (unsigned long long)rx->dec.daLeaked); }
        else PDLOGF(@"[DEC-HB] %@ decode (no slot table) wdTrips=%u", rx->dec.session ? @"SYNC" : @"no session yet", rx->dec.wdTrips);
        pthread_mutex_unlock(&rx->dec.dm);
        if (gDecQuar.added || gDecQuar.overflow) PDLOGF(@"[DEC-QUAR] parked=%u/%d added=%llu reclaimed=%llu overflow-leaks=%llu (bounded; async disabled when full)", pdq_count(&gDecQuar), PDQ_CAP, (unsigned long long)gDecQuar.added, (unsigned long long)gDecQuar.reclaimed, (unsigned long long)gDecQuar.overflow);
    }
    PDRecvRec *rr = &rx->rr;
    PDLOGF(@"[RECOVERY-RX] episodes=%llu requests=%llu confirmed=%llu failed=%llu merged=%llu | last %.0f ms max %.0f ms | active=%d epoch=%u | caps=0x%x hello=%d",
        (unsigned long long)rr->episodes, (unsigned long long)rr->requests, (unsigned long long)rr->confirmed, (unsigned long long)rr->failed, (unsigned long long)rr->merged,
        rr->lastRecoveryS * 1000, rr->maxRecoveryS * 1000, pdrr_active(rr), rr->epoch, rx->caps, rx->helloSeen);
    {   uint64_t rss = pdl_rss_bytes(); if (rss > rx->rssPeak) rx->rssPeak = rss; double cpu = pdl_cpu_seconds();
        double pct = rx->lastCpuAt > 0 && now > rx->lastCpuAt ? (cpu - rx->lastCpu) / (now - rx->lastCpuAt) * 100.0 : 0; rx->lastCpu = cpu; rx->lastCpuAt = now;
        PDLOGF(@"[RESOURCE] rss=%.1f MiB (peak %.1f) cpu=%.1f%% uptime=%.0fs | log written=%lu dropped=%lu rotations=%u", rss / 1048576.0, rx->rssPeak / 1048576.0, pct, now - rx->tStart, pdl_g.written, pdl_g.dropped, pdl_g.rotations); }
    PDLOGF(@"[DECODE] avg=%.2f ms p50/p95/p99/max %.2f/%.2f/%.2f/%.2f | complete-to-decoded p95 %.2f max %.2f | samples=%u | decode errors=%llu epoch drops=%llu delta-without-key drops=%llu queue overflow=%llu",
        pdh_avg(&de), pdh_pct(&de, .5), pdh_pct(&de, .95), pdh_pct(&de, .99), de.max, pdh_pct(&pi, .95), pi.max, de.n,
        (unsigned long long)c.decErr, (unsigned long long)c.epochDrop, (unsigned long long)c.keyDrop, (unsigned long long)c.overflow);
}

@implementation App

// All touch state and socket writes are main-thread confined. Never block UIKit.
- (void)closeTouch {
    if(self.touchFD>=0){PDAuxRx *rx=self.auxRx;int fd=self.touchFD;if(rx){atomic_store_explicit(&rx->stop, 1, memory_order_release);}self.auxRx=NULL;self.touchFD=-1;shutdown(fd,SHUT_RDWR);
        if(!rx)close(fd);else if(atomic_exchange_explicit(&rx->done, 1, memory_order_acq_rel)){close(fd);free(rx);}}   // fd closed by whoever finishes second; touchFD is cleared first so no write can hit a reused descriptor
    pthread_mutex_lock(&gCurLock);gCurGen++;memset(&gCur,0,sizeof gCur);pthread_mutex_unlock(&gCurLock);pdcv_reset(&gCV,0);gCurShapeId=0;gOvReq=0;gBaked=1;pdCurHide();   // aux down: overlay hidden at once (host restores the baked cursor)
    self.touchDragging=NO; self.relativeDrag=NO; self.modifiers=0; [self.inputField resignFirstResponder];
}
- (BOOL)touchPoint:(CGPoint)p clamp:(BOOL)clamp result:(CGPoint*)out {
    CGSize v=self.gpu.bounds.size,f=self.touchFrameSize;
    if(self.touchFD<0||self.gpu.hidden||f.width<=0||f.height<=0||v.width<=0||v.height<=0)return NO;
    CGFloat scale=MIN(v.width/f.width,v.height/f.height),w=f.width*scale,h=f.height*scale;
    CGFloat x=(p.x-(v.width-w)/2)/w,y=(p.y-(v.height-h)/2)/h;
    if(!clamp&&(x<0||x>1||y<0||y>1))return NO;
    *out=CGPointMake(MAX(0,MIN(1,x)),MAX(0,MIN(1,y)));return YES;
}
- (BOOL)emitTouch:(uint32_t)type point:(CGPoint)p dx:(int)dx dy:(int)dy {
    if(self.touchFD<0)return NO;
    uint32_t packet[6]={htonl(PD_TOUCH_EVENT),htonl(type),htonl((uint32_t)llround(p.x*1000000)),htonl((uint32_t)llround(p.y*1000000)),htonl((uint32_t)dx),htonl((uint32_t)dy)};
    size_t sent=0;
    while(sent<sizeof(packet)){
        ssize_t n=send(self.touchFD,(uint8_t*)packet+sent,sizeof(packet)-sent,0);
        if(n>0){sent+=(size_t)n;continue;}
        if(n<0&&errno==EINTR)continue;
        if(n<0&&(errno==EAGAIN||errno==EWOULDBLOCK)&&sent==0&&(type==4||type==6||type==7||type==11))return NO;
        // Never discard a partially transmitted event: close cleanly rather than desync TCP.
        PDLOGF(@"[TOUCH] Input socket blocked/closed; partial=%u type=%u",(unsigned)sent,type);[self closeTouch];return NO;
    }
    if(type!=11){pdcv_sent(&gCV);if(type!=6&&type<=7)pdcv_local(&gCV,p.x,p.y,CACurrentMediaTime());}   // ack counter + local prediction
    if(type==1)PDLOGF(@"[TOUCH-TX] click x=%.3f y=%.3f",p.x,p.y);
    return YES;
}
- (BOOL)command:(uint32_t)type x:(uint32_t)x y:(uint32_t)y {return [self emitTouch:type point:CGPointMake(x/1000000.0,y/1000000.0) dx:0 dy:0];}
- (void)key:(NSUInteger)key flags:(NSUInteger)flags {[self command:9 x:(uint32_t)key y:(uint32_t)flags];}
- (void)systemAction:(NSUInteger)n {if(self.touchFD<0)return;[self command:10 x:(uint32_t)n y:0];if(n==1)[self.inputField becomeFirstResponder];}
- (void)toggleKeyboard {if(self.touchFD<0)return;if(self.inputField.isFirstResponder)[self.inputField resignFirstResponder];else [self.inputField becomeFirstResponder];}
- (void)toggleMode {if(self.relativeDrag)[self emitTouch:5 point:self.cursorPoint dx:0 dy:0];self.trackpadMode=!self.trackpadMode;self.relativeDrag=NO;[self.modeButton setTitle:self.trackpadMode?@"Trackpad":@"Direct" forState:UIControlStateNormal];}
- (void)toggleDrag {if(!self.trackpadMode||self.touchFD<0)return;self.relativeDrag=!self.relativeDrag;[self emitTouch:self.relativeDrag?3:5 point:self.cursorPoint dx:0 dy:0];}
- (void)setSessionUI:(BOOL)active {
    self.sessionActive=active;
    self.tabs.selectedSegmentIndex=0;
    self.tabs.hidden=active;
    self.helpPanel.hidden=YES;
    self.toolbar.hidden=YES;
    self.toolsButton.hidden=!active;
    [self.toolsButton setTitle:@"Tools" forState:UIControlStateNormal];
    [self.inputField resignFirstResponder];
}
- (void)showTools {
    if(!self.sessionActive)return;
    self.toolsButton.hidden=NO;
    self.toolbar.hidden=!self.toolbar.hidden;
    [self.toolsButton setTitle:self.toolbar.hidden?@"Tools":@"Hide tools" forState:UIControlStateNormal];
}
- (void)toggleToolsGesture:(UITapGestureRecognizer*)g {
    if(!self.sessionActive)return;
    if(self.toolsButton.hidden){self.toolsButton.hidden=NO;self.toolbar.hidden=NO;[self.toolsButton setTitle:@"Hide tools" forState:UIControlStateNormal];}
    else if(!self.toolbar.hidden){self.toolbar.hidden=YES;self.toolsButton.hidden=YES;}
    else [self showTools];
}
- (void)cycleBuffer:(UIButton*)b {
    unsigned mode;
    @synchronized(self){
        bufferMode=(bufferMode+1)%4; mode=bufferMode;
        pdp_set_mode(&pp,bufferMode,pdPBRel);
    }
    [b setTitle:mode?[NSString stringWithFormat:@"Buffer %u",mode]:@"Buffer 0" forState:UIControlStateNormal];
    PDLOGF(@"[PRESENT] buffer mode=%u",mode);
}
- (void)toolAction:(UIButton*)b {
    switch(b.tag){case 1:[self systemAction:2];break;case 2:[self systemAction:1];break;case 3:[self toggleKeyboard];break;case 4:if(self.relativeDrag)[self toggleDrag];[self toggleMode];break;case 5:[self toggleDrag];break;case 6:[self systemAction:3];break;case 7:[self systemAction:4];break;case 8:[self systemAction:5];break;case 9:self.toolbar.hidden=YES;self.toolsButton.hidden=YES;break;case 10: [self cycleBuffer:b];break;}
}
- (void)tabChanged:(UISegmentedControl*)t {if(self.sessionActive)return;self.helpPanel.hidden=t.selectedSegmentIndex==0;if(!self.helpPanel.hidden)[self.inputField resignFirstResponder];}
- (void)accessory:(UIButton*)b {if(b.tag>=200){self.modifiers^=(1u<<(b.tag-200));b.selected=(self.modifiers&(1u<<(b.tag-200)))!=0;b.backgroundColor=b.selected?[UIColor grayColor]:[UIColor darkGrayColor];}else [self key:b.tag flags:self.modifiers];}
- (BOOL)textField:(UITextField*)field shouldChangeCharactersInRange:(NSRange)range replacementString:(NSString*)str {
    if(self.touchFD<0)return NO;
    if(!str.length){[self key:51 flags:self.modifiers];return NO;}
    for(NSUInteger i=0;i<str.length;i++){unichar c=[str characterAtIndex:i],d=0;if(c>=0xD800&&c<=0xDBFF&&i+1<str.length){d=[str characterAtIndex:i+1];if(d>=0xDC00&&d<=0xDFFF)i++;else d=0;}
        if(self.modifiers){static const int map[26]={0,11,8,2,14,3,5,4,34,38,40,37,46,45,31,35,12,15,1,17,32,9,13,7,16,6};if(c>='A'&&c<='Z')c+=32;if(c>='a'&&c<='z')[self key:map[c-'a'] flags:self.modifiers];else if(c==' ')[self key:49 flags:self.modifiers];else [self command:8 x:c y:d];}else [self command:8 x:c y:d];}
    return NO;
}
- (BOOL)textFieldShouldReturn:(UITextField*)field {[self key:36 flags:self.modifiers];return NO;}
- (UIButton*)smallButton:(NSString*)title tag:(NSInteger)tag action:(SEL)action frame:(CGRect)frame {UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.frame=frame;b.tag=tag;[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];b.backgroundColor=[UIColor darkGrayColor];[b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];return b;}
- (void)installNavigation:(UIView*)root {
    self.cursorPoint=CGPointMake(.5,.5); CGFloat w=root.bounds.size.width,h=root.bounds.size.height;
    self.inputField=[[UITextField alloc]initWithFrame:CGRectMake(0,0,1,1)];self.inputField.alpha=.02;self.inputField.delegate=self;self.inputField.text=@" ";self.inputField.autocorrectionType=UITextAutocorrectionTypeNo;self.inputField.autocapitalizationType=UITextAutocapitalizationTypeNone;self.inputField.spellCheckingType=UITextSpellCheckingTypeNo;[root addSubview:self.inputField];
    UIView *access=[[UIView alloc]initWithFrame:CGRectMake(0,0,w,44)];access.backgroundColor=[UIColor blackColor];NSArray *labels=@[@"esc",@"tab",@"⌘",@"⌥",@"⌃",@"⇧",@"←",@"→",@"↑",@"↓",@"return",@"space"];int codes[]={53,48,200,201,202,203,123,124,126,125,36,49};for(NSUInteger i=0;i<labels.count;i++){UIButton *b=[self smallButton:labels[i] tag:codes[i] action:@selector(accessory:) frame:CGRectMake(i*w/labels.count,2,w/labels.count-2,40)];[access addSubview:b];}self.inputField.inputAccessoryView=access;
    self.toolbar=[[UIView alloc]initWithFrame:CGRectMake(0,44,w,48)];self.toolbar.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleBottomMargin;self.toolbar.backgroundColor=[UIColor colorWithWhite:.12 alpha:.95];NSArray *names=@[@"Dock",@"Spotlight",@"Keyboard",@"Direct",@"Drag",@"Mission Control",@"Space ←",@"Space →",@"Hide all",@"Buffer 0"];for(NSUInteger i=0;i<names.count;i++){UIButton*b=[self smallButton:names[i] tag:i+1 action:@selector(toolAction:) frame:CGRectMake(i*w/names.count,2,w/names.count-2,44)];b.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleLeftMargin|UIViewAutoresizingFlexibleRightMargin;b.titleLabel.font=[UIFont systemFontOfSize:12];b.titleLabel.adjustsFontSizeToFitWidth=YES;if(i==3)self.modeButton=b;[self.toolbar addSubview:b];}self.toolbar.hidden=YES;[root addSubview:self.toolbar];
    self.helpPanel=[[UIView alloc]initWithFrame:CGRectMake(0,44,w,h-44)];self.helpPanel.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;self.helpPanel.backgroundColor=[UIColor colorWithWhite:.12 alpha:1];UITextView *guide=[[UITextView alloc]initWithFrame:CGRectInset(self.helpPanel.bounds,20,16)];guide.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;guide.editable=NO;guide.backgroundColor=[UIColor clearColor];guide.textColor=[UIColor whiteColor];guide.font=[UIFont systemFontOfSize:18];guide.text=@"PersonalDisplay — How to\n\nCONNECT\nOpen the app, then start the Mac host with touch keepawake. Allow Accessibility on Mac. Use trusted Wi-Fi or USB.\n\nDIRECT TOUCH\nTap: click. Double tap: double click. Hold: right click. One finger pan: drag. Two fingers: scroll.\n\nTRACKPAD\nTools > Direct switches to Trackpad. Move one finger to move the pointer. Tap to click; hold to right click. Drag button toggles a held left button; tap Drag again to release.\n\nNAVIGATION\nTools > Dock attempts to reveal the Dock at the virtual display edge; Spotlight opens search (Command-Space) and the keyboard. Tools > Mission Control opens Mac Mission Control (Control-Up); Space arrows switch Mac desktops. Use Tools > Keyboard for typing. Three- and four-finger navigation gestures are removed to avoid iOS conflicts. During streaming, Display and How to disappear. Tap Tools to expand or collapse the toolbar. Hide all removes all controls. Double-tap with TWO fingers on the video to restore Tools; repeat to hide all again. Tabs return after disconnection.\n\nKEYBOARD\nType using the iOS keyboard. Accessory keys send Esc, Tab, arrows, Return, Space and toggle Command/Option/Control/Shift for Latin-letter shortcuts. Tap modifiers again to clear. Tools > Keyboard toggles the keyboard.\n\nPOWER\nkeepawake prevents idle sleep on AC; closed-lid sleep remains controlled by macOS.\n\nIf the video connection drops, wait for the host to reconnect. The Mac virtual display stays active during recovery. Video may lag on congested Wi-Fi.";[self.helpPanel addSubview:guide];self.helpPanel.hidden=YES;[root addSubview:self.helpPanel];
    self.tabs=[[UISegmentedControl alloc]initWithItems:@[@"Display",@"How to"]];self.tabs.frame=CGRectMake(8,6,180,32);self.tabs.selectedSegmentIndex=0;self.tabs.tintColor=[UIColor whiteColor];self.tabs.backgroundColor=[UIColor colorWithWhite:.15 alpha:.85];[self.tabs addTarget:self action:@selector(tabChanged:) forControlEvents:UIControlEventValueChanged];[root addSubview:self.tabs];self.toolsButton=[self smallButton:@"Tools" tag:0 action:@selector(showTools) frame:CGRectMake(w-112,6,104,32)];self.toolsButton.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin;[root addSubview:self.toolsButton];[self setSessionUI:NO];
}
- (void)touchTap:(UITapGestureRecognizer*)g {CGPoint p;if(self.trackpadMode){[self emitTouch:1 point:self.cursorPoint dx:(int)g.numberOfTapsRequired dy:0];return;}if([self touchPoint:[g locationInView:self.gpu] clamp:NO result:&p]) [self emitTouch:1 point:p dx:(int)g.numberOfTapsRequired dy:0];}
- (void)touchRight:(UILongPressGestureRecognizer*)g {CGPoint p;if(self.trackpadMode){if(g.state==UIGestureRecognizerStateBegan)[self emitTouch:2 point:self.cursorPoint dx:0 dy:0];return;}if(g.state==UIGestureRecognizerStateBegan&&[self touchPoint:[g locationInView:self.gpu] clamp:NO result:&p])[self emitTouch:2 point:p dx:0 dy:0];}
- (void)touchPan:(UIPanGestureRecognizer*)g {
    CGPoint p;
    if(self.trackpadMode){CGPoint d=[g translationInView:self.gpu];[g setTranslation:CGPointZero inView:self.gpu];if(g.state==UIGestureRecognizerStateChanged||g.state==UIGestureRecognizerStateBegan){CGSize z=self.gpu.bounds.size;if(z.width>0&&z.height>0){self.cursorPoint=CGPointMake(MAX(0,MIN(1,self.cursorPoint.x+d.x/z.width*1.5)),MAX(0,MIN(1,self.cursorPoint.y+d.y/z.height*1.5)));[self emitTouch:self.relativeDrag?4:7 point:self.cursorPoint dx:0 dy:0];}}return;}
    if(g.state==UIGestureRecognizerStateBegan){CGPoint loc=[g locationInView:self.gpu],d=[g translationInView:self.gpu];if([self touchPoint:CGPointMake(loc.x-d.x,loc.y-d.y) clamp:NO result:&p]){self.touchLast=p;self.touchDragging=[self emitTouch:3 point:p dx:0 dy:0];}}
    if(!self.touchDragging)return;
    if([self touchPoint:[g locationInView:self.gpu] clamp:YES result:&p])self.touchLast=p;
    if(g.state==UIGestureRecognizerStateEnded||g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed){[self emitTouch:5 point:self.touchLast dx:0 dy:0];self.touchDragging=NO;}
    else [self emitTouch:4 point:self.touchLast dx:0 dy:0];
}
- (void)touchScroll:(UIPanGestureRecognizer*)g {
    CGPoint p,d=[g translationInView:self.gpu];
    if(g.state==UIGestureRecognizerStateBegan){self.scrollLast=d;return;}
    if(g.state!=UIGestureRecognizerStateChanged)return;
    int dx=(int)MAX(-4096,MIN(4096,lrint(d.x-self.scrollLast.x))),dy=(int)MAX(-4096,MIN(4096,lrint(d.y-self.scrollLast.y)));self.scrollLast=d;
    if((dx||dy)&&[self touchPoint:[g locationInView:self.gpu] clamp:NO result:&p])[self emitTouch:6 point:p dx:dx dy:dy];
}
- (void)installTouchGestures {
    self.gpu.userInteractionEnabled=YES;self.gpu.multipleTouchEnabled=YES;
    UITapGestureRecognizer *single=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(touchTap:)];
    UILongPressGestureRecognizer *right=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(touchRight:)];right.minimumPressDuration=.55;
    UIPanGestureRecognizer *drag=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(touchPan:)];drag.maximumNumberOfTouches=1;
    UIPanGestureRecognizer *scroll=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(touchScroll:)];scroll.minimumNumberOfTouches=2;scroll.maximumNumberOfTouches=2;
    for(UIGestureRecognizer *g in @[single,right,drag,scroll])[self.gpu addGestureRecognizer:g];
    UITapGestureRecognizer *toolsTap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(toggleToolsGesture:)];toolsTap.numberOfTouchesRequired=2;toolsTap.numberOfTapsRequired=2;[self.gpu addGestureRecognizer:toolsTap];
    single.numberOfTouchesRequired=1;right.numberOfTouchesRequired=1;
}
- (void)applicationWillResignActive:(UIApplication*)application { [self closeTouch]; }

- (void)offerFrame:(CVPixelBufferRef)frame pts:(CMTime)timestamp complete:(double)complete {
    double now=CACurrentMediaTime(), pts=CMTimeGetSeconds(timestamp);
    @synchronized(self) {
        if (!self.gpuActive) return;
        if(bufferMode==0){
            offered++; previousArrival=now;
            if(pp.clockValid && isfinite(pts) && pts>pp.prevPts && pts-pp.prevPts<0.15 && now-pp.prevArr<0.15) pp.jitter=0.9*pp.jitter+0.1*fabs((now-pp.prevArr)-(pts-pp.prevPts)); else pp.jitter=0;
            pp.prevPts=pts; pp.prevArr=now; pp.clockValid=isfinite(pts);
            if(self.latest){CVPixelBufferRelease(self.latest);overflowDrops++;}
            self.latest=CVPixelBufferRetain(frame);
            latestOffer=now; latestComplete=complete; latestPts=pts;
            return;
        }
        // Sender and receiver clocks are unrelated: pd_playout.h estimates the offset and adaptive delay. Ownership: retain here.
        offered++; previousArrival=now;
        pp.mode=bufferMode;uint64_t ovBefore=pp.overflow,laBefore=pp.late;
        pdp_offer(&pp,(void*)CVPixelBufferRetain(frame),now,pts,complete,pdPBRel);
        overflowDrops+=pp.overflow-ovBefore; lateDrops+=pp.late-laBefore;
    }
}

- (void)resetGPU:(BOOL)active {
    @synchronized(self) {
        self.gpuActive=active;
        if(self.latest)CVPixelBufferRelease(self.latest);
        self.latest=NULL;
        pdp_flush(&pp,pdPBRel,0);pp.clockValid=0;pp.anchor=pp.prevPts=pp.prevArr=pp.jitter=0;previousArrival=0;
        offered=overflowDrops=lateDrops=rendered=emptyTicks=0;
        latestPts=drawPts=lastDrawPts=0;lastLinkTs=0;
        reportStart=CACurrentMediaTime();lastDraw=gapMax=residenceTotal=residenceMax=displayTotal=displayMax=0;
        gapOver34=gapOver50=0;
    }
    self.gpu.hidden=YES;
    self.touchFrameSize=CGSizeZero;
    self.screen.hidden=active;
    [self setSessionUI:active];
}

- (void)cursorTick:(double)now {   // main thread, display-link rate
    { PDAuxRx *arx=self.auxRx; if(arx&&atomic_load_explicit(&arx->eof, memory_order_acquire)){PDLOGF(@"[TOUCH] aux channel ended by host/network; closing");[self closeTouch];} }
    pthread_mutex_lock(&gCurLock);
    int pn=gCur.posNew,sn=gCur.shapeNew,tn=gCur.stNew;PDCurPos pos=gCur.pos;uint32_t sE=gCur.sEpoch,sId=gCur.sId,sW=gCur.sW,sH=gCur.sH,sHX=gCur.sHX,sHY=gCur.sHY,tE=gCur.stEpoch,tF=gCur.stFlags;
    static uint8_t rg[PD_AX_CURMAX_PX*PD_AX_CURMAX_PX*4];if(sn)memcpy(rg,gCur.rgba,(size_t)sW*sH*4u);
    if(gCur.rxAt>0)gCurRxAt=gCur.rxAt;gCur.posNew=gCur.shapeNew=gCur.stNew=0;pthread_mutex_unlock(&gCurLock);
    if(self.touchFD<0||!gCurLayer){pdCurHide();return;}
    // epoch adoption: a newer host epoch (reconnect / geometry change / clamshell) resets the view; older messages are dropped
    uint32_t e=pn?pos.epoch:(tn?tE:(sn?sE:gCV.epoch));
    if(e&&(!gCV.epoch||(int32_t)(e-gCV.epoch)>0)){uint32_t st=gCV.sentTouch;pdcv_reset(&gCV,e);gCV.sentTouch=st;gCurShapeId=0;gFallback=0;gOvReq=0;gBaked=1;}   // sentTouch is per connection (host ackTouch counts the same way)
    if(sn){if(sE==gCV.epoch){CGImageRef im=pdCurImage(rg,sW,sH);if(im){gCurLayer.contents=(__bridge id)im;CGImageRelease(im);gCurLayer.bounds=CGRectMake(0,0,sW,sH);gCurLayer.anchorPoint=CGPointMake((CGFloat)sHX/sW,(CGFloat)sHY/sH);gCurShapeId=sId;gCV.haveShape=1;gCV.shapeId=sId;}}else gCV.droppedStale++;}
    if(tn){if(tE==gCV.epoch){gOvReq=(tF&1)!=0;gBaked=(tF&2)!=0;int fb=(tF&4)!=0;
            if(fb&&!gCurShapeId){CGImageRef im=pdCurArrow();if(im){gCurLayer.contents=(__bridge id)im;CGImageRelease(im);gCurLayer.bounds=CGRectMake(0,0,24,32);gCurLayer.anchorPoint=CGPointMake(2.0/24,2.0/32);gFallback=1;gCV.haveShape=1;}}}
        else gCV.droppedStale++;}
    if(pn)pdcv_host(&gCV,&pos);
    CGSize v=self.gpu.bounds.size,f=self.touchFrameSize;
    BOOL ok=gOvReq&&!gBaked&&pdcv_should_draw(&gCV)&&!self.gpu.hidden&&f.width>0&&f.height>0&&v.width>0&&v.height>0&&now-gCurRxAt<2.5;
    if(!ok){if(!gCurLayer.hidden){gCurHidden++;}pdCurHide();return;}
    double nx,ny;pdcv_tick(&gCV,now,1,&nx,&ny);
    CGFloat sc=MIN(v.width/f.width,v.height/f.height),w=f.width*sc,h=f.height*sc;
    CGFloat k=gFallback&&!gCurShapeId?sc*0.6:sc;   // host renders the bitmap in FRAME pixels (logical points x frame px per point), so only the video fit scale applies; built-in arrow is drawn ~12x19 px
    gCurLayer.transform=CATransform3DMakeScale(k,k,1);
    gCurLayer.position=CGPointMake((v.width-w)/2+nx*w,(v.height-h)/2+ny*h);gCurLayer.hidden=NO;gCurDrawn++;
    if(now-gCurLog>=10){gCurLog=now;PDLOGF(@"[CURSOR-HB] epoch %u rx pos/shape/state %llu/%llu/%llu bad %llu stale %llu drawn %llu hidden-transitions %llu snaps %llu eased %llu overlay=%d baked=%d fallback=%d",gCV.epoch,(unsigned long long)gCurRxPos,(unsigned long long)gCurRxShape,(unsigned long long)gCurRxState,(unsigned long long)gCurRxBad,(unsigned long long)gCV.droppedStale,(unsigned long long)gCurDrawn,(unsigned long long)gCurHidden,(unsigned long long)gCV.snaps,(unsigned long long)gCV.eased,gOvReq,gBaked,gFallback);}
}
- (void)tick:(CADisplayLink *)link {
    double now=CACurrentMediaTime();BOOL ready=NO;
    if(self.touchFD>=0&&now-lastHb>=1.0){lastHb=now;[self emitTouch:11 point:CGPointZero dx:0 dy:0];}   // aux heartbeat; the host drops the channel after 4 s of silence
    [self cursorTick:now];
    if(self.gpuActive){   // main-thread display-link delivery: a tick later than 1.5 refresh periods means missed vsync(s)
        double dur=link.duration>0?link.duration:1.0/60;
        if(lastLinkTs>0&&link.timestamp-lastLinkTs>1.5*dur){uint64_t m=(uint64_t)((link.timestamp-lastLinkTs)/dur+0.5);if(m>1)CTR(vsyncMissed,m-1);}
        lastLinkTs=link.timestamp;
    }else lastLinkTs=0;
    @synchronized(self) {
        if(!self.gpuActive)return;
        // If several frames are overdue, draw only the newest due frame (older ones are released by pdp_take_due, counted late).
        { void *th=NULL;double tar=0,tco=0,tpt=0;int drained=0;uint64_t laBefore=pp.late;
          if(pdp_take_due(&pp,now,pdPBRel,&th,&tar,&tco,&tpt,&drained)){
            lateDrops+=pp.late-laBefore;
            if(self.latest){CVPixelBufferRelease(self.latest);lateDrops++;}
            self.latest=(CVPixelBufferRef)th; latestOffer=tar; latestComplete=tco; latestPts=tpt;
            (void)drained; // residence recorded when the frame is actually drawn
          } }
        ready=self.latest!=NULL;
        if(!ready && now-previousArrival<0.10 && previousArrival>0)emptyTicks++;
    }
    if(ready){
        self.gpu.hidden=NO;
        drewFrame=NO;double begin=CACurrentMediaTime();[self.gpu display];double end=CACurrentMediaTime();
        if(drewFrame){
        double gapMs=-1;
        @synchronized(self){
            rendered++;double cost=end-begin;displayTotal+=cost;displayMax=fmax(displayMax,cost);
            if(lastDraw>0 && end-lastDraw<0.15){double gap=end-lastDraw;gapMax=fmax(gapMax,gap);if(gap>0.034)gapOver34++;if(gap>0.050)gapOver50++;}
            if(lastDraw>0)gapMs=(end-lastDraw)*1000;
            lastDraw=end;
        }
        CTR(presented,1); if(gapMs>=0){stAdd(ST_GAP,gapMs);if(gapMs<100)stAdd(ST_AGAP,gapMs);}
        // stall: the on-screen gap exceeded the SOURCE capture-time gap by >33 ms while the source was running (<100 ms apart)
        if(gapMs>=0&&lastDrawPts>0&&drawPts>lastDrawPts){double src=(drawPts-lastDrawPts)*1000;if(src<100&&gapMs-src>33)CTR(stall,1);}
        lastDrawPts=drawPts;
        }
    }
    NSString *report=nil;
    @synchronized(self){
        double elapsed=now-reportStart;
        if(elapsed>=2.0){
            if(offered || rendered)report=[NSString stringWithFormat:@"[PRESENT] offered=%.1f FPS | draw calls=%.1f FPS | queue=%u | overflow=%llu late=%llu empty-active-ticks=%llu | gap max=%.2f ms (>34=%u >50=%u; gaps <150ms) | residence avg/max=%.2f/%.2f ms | display call avg/max=%.2f/%.2f ms | jitter=%.2f ms",offered/elapsed,rendered/elapsed,pp.count,(unsigned long long)overflowDrops,(unsigned long long)lateDrops,(unsigned long long)emptyTicks,gapMax*1000,gapOver34,gapOver50,rendered?residenceTotal*1000/rendered:0,residenceMax*1000,rendered?displayTotal*1000/rendered:0,displayMax*1000,pp.jitter*1000];
            offered=overflowDrops=lateDrops=rendered=emptyTicks=0;gapMax=residenceTotal=residenceMax=displayTotal=displayMax=0;gapOver34=gapOver50=0;reportStart=now;
        }
    }
    if(report){
        PDLOGF(@"%@",report);
        PDHist g,dr,e2; stTake(ST_GAP,0,&g); stTake(ST_DRAW,0,&dr); stTake(ST_E2E,0,&e2);
        PDLOGF(@"[PRESENT-STATS] unique draws=%u | presentation gap (includes idle) ms p50/p95/p99/max %.1f/%.1f/%.1f/%.1f | offer-to-draw ms p50/p95/p99 %.1f/%.1f/%.1f | complete-to-draw ms p50/p95/p99/max %.1f/%.1f/%.1f/%.1f (draw submit, not photon time)",g.n,pdh_pct(&g,.5),pdh_pct(&g,.95),pdh_pct(&g,.99),g.max,pdh_pct(&dr,.5),pdh_pct(&dr,.95),pdh_pct(&dr,.99),pdh_pct(&e2,.5),pdh_pct(&e2,.95),pdh_pct(&e2,.99),e2.max);
    }
}

- (BOOL)drawNV12:(CVPixelBufferRef)frame view:(GLKView *)view {
    OSType fmt=CVPixelBufferGetPixelFormatType(frame);
    if (!self.textureCache || !self.yuvProgram || CVPixelBufferGetPlaneCount(frame)!=2 || (fmt!=kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange && fmt!=kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)) return NO;
    CVOpenGLESTextureRef y=NULL,c=NULL;
    CVReturn a=CVOpenGLESTextureCacheCreateTextureFromImage(kCFAllocatorDefault,self.textureCache,frame,NULL,GL_TEXTURE_2D,GL_LUMINANCE,(GLsizei)CVPixelBufferGetWidthOfPlane(frame,0),(GLsizei)CVPixelBufferGetHeightOfPlane(frame,0),GL_LUMINANCE,GL_UNSIGNED_BYTE,0,&y);
    CVReturn b=CVOpenGLESTextureCacheCreateTextureFromImage(kCFAllocatorDefault,self.textureCache,frame,NULL,GL_TEXTURE_2D,GL_LUMINANCE_ALPHA,(GLsizei)CVPixelBufferGetWidthOfPlane(frame,1),(GLsizei)CVPixelBufferGetHeightOfPlane(frame,1),GL_LUMINANCE_ALPHA,GL_UNSIGNED_BYTE,1,&c);
    BOOL ok= a==kCVReturnSuccess && b==kCVReturnSuccess && y && c;
    if(ok){
        glViewport(0,0,(GLsizei)view.drawableWidth,(GLsizei)view.drawableHeight);
        glDisable(GL_BLEND); glDisable(GL_DEPTH_TEST); glDisable(GL_SCISSOR_TEST); glDisable(GL_CULL_FACE);
        glUseProgram(self.yuvProgram);
        CVOpenGLESTextureRef tex[2]={y,c};
        for(int i=0;i<2;i++){glActiveTexture(GL_TEXTURE0+i);glBindTexture(GL_TEXTURE_2D,CVOpenGLESTextureGetName(tex[i]));glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_S,GL_CLAMP_TO_EDGE);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_T,GL_CLAMP_TO_EDGE);}
        glUniform1i(glGetUniformLocation(self.yuvProgram,"ytex"),0);glUniform1i(glGetUniformLocation(self.yuvProgram,"ctex"),1);
        CFTypeRef tag=CVBufferGetAttachment(frame,kCVImageBufferYCbCrMatrixKey,NULL);
        BOOL hd=tag ? CFEqual(tag,kCVImageBufferYCbCrMatrix_ITU_R_709_2) : CVPixelBufferGetHeight(frame)>=720;
        BOOL full=fmt==kCVPixelFormatType_420YpCbCr8BiPlanarFullRange;
        GLfloat ky=full?1:255.0/219.0, kc=full?1:255.0/224.0;
        GLfloat m[]={ky,ky,ky,0,(hd?-.187324:-.344136)*kc,(hd?1.8556:1.772)*kc,(hd?1.5748:1.402)*kc,(hd?-.468124:-.714136)*kc,0};
        glUniformMatrix3fv(glGetUniformLocation(self.yuvProgram,"matrix"),1,GL_FALSE,m);
        glUniform3f(glGetUniformLocation(self.yuvProgram,"offset"),full?0:16.0/255.0,128.0/255.0,128.0/255.0);
        GLfloat w=view.drawableWidth,h=view.drawableHeight,fw=CVPixelBufferGetWidth(frame),fh=CVPixelBufferGetHeight(frame),scale=MIN(w/fw,h/fh),x=fw*scale/w,z=fh*scale/h;
        GLfloat ll[2],lr[2],ur[2],ul[2]; CVOpenGLESTextureGetCleanTexCoords(y,ll,lr,ur,ul);
        GLfloat v[]={-x,-z,ll[0],ll[1],x,-z,lr[0],lr[1],-x,z,ul[0],ul[1],x,z,ur[0],ur[1]};
        glBindBuffer(GL_ARRAY_BUFFER,0);glEnableVertexAttribArray(0);glEnableVertexAttribArray(1);glVertexAttribPointer(0,2,GL_FLOAT,GL_FALSE,4*sizeof(GLfloat),v);glVertexAttribPointer(1,2,GL_FLOAT,GL_FALSE,4*sizeof(GLfloat),v+2);glDrawArrays(GL_TRIANGLE_STRIP,0,4);glDisableVertexAttribArray(0);glDisableVertexAttribArray(1);
        glFlush();
        glActiveTexture(GL_TEXTURE1);glBindTexture(GL_TEXTURE_2D,0);glActiveTexture(GL_TEXTURE0);glBindTexture(GL_TEXTURE_2D,0);
    } else { static BOOL logged=NO; if(!logged){PDLOGF(@"[GPU] Texture cache failed: %d %d; CoreImage fallback",(int)a,(int)b);logged=YES;} }
    if(y)CFRelease(y);if(c)CFRelease(c);CVOpenGLESTextureCacheFlush(self.textureCache,0);
    return ok;
}

- (void)glkView:(GLKView *)view drawInRect:(CGRect)rect {
    CVPixelBufferRef frame = NULL; double offerT = 0, completeT = 0;
    @synchronized(self) {
        frame = self.latest; offerT = latestOffer; completeT = latestComplete; drawPts = latestPts;
        self.latest = NULL;
    }
    glClearColor(0, 0, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    if (!frame) return;
    self.touchFrameSize=CGSizeMake(CVPixelBufferGetWidth(frame),CVPixelBufferGetHeight(frame));
    static NSInteger lastDW=0,lastDH=0;
    if(lastDW!=view.drawableWidth||lastDH!=view.drawableHeight){PDLOGF(@"[RESOLUTION] GPU drawable: %ldx%ld",(long)view.drawableWidth,(long)view.drawableHeight);lastDW=view.drawableWidth;lastDH=view.drawableHeight;}
    @autoreleasepool {
        double begin = CACurrentMediaTime();
        BOOL native = [self drawNV12:frame view:view];
        CIImage *image = native ? nil : [CIImage imageWithCVPixelBuffer:frame];
        CGRect src = image.extent;
        CGFloat w = view.drawableWidth, h = view.drawableHeight;
        if (native || (image && src.size.width > 0 && src.size.height > 0 && w > 0 && h > 0)) {
            if (!native) {
            CGFloat scale = MIN(w/src.size.width, h/src.size.height);
            CGRect dst = CGRectMake((w-src.size.width*scale)/2,
                (h-src.size.height*scale)/2, src.size.width*scale, src.size.height*scale);
            [self.gpuCI drawImage:image inRect:dst fromRect:src];
            }
            drewFrame=YES;self.status.hidden = YES;
            { double de = CACurrentMediaTime(); if (offerT > 0) { stAdd(ST_DRAW, (de-offerT)*1000); @synchronized(self) { double age=fmax(0,begin-offerT); residenceTotal+=age; residenceMax=fmax(residenceMax,age); } } if (completeT > 0) stAdd(ST_E2E, (de-completeT)*1000); }
            static unsigned count = 0;
            static double total = 0, start = 0;
            double now = CACurrentMediaTime();
            if (!start) start = begin;
            total += (now-begin)*1000;
            count++;
            if (now-start >= 2) {
                PDLOGF(@"[GPU] Draw FPS: %.1f | CPU draw: %.2f ms | Path: %@", count/(now-start), total/count, native ? @"NV12" : @"CoreImage");
                count=0; total=0; start=now;
            }
        }
    }
    CVPixelBufferRelease(frame);
}


- (BOOL)application:(UIApplication *)app
didFinishLaunchingWithOptions:(NSDictionary *)opts {

    self.touchFD=-1;
    PDTrace("UIKit initialization");
    self.window = [[UIWindow alloc]
        initWithFrame:[UIScreen mainScreen].bounds];

    UIViewController *vc = [UIViewController new];

    self.window.rootViewController = vc;
    vc.view.backgroundColor = [UIColor blackColor];

    self.screen = [[UIImageView alloc]
        initWithFrame:vc.view.bounds];

    self.screen.autoresizingMask =
        UIViewAutoresizingFlexibleWidth |
        UIViewAutoresizingFlexibleHeight;

    self.screen.contentMode =
        UIViewContentModeScaleAspectFit;

    [vc.view addSubview:self.screen];
    EAGLContext *gl = [[EAGLContext alloc] initWithAPI:kEAGLRenderingAPIOpenGLES2];
    if (gl) {
        self.gpu = [[GLKView alloc] initWithFrame:vc.view.bounds context:gl];
        self.gpu.autoresizingMask = self.screen.autoresizingMask;
        self.gpu.contentScaleFactor = [UIScreen mainScreen].scale;
        self.gpu.enableSetNeedsDisplay = NO;
        self.gpu.delegate = self;
        self.gpu.hidden = YES;
        [EAGLContext setCurrentContext:gl];
        self.gpuCI = [CIContext contextWithEAGLContext:gl options:nil];
        self.yuvProgram = PDProgram();
        CVOpenGLESTextureCacheRef cache = NULL;
        CVReturn cr = CVOpenGLESTextureCacheCreate(kCFAllocatorDefault, NULL, gl, NULL, &cache);
        self.textureCache = cache;
        PDLOGF(@"[GPU] Native shader=%u cache=%d", self.yuvProgram, (int)cr);
        [vc.view addSubview:self.gpu];
        gCurLayer=[CALayer layer];gCurLayer.hidden=YES;gCurLayer.actions=@{@"position":[NSNull null],@"bounds":[NSNull null],@"contents":[NSNull null],@"hidden":[NSNull null]};gCurLayer.zPosition=1000;[vc.view.layer addSublayer:gCurLayer];
        [self installTouchGestures];
        self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
        [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }


    

    self.status = [[UILabel alloc]
        initWithFrame:vc.view.bounds];

    self.status.autoresizingMask =
        self.screen.autoresizingMask;

    self.status.textColor = [UIColor whiteColor];
    self.status.textAlignment = NSTextAlignmentCenter;
    self.status.text = [NSString stringWithFormat:@"PersonalDisplay 0.9.1.1 - Waiting\nWi-Fi: %@:8766", wifiAddress()];
    self.status.numberOfLines = 2;

    [vc.view addSubview:self.status];
    [self installNavigation:vc.view];
    self.screen.userInteractionEnabled=YES;
    UITapGestureRecognizer *jpegTools=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(toggleToolsGesture:)];jpegTools.numberOfTouchesRequired=2;jpegTools.numberOfTapsRequired=2;[self.screen addGestureRecognizer:jpegTools];

    [self.window makeKeyAndVisible];
    PDTrace("Window visible");

    app.idleTimerDisabled = YES;

    

    [self startNetwork];

    return YES;
}



// ======================= v0.9.1 session lifecycle =======================
// Listener (pd_listener.h) accepts on 8766 and runs one thread per verified connection; newest wins (the previous session is cancelled
// and must stop within 2 s). Everything below runs on that per-connection thread = the "network thread" of the session.
static void pdSessTramp(void *user, PDSessInfo *s);

- (void)adoptTouchFD:(int)fd {   // main thread (dispatched by the aux listener)
    if (!self.sessionActive) { close(fd); return; }   // session ended while the aux connection was being verified
    [self closeTouch]; self.touchFD = fd; lastHb = 0;
    { PDAuxRx *rx = calloc(1, sizeof *rx); pthread_mutex_lock(&gCurLock); uint32_t g = gCurGen; pthread_mutex_unlock(&gCurLock);
      if (rx) { atomic_init(&rx->stop,0); atomic_init(&rx->eof,0); atomic_init(&rx->done,0); rx->fd = fd; rx->gen = g; pthread_t th; pthread_attr_t at; pthread_attr_init(&at); pthread_attr_setdetachstate(&at, PTHREAD_CREATE_DETACHED); pthread_attr_setstacksize(&at, 128 * 1024);
        if (pthread_create(&th, &at, pdAuxRxThread, rx) == 0) self.auxRx = rx; else { free(rx); PDLOGF(@"[CURSOR] cannot start aux receive thread; overlay unavailable"); } pthread_attr_destroy(&at); } }
    PDLOGF(@"[TOUCH] Channel ready");
}

- (void)startNetwork {
    gSyncDecode = [[NSUserDefaults standardUserDefaults] boolForKey:@"SyncDecode"];
    PDLOGF(@"[DEC] decode mode: %@ (async max in flight %d)", gSyncDecode ? @"SYNC (diagnostic override SyncDecode=YES)" : @"ASYNC (production)", PD_ASYNC_INFLIGHT);
    PDTrace("Starting listeners");
    if (pdlst_start(&gListener, 8766, pdSessTramp, (__bridge void *)self) != 0) {
        PDLOGF(@"[LISTEN] video listener failed on 8766: errno %d", errno);
        self.status.text = @"Listener failed";
    } else PDLOGF(@"[LISTEN] video listener on 8766 (newest-wins, handshake deadline %.1f s, backlog 8, max %d connections)", PDLST_HS_S, PDLST_MAX_CONN);
    pthread_attr_t at; pthread_attr_init(&at); pthread_attr_setdetachstate(&at, PTHREAD_CREATE_DETACHED);
    pthread_t t; if (pthread_create(&t, &at, pdAuxThread, (__bridge void *)self) != 0) PDLOGF(@"[AUX] could not start aux listener thread");
    pthread_attr_destroy(&at);
}

- (void)runSession:(PDSessInfo *)si {
    int fd = pdfd_get(&si->fd); volatile int *cancel = &si->fd.cancel;
    uint32_t peerIP = si->peerIP, token = 0; int udp = -1; const char *exitWhy = "unknown";
    char addr[INET_ADDRSTRLEN] = {0}; inet_ntop(AF_INET, &si->peer.sin_addr, addr, sizeof addr);
    pdl_set_ctx(si->gen, si->gen);
    PDLOGF(@"[CONNECT] session %u peer %s first=0x%08x | Wi-Fi IP: %@", si->gen, addr, si->first, wifiAddress());
    PDTrace("V3 receiver entered");
    if (!self.gpuCI) { PDLOGF(@"[GPU] Initialization failed"); return; }

    uint32_t port = 0;
    if (si->first == PD3_UDP_MAGIC && si->haveToken) {
        token = si->token; udp = socket(AF_INET, SOCK_DGRAM, 0);
        if (udp < 0) { PDLOGF(@"[UDP] socket failed: errno %d", errno); return; }
        struct sockaddr_in ua; memset(&ua, 0, sizeof ua); ua.sin_family = AF_INET; ua.sin_addr.s_addr = htonl(INADDR_ANY);
        int buf = 1024 * 1024; setsockopt(udp, SOL_SOCKET, SO_RCVBUF, &buf, sizeof buf); socklen_t al = sizeof ua;
        if (bind(udp, (struct sockaddr *)&ua, sizeof ua) || getsockname(udp, (struct sockaddr *)&ua, &al)) { PDLOGF(@"[UDP] bind failed: errno %d", errno); close(udp); return; }
        port = ntohs(ua.sin_port); pdn_set_nonblock(udp);
    } else if (si->first != PD3_TCP_MAGIC) {
        if (si->first == 0x50445437u) PDLOGF(@"[CONNECT] v0.9.0 touch-handshake host detected: not supported by the 0.9.1 iPad (touch needs a 0.9.1 host); video-only hosts still work");
        else PDLOGF(@"[CONNECT] unrecognised first word 0x%08x; closing (update host and iPad to the same version)", si->first);
        dispatch_async(dispatch_get_main_queue(), ^{ self.status.text = @"Protocol mismatch: update the Mac host to 0.9.1"; });
        return;
    }
    uint8_t acc[8]; pd_p32(acc, PD3_ACCEPT); pd_p32(acc + 4, port);
    PDNStat aw = pdn_write_full(fd, acc, sizeof acc, pdn_now() + 2.0, cancel);
    if (aw.r != PDN_OK) { PDLOGF(@"[CONNECT] ACCEPT write failed: %s", pdn_str(aw.r)); if (udp >= 0) close(udp); return; }
    if (udp >= 0) PDLOGF(@"[UDP] Listening port %u", port);

    dispatch_queue_t decQ = dispatch_queue_create("personaldisplay.decode", DISPATCH_QUEUE_SERIAL);
    dispatch_set_target_queue(decQ, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_HIGH, 0));
    PDRx rx; memset(&rx, 0, sizeof rx);
    rx.app = self; rx.decQ = decQ; rx.fd = fd; rx.udp = udp; rx.token = token; rx.peer = peerIP; rx.echoSeq = 0xFFFFFFFFu; rx.si = si; rx.cancel = cancel;
    pthread_mutex_init(&rx.m, NULL); pthread_mutex_init(&rx.dec.dm, NULL); atomic_init(&rx.dec.rebuild, 0); pdrr_init(&rx.rr); atomic_init(&rx.dec.needKey, true); atomic_init(&rx.keyConfirm, 0);
    double t0 = CACurrentMediaTime(); rx.tRepLast = rx.tLogLast = rx.lastRx = rx.tStart = t0;
    rxNeedKey(&rx, 0, 3);   // ask for a key frame at session start in case the host's first one never shows up (bounded retries, see pd_recover.h)
    PDReasmCB cb = { rxFrameCB, rxNack, rxLost };
    pdr_init(&rx.reasm, cb, &rx, 12u * 1024u * 1024u); rx.reasm.canDeliver=rxCanDeliver;
    if (udp >= 0) { int sz = 0; socklen_t l = sizeof sz; getsockopt(udp, SOL_SOCKET, SO_RCVBUF, &sz, &l); PDLOGF(@"[NET-RX] UDP receive buffer=%d bytes", sz); }
    pthread_mutex_lock(&stLock); for (int i = 0; i < ST_N; i++) { pdh_clear(&stRep[i]); pdh_clear(&stLog[i]); } memset(&ctrRep, 0, sizeof ctrRep); memset(&ctrLog, 0, sizeof ctrLog); memset(&ctrCum, 0, sizeof ctrCum); pthread_mutex_unlock(&stLock);
    dispatch_sync(dispatch_get_main_queue(), ^{ [self resetGPU:YES]; });

    uint8_t *tbuf = NULL;   // TCP control/video message parser state (video frames in TCP mode need the large-body path)
    uint8_t th[16]; size_t thGot = 0; size_t tNeed = 0, tGot = 0; uint32_t tType = 0, tSeq = 0, tLen = 0; int tStage = 0; // 0 hdr, 1 body
    uint8_t dg[PD_VHDR + PD_CHUNK + 16];
    BOOL running = YES;
    while (running) {
        if (PD_LOAD(cancel)) { exitWhy = "superseded by a newer connection / shutdown"; break; }
        double now = CACurrentMediaTime();
        double wait = udp >= 0 ? pdr_wait(&rx.reasm) : 0.05;
        double toReport = rx.tRepLast + 0.25 - now; if (toReport < wait) wait = toReport;
        if (pdrr_active(&rx.rr)) { double ti = rx.rr.nextSend - pdn_now(); if (ti < wait) wait = ti; }
        if (wait < 0) wait = 0; if (wait > 0.1) wait = 0.1;   // never sleep long: cancel and watchdogs stay responsive
        pthread_mutex_lock(&rx.m); BOOL room = rx.queued < PD_DECQ; pthread_mutex_unlock(&rx.m);
        struct pollfd p[2]; int nf = 0, ui = -1;
        if (udp >= 0) { ui = nf; p[nf++] = (struct pollfd){ .fd = udp, .events = POLLIN }; }
        int ti = nf; p[nf++] = (struct pollfd){ .fd = fd, .events = (udp >= 0 || room) ? POLLIN : 0 };  // TCP video backpressure: stop reading while the decoder is full
        int pr = poll(p, nf, (int)ceil(wait * 1000));
        if (pr < 0 && errno != EINTR) { exitWhy = "poll error"; break; }
        now = CACurrentMediaTime();

        if (ui >= 0 && (p[ui].revents & POLLIN)) {
            for (int i = 0; i < 128; i++) {
                struct sockaddr_in from; socklen_t fl = sizeof from;
                ssize_t n = recvfrom(udp, dg, sizeof dg, MSG_DONTWAIT, (struct sockaddr *)&from, &fl);
                if (n < 0) { if (errno == EINTR) { i--; continue; } break; }
                PDVHdr h;
                if (from.sin_addr.s_addr != peerIP || !pd_unpack_vhdr(dg, (size_t)n, &h) || h.token != token) continue;
                if (!rx.haveHost) { rx.host = from; rx.haveHost = 1; }
                now = CACurrentMediaTime(); rx.lastRx = now; CTR(rxBytes, (uint64_t)n);
                pdr_packet(&rx.reasm, now, &h, dg + PD_VHDR, (uint32_t)n - PD_VHDR);
            }
        }
        if (p[ti].revents & (POLLIN | POLLHUP | POLLERR)) {
            for (int guard = 0; guard < 64; guard++) {
                if (tStage == 0) {
                    ssize_t n = recv(fd, th + thGot, 16 - thGot, MSG_DONTWAIT);
                    if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) break;
                    if (n < 0 && errno == EINTR) continue;
                    if (n <= 0) { running = NO; exitWhy = n == 0 ? "host closed control connection" : "control read error"; break; }
                    thGot += (size_t)n; if (thGot < 16) continue;
                    tType = pd_g32(th); tLen = pd_g32(th + 4); tSeq = pd_g32(th + 8); thGot = 0;
                    if (tLen > PD_TCP_MAX_MSG || (tType == PD_C_FRAME && (tLen < 9 || udp >= 0))) { PDLOGF(@"[TRANSPORT] bad control message type=%u len=%u", tType, tLen); running = NO; exitWhy = "malformed control message"; break; }
                    rx.lastRx = now;
                    if (tType == PD_C_BYE) { running = NO; exitWhy = "host sent BYE"; break; }
                    if (tLen) { tbuf = malloc(tLen); if (!tbuf) { running = NO; exitWhy = "out of memory"; break; } tNeed = tLen; tGot = 0; tStage = 1; }
                } else {
                    ssize_t n = recv(fd, tbuf + tGot, tNeed - tGot, MSG_DONTWAIT);
                    if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) break;
                    if (n < 0 && errno == EINTR) continue;
                    if (n <= 0) { running = NO; exitWhy = "control read error"; break; }
                    tGot += (size_t)n; CTR(rxBytes, (uint64_t)n); if (tGot < tNeed) continue;
                    tStage = 0;
                    if (tType == PD_C_FRAME) {
                        uint64_t pts = ((uint64_t)pd_g32(tbuf) << 32) | pd_g32(tbuf + 4);
                        uint32_t flen = tLen - 8; uint8_t *data = tbuf; memmove(data, tbuf + 8, flen); tbuf = NULL;
                        PDFrame f = { tSeq, flen, 0, 0, 0, pts, (uint8_t)(flen && (data[0] & PD_F_KEY)), data, now, now };
                        rxDeliver(&rx, &f);
                        pthread_mutex_lock(&rx.m); room = rx.queued < PD_DECQ; pthread_mutex_unlock(&rx.m);
                        if (!room) break;
                    } else if (tType == PD_C_HELLO) { rxHello(&rx, tbuf, tLen); free(tbuf); tbuf = NULL; }
                    else { free(tbuf); tbuf = NULL; }   // PING etc.
                }
            }
        }
        now = CACurrentMediaTime();
        if (udp >= 0) pdr_service(&rx.reasm, now);

        pthread_mutex_lock(&rx.m); int df = rx.decFail; uint32_t fs = rx.failSeq; rx.decFail = 0; pthread_mutex_unlock(&rx.m);
        if (df) { if (udp >= 0) pdr_resync(&rx.reasm, fs); else { CTR(lost, 1); rxNeedKey(&rx, fs, 2); } }   // UDP: resync -> rxLost(EXTERNAL) -> reason 2
        // starvation: delta frames keep arriving but reassembly has no key frame to anchor them -> make sure a recovery episode is open
        if (udp >= 0 && rx.reasm.depDrop != rx.depSeen) { rx.depSeen = rx.reasm.depDrop; if (!rx.reasm.synced && !pdrr_active(&rx.rr)) rxNeedKey(&rx, rx.reasm.next, 4); }
        if (atomic_exchange(&rx.keyConfirm, 0)) {
            if (pdrr_active(&rx.rr)) { pdrr_confirm(&rx.rr, pdn_now()); PDLOGF(@"[RECOVERY-RX] confirmed: key frame decoded after %.0f ms (attempts %u, epoch %u)", rx.rr.lastRecoveryS * 1000, rx.rr.attempt, rx.rr.epoch); }
        }
        {   double rtt = rx.reasm.rtt > 0 ? rx.reasm.rtt : 0.020; PDRRAction act = pdrr_poll(&rx.rr, pdn_now(), rtt);
            if (act.failed) { PDLOGF(@"[RECOVERY-RX] FAILED: no key frame after %d requests; rebuilding the session", PDRR_MAX_ATTEMPTS); running = NO; exitWhy = "key-frame recovery failed"; }
            else if (act.send) {
                if (rx.caps & PD_CAP_IDR2) { uint8_t b[16]; pd_p32(b, act.seq); pd_p32(b + 4, rx.idrReason); pd_p32(b + 8, act.epoch); pd_p32(b + 12, act.attempt); fbSend(&rx, PD_C_IDR, b, 16); }
                else { uint8_t b[8]; pd_p32(b, act.seq); pd_p32(b + 4, 1); fbSend(&rx, PD_C_IDR, b, 8); }   // legacy host (no HELLO): v0.9.0 payload
                if (act.attempt > 1) PDLOGF(@"[RECOVERY-RX] IDR request attempt %u (reason %u, epoch %u, rtt %.1f ms)", act.attempt, rx.idrReason, act.epoch, rtt * 1000);
            }
        }
        {   // decoder watchdog: frames in flight but no callback for PD_WD_LIMIT_S => missing callbacks (VT stalled/lost them)
            int trip = 0; pthread_mutex_lock(&rx.dec.dm); if (rx.dec.da && now - rx.dec.lastWd > 2.0 && pdda_watchdog(rx.dec.da, pdn_now(), PD_WD_LIMIT_S)) trip = 1; pthread_mutex_unlock(&rx.dec.dm);
            if (trip) {
                rx.dec.lastWd = now; rx.dec.wdTrips++; atomic_store(&rx.dec.needKey, true); atomic_store(&rx.dec.rebuild, 1); decFail(&rx, rx.echoSeq);
                PDLOGF(@"[DEC-WD] no decoder callback for %.0f ms with frames in flight: rebuilding VT session (trip %u)", PD_WD_LIMIT_S * 1000, rx.dec.wdTrips);
                if (rx.dec.wdTrips >= PD_WD_FALLBACK && !rx.dec.forceSync) { rx.dec.forceSync = 1; PDLOGF(@"[DEC-WD] %d watchdog trips: falling back to SYNCHRONOUS decode for the rest of this session", PD_WD_FALLBACK); }
            }
        }
        if (now - rx.tRepLast >= 0.25) rxReport(&rx, now);
        if (now - rx.tLogLast >= 2.0) rxLog(&rx, now);
        if (now - rx.lastRx > 5.0) { PDLOGF(@"[TRANSPORT] no data from host for 5 s"); running = NO; exitWhy = "no data from host for 5 s"; }
    }
    // ---- teardown (order matters: stop producers, drain the decode queue, then free what the queue referenced)
    free(tbuf);
    uint8_t bye[16] = {0}; pd_p32(bye, PD_C_BYE); (void)pdn_write_full(fd, bye, 16, pdn_now() + 0.2, NULL);   // best effort; NULL cancel so a cancelled session still says goodbye
    pthread_mutex_lock(&rx.m); rx.epoch++; pthread_mutex_unlock(&rx.m);
    dispatch_sync(decQ, ^{});          // drains every queued block (all stale) before rx goes out of scope
    decDestroy(&rx.dec);
    pthread_mutex_lock(&gSessLock); gAuxTokenValid = 0; pthread_mutex_unlock(&gSessLock);
    {   pthread_mutex_lock(&stLock); PDCtr c = ctrCum; pthread_mutex_unlock(&stLock); PDRecvRec *rr = &rx.rr; double dur = CACurrentMediaTime() - rx.tStart;
        PDLOGF(@"[SESSION-SUMMARY] id=%u exit=\"%s\" duration=%.1fs transport=%s | completed=%llu lost=%llu presented=%llu decodeErr=%llu overflow=%llu stalls=%llu vsyncMissed=%llu | recovery episodes=%llu requests=%llu confirmed=%llu failed=%llu maxMs=%.0f | caps=0x%x | rss peak %.1f MiB",
            si->gen, exitWhy, dur, udp >= 0 ? "UDP" : "TCP", (unsigned long long)c.frames, (unsigned long long)c.lost, (unsigned long long)c.presented, (unsigned long long)c.decErr, (unsigned long long)c.overflow,
            (unsigned long long)c.stall, (unsigned long long)c.vsyncMissed, (unsigned long long)rr->episodes, (unsigned long long)rr->requests, (unsigned long long)rr->confirmed, (unsigned long long)rr->failed, rr->maxRecoveryS * 1000, rx.caps, rx.rssPeak / 1048576.0); }
    pdr_free_all(&rx.reasm);
    pthread_mutex_destroy(&rx.dec.dm); pthread_mutex_destroy(&rx.m);
    if (udp >= 0) close(udp);
    // UI reset happens before pdg_end (listener gate), so a successor session never overlaps this teardown.
    dispatch_sync(dispatch_get_main_queue(), ^{
        [self closeTouch];
        [self resetGPU:NO];
        self.status.hidden = NO;
        self.status.text = [NSString stringWithFormat:@"Reconnecting / waiting\nWi-Fi: %@:8766", wifiAddress()];
    });
}

@end

static void pdSessTramp(void *user, PDSessInfo *s) { @autoreleasepool { [(__bridge App *)user runSession:s]; } }

int main(int argc, char **argv) {
    @autoreleasepool {
        if (pdl_open(PD_LOG_DIR, 4, 512 * 1024) != 0) NSLog(@"[LOG] persistent log unavailable (%s); syslog only", PD_LOG_DIR);
        pdl_printf("[BOOT] PersonalDisplay iPad receiver %s starting", PD_VERSION);
        PDTrace("Process main entered");
        return UIApplicationMain(
            argc, argv, nil,
            NSStringFromClass([App class])
        );
    }
}
