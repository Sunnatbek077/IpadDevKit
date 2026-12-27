#import <Foundation/Foundation.h>
#include "rpc.h"
// Called only on TGNetworkQueue. Secondary client must never use tg_rpc_persist.
BOOL TGMediaDCOpen(uint32_t dc,TGRPCClient *client);
void TGMediaDCClose(TGRPCClient *client,BOOL invalidate);

BOOL TGMediaDCOpenDocument(uint32_t dc,TGRPCClient *client);
void TGMediaDCParkDocument(TGRPCClient *client);

NSString *TGMediaDCDetachDocument(void);
void TGMediaDCReleaseDocument(TGRPCClient *client,NSString *account,BOOL reusable);

// Called from document worker, NOT from TGNetworkQueue.
BOOL TGMediaDCOpenHomeDocument(TGRPCClient *client);
BOOL TGMediaDCOpenParallel(uint32_t dc,TGRPCClient *client);

void TGMediaDCRetireOwner(NSString *owner);
