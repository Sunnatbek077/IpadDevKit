#import <Foundation/Foundation.h>
#include "rpc.h"
int TGSharedConnect(const char *,uint16_t,int);
bool TGSharedStart(int);
bool TGSharedInit(TGRPCClient *,int,const TGAuthKey *,int64_t);
void TGSharedClear(TGRPCClient *);
void TGSharedStartMonitoring(void);

// Network queue only, after logout disables persistence.
void TGSharedRetireConnection(void);
