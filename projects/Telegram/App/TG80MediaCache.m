#import "TG80MediaCache.h"
static NSArray *TG80Caches;
static NSObject *TG80Lock;
static NSUInteger TG80PressureGeneration;
static void TG80MediaSetLimits(BOOL pressure){
    for(NSUInteger i=0;i<TG80CacheCount;i++)[(NSCache *)TG80Caches[i] setTotalCostLimit:TG80MediaLimit((TG80CacheKind)i,pressure)];
}
static void TG80MediaPressure(void){
    @synchronized(TG80Lock){
        NSUInteger generation=++TG80PressureGeneration;
        TG80MediaSetLimits(YES);
        // Do not stop the renderer/active clock. Cache entries may be replayed or rebuilt by their own pipeline.
        [TG80Caches[TG80Photo] removeAllObjects];[TG80Caches[TG80Avatar] removeAllObjects];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,90ll*NSEC_PER_SEC),dispatch_get_main_queue(),^{
            @synchronized(TG80Lock){if(generation==TG80PressureGeneration)TG80MediaSetLimits(NO);}
        });
    }
}
static void TG80MediaInit(void){
    static dispatch_once_t once;dispatch_once(&once,^{
        TG80Lock=[NSObject new];NSMutableArray *a=[NSMutableArray new];
        for(NSUInteger i=0;i<TG80CacheCount;i++){NSCache *c=[NSCache new];c.countLimit=TG80MediaCount((TG80CacheKind)i);[a addObject:c];}
        TG80Caches=[a copy];TG80MediaSetLimits(NO);
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidReceiveMemoryWarningNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note){(void)note;TG80MediaPressure();}];
    });
}
NSCache *TG80MediaCache(TG80CacheKind kind){TG80MediaInit();return (unsigned)kind<TG80CacheCount?TG80Caches[kind]:nil;}
void TG80MediaClearAll(void){TG80MediaInit();@synchronized(TG80Lock){for(NSCache *c in TG80Caches)[c removeAllObjects];}}
