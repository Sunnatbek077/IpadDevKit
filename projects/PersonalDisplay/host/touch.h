// PersonalDisplay 0.9.1: session-token-bound input channel (aux v2), independent of video startup.
//
// v0.9.0 negotiated touch on the SAME control socket BEFORE the video handshake, so a touch/aux failure failed the whole session.
// v0.9.1: video starts first; this manager then connects to the iPad's persistent aux listener (TCP 8767) using the 16-byte session
// token delivered in HELLO, and reconnects on its own (capped, jittered backoff) for as long as the video generation lives. A touch
// outage never tears down video, and a video generation change always tears down touch (token changes).
// Legacy (v0.9.0) iPads do not answer HELLO: touch is then reported as unavailable instead of silently failing.
// UNTESTED ON DEVICE: Objective-C/CoreGraphics code; could not be compiled in the authoring environment.
#import <ApplicationServices/ApplicationServices.h>
#define PD_TOUCH_EVENT 0x50444937u
#define PD_TOUCH_PORT 8767
#define PD_TOUCH_SILENCE_S 4.0       // iPad sends heartbeats (type 11) every 1 s; this long without ANY packet = dead channel
static volatile int touchSock=-1;
static dispatch_queue_t touchQueue, dockQueue;
static atomic_uint_fast64_t touchEventsTotal, touchChannelUp, touchChannelDown, dockOK, dockFail;

static BOOL touchMouseButtonsDown=NO;
static void touchMouse(CGEventType type,CGPoint point,CGMouseButton button,int clicks){
    CGEventSourceRef source=CGEventSourceCreate(kCGEventSourceStateHIDSystemState);
    CGEventRef e=CGEventCreateMouseEvent(source,type,point,button);if(source)CFRelease(source);if(!e)return;
    if(clicks)CGEventSetIntegerValueField(e,kCGMouseEventClickState,clicks);
    CGEventPost(kCGHIDEventTap,e);CFRelease(e);
}
static void touchKey(CGKeyCode key, CGEventFlags flags, UniChar *chars, NSUInteger count){
    for(int i=0;i<2;i++){CGEventRef e=CGEventCreateKeyboardEvent(NULL,key,i==0);if(!e)continue;CGEventSetFlags(e,flags);if(count)CGEventKeyboardSetUnicodeString(e,count,chars);CGEventPost(kCGHIDEventTap,e);CFRelease(e);}
}
// Is a Dock window (window layer 20 = kCGDockWindowLevel) on screen inside this display? Heuristic outcome check; the Dock's
// window geometry when auto-hidden is not documented, so a NO is "not observed", not proof of failure.
static BOOL touchDockVisible(CGRect display){
    CFArrayRef list=CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly,kCGNullWindowID); if(!list)return NO;
    BOOL seen=NO;
    for(CFIndex i=0;i<CFArrayGetCount(list)&&!seen;i++){
        NSDictionary *w=(__bridge NSDictionary *)CFArrayGetValueAtIndex(list,i);
        if(![w[(NSString *)kCGWindowOwnerName] isEqualToString:@"Dock"])continue;
        if([w[(NSString *)kCGWindowLayer] intValue]!=20)continue;
        CGRect r; if(!CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(NSString *)kCGWindowBounds],&r))continue;
        CGRect hit=CGRectIntersection(r,display);
        if(!CGRectIsNull(hit)&&hit.size.width>=24&&hit.size.height>=24&&[w[(NSString *)kCGWindowAlpha] doubleValue]>0.5)seen=YES;
    }
    CFRelease(list); return seen;
}
// Best effort: macOS owns Dock placement. Runs on its own queue so input keeps flowing; logs the OBSERVED outcome.
static void touchDock(CGDirectDisplayID did, CGRect b){
    if(!dockQueue)dockQueue=dispatch_queue_create("personaldisplay.dock",DISPATCH_QUEUE_SERIAL);
    dispatch_async(dockQueue,^{
        NSString *orientation=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("orientation"),CFSTR("com.apple.dock")));
        BOOL autohide=CFPreferencesGetAppBooleanValue(CFSTR("autohide"),CFSTR("com.apple.dock"),NULL);
        if(touchDockVisible(b)){atomic_fetch_add(&dockOK,1);fprintf(stderr,"[TOUCH] Dock already visible on display %u (autohide=%d)\n",did,(int)autohide);return;}
        CGPoint edge=CGPointMake(CGRectGetMidX(b),CGRectGetMaxY(b)-1), inside=CGPointMake(edge.x,edge.y-12);
        if([orientation isEqualToString:@"left"]){edge=CGPointMake(CGRectGetMinX(b),CGRectGetMidY(b));inside=CGPointMake(edge.x+12,edge.y);}
        else if([orientation isEqualToString:@"right"]){edge=CGPointMake(CGRectGetMaxX(b)-1,CGRectGetMidY(b));inside=CGPointMake(edge.x-12,edge.y);}
        touchMouse(kCGEventMouseMoved,inside,kCGMouseButtonLeft,0);
        BOOL ok=NO; int tries=0;
        for(;tries<8&&!stopping&&!atomic_load(&closing)&&!ok;tries++){
            touchMouse(kCGEventMouseMoved,edge,kCGMouseButtonLeft,0); usleep(90000);
            touchMouse(kCGEventMouseMoved,inside,kCGMouseButtonLeft,0); usleep(30000);
            touchMouse(kCGEventMouseMoved,edge,kCGMouseButtonLeft,0); usleep(180000);   // let the reveal animation start
            ok=touchDockVisible(b);
        }
        if(ok)atomic_fetch_add(&dockOK,1);else atomic_fetch_add(&dockFail,1);
        fprintf(stderr,"[TOUCH] Dock edge activation display=%u orientation=%s autohide=%d -> %s after %d attempts\n",did,orientation?orientation.UTF8String:"bottom",(int)autohide,ok?"Dock observed on screen":"Dock NOT observed (may still have appeared; heuristic)",tries);
    });
}
// Mouse state reset on ANY channel end so a dropped connection can never leave a button held.
static void touchReleaseAll(CGPoint last){
    if(touchMouseButtonsDown){touchMouse(kCGEventLeftMouseUp,last,kCGMouseButtonLeft,1);touchMouseButtonsDown=NO;}
}
// ---- cursor engine glue (host) --------------------------------------------------------------------------------------------
// Pointer position/visibility/shape -> PDA8 messages on the aux socket. The cursor thread is the ONLY writer of host->iPad data.
// Double-cursor protocol and state machine live in pd_curhost.h (portable, unit-tested). UNTESTED ON DEVICE (Objective-C).
#import <AppKit/AppKit.h>
#include "pd_curhost.h"
static _Atomic int curCapW, curCapH;             // captured frame size in pixels (set by runGeneration); cursor bitmaps are rendered in FRAME pixels
static _Atomic uint32_t touchAck;                 // valid non-heartbeat touch packets fully processed on the current aux connection
static _Atomic int curGeomDirty;                  // set by the display reconfiguration callback
static _Atomic uint32_t curEpochCounter;
static atomic_uint_fast64_t curMsgPos, curMsgShape, curShapeFail, curBakeToggles;
static BOOL (^pdBake)(BOOL on);                   // set by runGeneration: toggles SCK showsCursor; returns YES when applied
static _Atomic int curOverlayOn;
static BOOL curWrite(int fd,const uint8_t *m,size_t n){
    PDNStat w=pdn_write_full(fd,m,n,pdn_now()+0.5,&connCancel);return w.r==PDN_OK;
}
// Current system cursor -> premultiplied RGBA, <=64 px. NO when AppKit cannot provide it (caller uses the iPad's built-in arrow).
static BOOL curCapture(double framePxPerPoint,uint8_t *rgba,uint32_t *w,uint32_t *h,uint32_t *hx,uint32_t *hy){
    @autoreleasepool{
        NSCursor *c=[NSCursor currentSystemCursor]; if(!c)return NO;
        NSImage *img=c.image; if(!img||img.size.width<1||img.size.height<1)return NO;
        NSPoint hs=c.hotSpot; uint32_t W,H,X,Y; pdch_shape_dims(img.size.width,img.size.height,hs.x,hs.y,framePxPerPoint,&W,&H,&X,&Y);
        CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();
        memset(rgba,0,(size_t)W*H*4);
        CGContextRef cx=CGBitmapContextCreate(rgba,W,H,8,W*4,cs,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);CGColorSpaceRelease(cs);
        if(!cx)return NO;
        CGRect r=CGRectMake(0,0,W,H);CGImageRef ci=[img CGImageForProposedRect:&r context:nil hints:nil];
        if(!ci){CGContextRelease(cx);return NO;}
        CGContextDrawImage(cx,CGRectMake(0,0,W,H),ci);CGContextRelease(cx);
        *w=W;*h=H;*hx=X;*hy=Y;return YES;
    }
}
static BOOL curVisible(void){
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    return CGCursorIsVisible()?YES:NO;
#pragma clang diagnostic pop
}
// Runs until *stop or write failure. On exit the baked cursor is restored (aux down => the host cursor is visible in the video again).
static void touchCursorLoop(CGDirectDisplayID did,int fd,_Atomic int *stop){
    BOOL (^bake)(BOOL)=pdBake;   // local copy: the global is cleared when the stream stops
    PDCurHost h; pdch_init(&h,atomic_fetch_add(&curEpochCounter,1)+1u);
    static uint8_t m[PDCH_MSG_MAX]; static uint8_t px[PD_AX_CURMAX_PX*PD_AX_CURMAX_PX*4];
    BOOL overlayWanted=(atomic_load(&peerCaps)&PD_CAP_CURSOR)!=0;
    CGRect lastB=CGRectNull; double lastShape=0; int shapeTried=0;
    fprintf(stderr,"[CURSOR] engine start epoch %u overlay=%s (iPad %s overlay cursor)\n",h.epoch,overlayWanted?"requested":"off",overlayWanted?"supports":"does not support");
    while(!atomic_load(stop)&&!atomic_load(&closing)&&!atomic_load(&failed)&&!stopping){
        double now=monotonicSeconds();
        CGRect b=CGDisplayBounds(did); BOOL geom=atomic_exchange(&curGeomDirty,0)||(!CGRectIsNull(lastB)&&!CGRectEqualToRect(b,lastB));
        if(geom&&!CGRectIsEmpty(b)){
            int a=pdch_geometry_change(&h);
            if(a==PDCH_A_BAKE_ON&&bake){bake(YES);atomic_fetch_add(&curBakeToggles,1);atomic_store(&curOverlayOn,0);}
            fprintf(stderr,"[CURSOR] geometry/display change -> epoch %u; overlay re-arming\n",h.epoch);
            lastShape=0;
        }
        lastB=b;
        if(!CGRectIsEmpty(b)&&CGDisplayIsActive(did)){
            CGEventRef e=CGEventCreate(NULL);
            if(e){
                CGPoint p=CGEventGetLocation(e);CFRelease(e);
                size_t n=pdch_pos(&h,now,p.x,p.y,b.origin.x,b.origin.y,b.size.width,b.size.height,curVisible(),atomic_load(&touchAck),m);
                if(n){if(!curWrite(fd,m,n))break;atomic_fetch_add(&curMsgPos,1);}
            }
        }
        if(overlayWanted&&now-lastShape>=0.1){
            lastShape=now;uint32_t w=0,ht=0,hx=0,hy=0;
            double fpp=(b.size.width>0&&atomic_load(&curCapW)>0)?atomic_load(&curCapW)/b.size.width:1.0;
            BOOL ok=curCapture(fpp,px,&w,&ht,&hx,&hy);
            size_t n=ok?pdch_shape(&h,px,w,ht,hx,hy,m):(pdch_shape(&h,NULL,0,0,0,0,m),0);
            if(!ok&&!shapeTried){atomic_fetch_add(&curShapeFail,1);fprintf(stderr,"[CURSOR] system cursor image unavailable: iPad built-in arrow fallback (shape fidelity reduced)\n");}
            shapeTried=1;
            if(n){if(!curWrite(fd,m,n))break;atomic_fetch_add(&curMsgShape,1);}
            // arm once a position and a shape (or the declared fallback) have been written; then drop the baked cursor
            if(h.overlay==PDCH_OFF&&h.havePos&&(h.lshape||h.fallbackArrow)){
                size_t a=pdch_arm(&h,m);
                if(a){
                    if(!curWrite(fd,m,a))break;
                    BOOL off=bake?bake(NO):NO;
                    if(off){atomic_fetch_add(&curBakeToggles,1);size_t f=pdch_baked_off(&h,m);if(f&&!curWrite(fd,m,f))break;atomic_store(&curOverlayOn,1);fprintf(stderr,"[CURSOR] overlay ON: baked cursor removed from capture (single cursor)\n");}
                    else{h.overlay=PDCH_OFF;fprintf(stderr,"[CURSOR] could not disable baked cursor; staying on baked cursor (no double cursor)\n");lastShape=now+5;}
                }
            }
        }
        usleep(4000);       // ~250 Hz sampling; sends are limited to 60 Hz and only on change
    }
    if(pdch_aux_down(&h)==PDCH_A_BAKE_ON&&bake){bake(YES);atomic_fetch_add(&curBakeToggles,1);}
    atomic_store(&curOverlayOn,0);
    fprintf(stderr,"[CURSOR] engine stop (pos %llu shape %llu state %llu suppressed %llu epochs %llu)\n",(unsigned long long)h.posSent,(unsigned long long)h.shapeSent,(unsigned long long)h.stateSent,(unsigned long long)h.suppressed,(unsigned long long)h.epochs);
}
// One connected aux channel. Returns when it ends for any reason (EOF, silence, invalid data, video generation ending).
static void touchReceive(CGDirectDisplayID did,int fd){
    BOOL down=NO;CGPoint last=CGPointZero;uint32_t packet[6];size_t got=0;unsigned events=0;
    double lastLog=monotonicSeconds(),lastClick=0,lastRx=lastLog;CGPoint lastClickPoint=CGPointZero;int clickState=0;
    const char *why="generation ended";
    while(!atomic_load(&closing)&&!atomic_load(&failed)&&!stopping){
        struct pollfd p={.fd=fd,.events=POLLIN};int n=poll(&p,1,100);
        double t0=monotonicSeconds();
        if(n<0&&errno==EINTR)continue;if(n<0){why="poll error";break;}
        if(!n){ if(t0-lastRx>PD_TOUCH_SILENCE_S){why="no heartbeat (silent peer)";break;} continue; }
        ssize_t r=recv(fd,(uint8_t*)packet+got,sizeof(packet)-got,MSG_DONTWAIT);
        if(r<0&&(errno==EINTR||errno==EAGAIN||errno==EWOULDBLOCK))continue;if(r==0){why="closed by iPad";break;}if(r<0){why="recv error";break;}
        lastRx=t0;
        got+=(size_t)r;if(got<sizeof(packet))continue;got=0;
        uint32_t type=ntohl(packet[1]),x=ntohl(packet[2]),y=ntohl(packet[3]);
        int32_t dx=(int32_t)ntohl(packet[4]),dy=(int32_t)ntohl(packet[5]);
        if(ntohl(packet[0])!=PD_TOUCH_EVENT||type<1||type>PD_TOUCH_HEARTBEAT||x>1000000||y>1000000||dx < -4096||dx>4096||dy < -4096||dy>4096){why="invalid event";fprintf(stderr,"[TOUCH] Invalid event (type %u); channel dropped\n",type);break;}
        if(type==PD_TOUCH_HEARTBEAT)continue;
        atomic_fetch_add(&touchAck,1);   // counted after validation; reported in CURPOS.ackTouch (iPad prediction reconciliation)
        if(!CGDisplayIsActive(did)){why="display inactive";break;}
        CGRect b=CGDisplayBounds(did);if(CGRectIsEmpty(b)){why="display bounds empty";break;}
        if(type>=8){
            if(type==8 && x<=65535 && y<=65535){UniChar chars[2]={(UniChar)x,(UniChar)y};touchKey(0,0,chars,y?2:1);}
            else if(type==9 && x<=127 && y<=15){CGEventFlags f=0;if(y&1)f|=kCGEventFlagMaskCommand;if(y&2)f|=kCGEventFlagMaskAlternate;if(y&4)f|=kCGEventFlagMaskControl;if(y&8)f|=kCGEventFlagMaskShift;touchKey((CGKeyCode)x,f,NULL,0);}
            else if(type==10){CGPoint c=CGPointMake(CGRectGetMidX(b),CGRectGetMidY(b));touchMouse(kCGEventMouseMoved,c,kCGMouseButtonLeft,0);if(x==1)touchKey(49,kCGEventFlagMaskCommand,NULL,0);else if(x==2)touchDock(did,b);else if(x==3)touchKey(126,kCGEventFlagMaskControl,NULL,0);else if(x==4)touchKey(123,kCGEventFlagMaskControl,NULL,0);else if(x==5)touchKey(124,kCGEventFlagMaskControl,NULL,0);}
            continue;
        }
        CGPoint pt=CGPointMake(b.origin.x+fmin(b.size.width-1,b.size.width*x/1000000.0),b.origin.y+fmin(b.size.height-1,b.size.height*y/1000000.0));
        if(type==1){if(down){touchMouse(kCGEventLeftMouseUp,last,kCGMouseButtonLeft,1);down=NO;touchMouseButtonsDown=NO;}touchMouse(kCGEventMouseMoved,pt,kCGMouseButtonLeft,0);
            double t=monotonicSeconds();
            int clicks=1;
            if(dx!=2 && lastClick>0 && t-lastClick<=[NSEvent doubleClickInterval] && hypot(pt.x-lastClickPoint.x,pt.y-lastClickPoint.y)<=6)clicks=MIN(3,clickState+1);
            int first=dx==2?1:clicks,final=dx==2?2:clicks;
            for(int c=first;c<=final;c++){
                touchMouse(kCGEventLeftMouseDown,pt,kCGMouseButtonLeft,c);
                usleep(12000);
                touchMouse(kCGEventLeftMouseUp,pt,kCGMouseButtonLeft,c);
                if(c<final)usleep(40000);
            }
            lastClick=monotonicSeconds();lastClickPoint=pt;clickState=final;
            fprintf(stderr,"[TOUCH-CLICK] count=%d x=%.1f y=%.1f trusted=%d\n",final,pt.x,pt.y,AXIsProcessTrusted());}
        else if(type==2){lastClick=0;clickState=0;if(down){touchMouse(kCGEventLeftMouseUp,last,kCGMouseButtonLeft,1);down=NO;touchMouseButtonsDown=NO;}touchMouse(kCGEventRightMouseDown,pt,kCGMouseButtonRight,1);touchMouse(kCGEventRightMouseUp,pt,kCGMouseButtonRight,1);}
        else if(type==3){lastClick=0;clickState=0;if(!down){touchMouse(kCGEventLeftMouseDown,pt,kCGMouseButtonLeft,1);down=YES;touchMouseButtonsDown=YES;}}
        else if(type==4){if(down)touchMouse(kCGEventLeftMouseDragged,pt,kCGMouseButtonLeft,1);}
        else if(type==5){if(down){touchMouse(kCGEventLeftMouseUp,pt,kCGMouseButtonLeft,1);down=NO;touchMouseButtonsDown=NO;}}
        else if(type==6){CGEventRef e=CGEventCreateScrollWheelEvent(NULL,kCGScrollEventUnitPixel,2,dy,dx);if(e){CGEventSetLocation(e,pt);CGEventPost(kCGHIDEventTap,e);CFRelease(e);}}
        else if(type==7&&!down)touchMouse(kCGEventMouseMoved,pt,kCGMouseButtonLeft,0);
        last=pt;events++;atomic_fetch_add(&touchEventsTotal,1);
        double now=monotonicSeconds();if(now-lastLog>=2){fprintf(stderr,"[TOUCH] Events: %u | display %u | drag %s\n",events,did,down?"yes":"no");lastLog=now;events=0;}
    }
    touchReleaseAll(last);
    fprintf(stderr,"[TOUCH] Channel closed (%s); mouse buttons released\n",why);
}
// Connect + token handshake with hard deadlines. Returns a connected non-blocking fd or -1.
static int touchConnect(struct sockaddr_in addr,const uint8_t *token){
    addr.sin_port=htons(PD_TOUCH_PORT);
    PDNStat st; int fd=pdn_connect(&addr,2.0,&connCancel,&st);
    if(fd<0)return -1;
    uint8_t out[20],ready[4]; pd_p32(out,PD_TOUCH2_MAGIC); memcpy(out+4,token,16);
    double dl=pdn_now()+2.0;
    PDNStat w=pdn_write_full(fd,out,sizeof out,dl,&connCancel);
    PDNStat r=w.r==PDN_OK?pdn_read_full(fd,ready,4,dl,&connCancel):w;
    if(w.r!=PDN_OK||r.r!=PDN_OK||pd_g32(ready)!=1){close(fd);return -1;}
    return fd;
}
// Runs on touchQueue for the whole video generation.
static void touchManager(CGDirectDisplayID did,struct sockaddr_in addr){
    double dl=monotonicSeconds()+PD_HELLO_GRACE_S+1.0;
    while(!atomic_load(&helloSeen)&&monotonicSeconds()<dl&&!atomic_load(&closing)&&!atomic_load(&failed)&&!stopping)usleep(50000);
    if(!atomic_load(&helloSeen)){fprintf(stderr,"[TOUCH] iPad did not answer HELLO (legacy v0.9.0 app?): input channel v2 unavailable. Install the 0.9.1 iPad app.\n");return;}
    if(!(atomic_load(&peerCaps)&PD_CAP_AUX)){fprintf(stderr,"[TOUCH] iPad does not advertise the aux channel: touch unavailable\n");return;}
    PDBackoff bo; pdb_init(&bo,0.25,3.0,(uint32_t)arc4random());
    unsigned fails=0;
    while(!atomic_load(&closing)&&!atomic_load(&failed)&&!stopping){
        atomic_store(&auxState,1);
        int fd=touchConnect(addr,auxToken);
        if(fd<0){
            if(fails++%10==0)fprintf(stderr,"[TOUCH] aux connect failed (attempt %u); retrying with backoff; video unaffected\n",fails);
            double d=pdb_next(&bo),end=monotonicSeconds()+d;
            while(monotonicSeconds()<end&&!atomic_load(&closing)&&!atomic_load(&failed)&&!stopping)usleep(50000);
            continue;
        }
        pdb_reset(&bo);fails=0;touchSock=fd;atomic_store(&auxState,2);atomic_fetch_add(&touchChannelUp,1);
        fprintf(stderr,"[TOUCH] Aux channel up | TCP %d | session-token bound\n",PD_TOUCH_PORT);
        atomic_store(&touchAck,0);
        __block _Atomic int curStop;atomic_init(&curStop,0);dispatch_semaphore_t curDone=dispatch_semaphore_create(0);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE,0),^{touchCursorLoop(did,fd,&curStop);dispatch_semaphore_signal(curDone);});
        touchReceive(did,fd);
        atomic_store(&curStop,1);dispatch_semaphore_wait(curDone,DISPATCH_TIME_FOREVER);   // cursor thread never outlives the fd
        atomic_store(&auxState,0);atomic_fetch_add(&touchChannelDown,1);
        touchSock=-1;shutdown(fd,SHUT_RDWR);close(fd);
        usleep(150000);
    }
    atomic_store(&auxState,0);
}
