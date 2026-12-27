#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#import <UIKit/UIKit.h>
#include "tcp.h"
#include "auth_store.h"
#include <unistd.h>
#include <sys/select.h>
#include <string.h>
#include <errno.h>
#import <QuartzCore/QuartzCore.h>
#ifndef TG_RECOVERY_CLOCK_OFFSET
#define TG_RECOVERY_CLOCK_OFFSET 0
#endif

// All mutable transport state belongs exclusively to TGNetworkQueue().
static TGRPCClient parked;
static int retainedFD=-1;
static int leaseFD=-1;
static BOOL active=YES;
static dispatch_source_t monitor;
extern void TGUpdatesWake(void);
static void Wake(void){dispatch_async(dispatch_get_main_queue(), ^{TGUpdatesWake();});}
static void Drop(void){
    if(parked.session){if(parked.usable)tg_rpc_persist(&parked);tg_rpc_clear(&parked);}
    if(retainedFD>=0)close(retainedFD);
    retainedFD=-1;
}
int TGSharedConnect(const char *host,uint16_t port,int timeout){
    if(!active||leaseFD>=0||tg_auth_store_disabled())return -1;
    const char *home=tg_auth_dc_host(tg_auth_home_dc());
    if(!host||!home||strcmp(host,home)||port!=443)return -1;
    if(parked.usable&&parked.session->received_count>=1500){Drop();Wake();}
    if(parked.usable&&retainedFD>=0){
        int fd=dup(retainedFD);
        if(fd>=0){leaseFD=fd;return fd;}
        Drop();
    }
    int fd=tg_tcp_connect(home,port,timeout);
    if(fd>=0)leaseFD=fd;
    return fd;
}
bool TGSharedStart(int fd){return fd==leaseFD&&(parked.usable||tg_abridged_start(fd));}
bool TGSharedInit(TGRPCClient *client,int fd,const TGAuthKey *auth,int64_t offset){
    if(fd!=leaseFD||!client||!auth)return false;
    if(parked.usable){
        if(memcmp(parked.session->auth.auth_key_id,auth->auth_key_id,8)!=0){Drop();return false;}
        *client=parked;memset(&parked,0,sizeof(parked));client->fd=fd;return true;
    }
    if(!tg_rpc_init(client,fd,auth,offset + TG_RECOVERY_CLOCK_OFFSET))return false;
    retainedFD=dup(fd);
    if(retainedFD<0){tg_rpc_clear(client);return false;}
    NSLog(@"[Push] New encrypted connection");
    return true;
}
void TGSharedClear(TGRPCClient *client){
    // A service can jump to cleanup before it acquires any socket.
    if(leaseFD<0){tg_rpc_clear(client);return;}
    if(client&&client->session&&client->usable&&client->initialized&&retainedFD>=0){
        if(client->update_pending){client->update_pending=false;Wake();}
        parked=*client;parked.fd=retainedFD;memset(client,0,sizeof(*client));client->fd=-1;
    }else{tg_rpc_clear(client);Drop();}
    leaseFD=-1;
}
void TGSharedRetireConnection(void){Drop();}
static bool TG53IdleContinue(void *opaque){return !TGNetworkUrgentPending()&&CACurrentMediaTime()<*(CFTimeInterval *)opaque;}
static void Tick(void){
    if(!active||!parked.usable||retainedFD<0||leaseFD>=0||TGNetworkUrgentPending())return;
    if(parked.session->received_count>=1500){Drop();Wake();return;}
    if(retainedFD>=FD_SETSIZE){Drop();Wake();return;}
    for(unsigned i=0;i<4;i++){
        fd_set fds;FD_ZERO(&fds);FD_SET(retainedFD,&fds);struct timeval timeout={0,0};
        int n=select(retainedFD+1,&fds,NULL,NULL,&timeout);
        if(n<0&&errno==EINTR)return;
        if(n<0){Drop();Wake();return;}if(n==0)break;
        int ready=tg_abridged_ready(retainedFD,TG_MAX_RPC_PACKET);
        if(ready<0){Drop();Wake();return;}if(!ready)break;
        CFTimeInterval deadline=CACurrentMediaTime()+.35;
        tg_tcp_set_continue(TG53IdleContinue,&deadline);
        BOOL received=tg_rpc_receive_idle(&parked);
        tg_tcp_set_continue(NULL,NULL);
        if(!received){NSLog(@"[Push] Connection lost or yielded");Drop();Wake();return;}
        if(parked.update_pending){parked.update_pending=false;Wake();}
    }
}
void TGSharedStartMonitoring(void){
    static dispatch_once_t once;dispatch_once(&once, ^{
        dispatch_queue_t queue=TGNetworkQueue();
        monitor=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,queue);
        dispatch_source_set_timer(monitor,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/4),NSEC_PER_SEC/4,NSEC_PER_SEC/20);
        dispatch_source_set_event_handler(monitor, ^{@autoreleasepool{Tick();}});dispatch_resume(monitor);
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note){(void)note;dispatch_async(queue, ^{active=NO;Drop();});}];
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note){(void)note;dispatch_async(queue, ^{active=YES;Wake();});}];
    });
}
