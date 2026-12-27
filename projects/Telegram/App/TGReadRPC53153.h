// Cooperative yielding for read-only RPCs. Never use for sending/mutations.
#pragma once
#import "TGNetworkQueue.h"
#import "TGSharedConnection.h"
#include "tcp.h"
#include "rpc.h"
#include <stdio.h>
static inline bool TG53ReadContinue(void *unused){(void)unused;return !TGNetworkUrgentPending();}
static inline int TG53ReadConnect(const char *host,uint16_t port,int timeout){
    if(TGNetworkUrgentPending())return -1;
    tg_tcp_set_continue(TG53ReadContinue,NULL);
    int fd=TGSharedConnect(host,port,timeout);
    tg_tcp_set_continue(NULL,NULL);
    return fd;
}
static inline bool TG53ReadRPC(TGRPCClient *c,const void *body,size_t n,TGRPCDecoder decoder,void *ctx){
    if(TGNetworkUrgentPending()){if(c)snprintf(c->last_error,sizeof(c->last_error),"Read yielded before transmission");return false;}
    tg_tcp_set_continue(TG53ReadContinue,NULL);
    bool ok=tg_rpc_call(c,body,n,decoder,ctx);
    tg_tcp_set_continue(NULL,NULL);
    return ok;
}
static inline bool TG53ReadMediaRPC(TGRPCClient *c,const void *body,size_t n,TGRPCDecoder decoder,void *ctx){
    if(TGNetworkUrgentPending()){if(c)snprintf(c->last_error,sizeof(c->last_error),"Read yielded before transmission");return false;}
    tg_tcp_set_continue(TG53ReadContinue,NULL);
    bool ok=tg_rpc_call_media(c,body,n,decoder,ctx);
    tg_tcp_set_continue(NULL,NULL);
    return ok;
}
