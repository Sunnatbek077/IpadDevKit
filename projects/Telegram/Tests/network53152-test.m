#import <Foundation/Foundation.h>
#import "TGNetworkQueue.h"
#include <assert.h>
int main(void){@autoreleasepool{
    dispatch_semaphore_t started=dispatch_semaphore_create(0),release=dispatch_semaphore_create(0),done=dispatch_semaphore_create(0);
    NSMutableArray *order=[NSMutableArray new];
    TGNetworkBackground(^{[order addObject:@1];dispatch_semaphore_signal(started);assert(!dispatch_semaphore_wait(release,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC)));});
    assert(!dispatch_semaphore_wait(started,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC)));
    TGNetworkBackground(^{[order addObject:@3];});
    TGNetworkBackground(^{[order addObject:@4];dispatch_semaphore_signal(done);});
    TGNetworkUrgent(^{assert(TGNetworkUrgentPending());[order addObject:@2];});
    dispatch_semaphore_signal(release);
    assert(!dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC)));
    assert([order isEqual:(@[@1,@2,@3,@4])]);
    NSLog(@"network53152-test PASS");
}return 0;}
