#import "TGNetworkQueue.h"

dispatch_queue_t TGNetworkQueue(void)
{
    static dispatch_queue_t queue;
    static dispatch_once_t once;

    dispatch_once(&once, ^{
        queue = dispatch_queue_create(
            "com.telegramlegacy.network",
            DISPATCH_QUEUE_SERIAL
        );
    });

    return queue;
}

static NSObject *TG52Lock;
static NSMutableArray *TG52Pending;
static NSUInteger TG52UrgentCount;
static BOOL TG52BackgroundAdmitted;
static void TG52Init(void){
    static dispatch_once_t once;
    dispatch_once(&once, ^{TG52Lock=[NSObject new];TG52Pending=[NSMutableArray new];});
}
// Called only under TG52Lock. Never wait on the transport while holding the lock.
static void TG52Pump(void){
    if(TG52BackgroundAdmitted||TG52UrgentCount||!TG52Pending.count)return;
    dispatch_block_t job=TG52Pending.firstObject;
    [TG52Pending removeObjectAtIndex:0];TG52BackgroundAdmitted=YES;
    dispatch_async(TGNetworkQueue(), ^{
        @try {job();}
        @finally {@synchronized(TG52Lock){TG52BackgroundAdmitted=NO;TG52Pump();}}
    });
}
void TGNetworkBackground(dispatch_block_t work){
    if(!work)return;TG52Init();
    @synchronized(TG52Lock){[TG52Pending addObject:[work copy]];TG52Pump();}
}
void TGNetworkUrgent(dispatch_block_t work){
    if(!work)return;TG52Init();
    @synchronized(TG52Lock){
        ++TG52UrgentCount;
        dispatch_async(TGNetworkQueue(), ^{
            @try {work();}
            @finally {@synchronized(TG52Lock){--TG52UrgentCount;TG52Pump();}}
        });
    }
}
BOOL TGNetworkUrgentPending(void){
    TG52Init();@synchronized(TG52Lock){return TG52UrgentCount!=0;}
}

void TG53BackgroundSync(dispatch_block_t work){
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    TGNetworkBackground(^{@try{work();}@finally{dispatch_semaphore_signal(done);}});
    dispatch_semaphore_wait(done,DISPATCH_TIME_FOREVER);
}
