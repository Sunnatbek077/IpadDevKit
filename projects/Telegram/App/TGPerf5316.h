#ifndef TG_PERF5316_H
#define TG_PERF5316_H
#include <stddef.h>
#include <math.h>
#define TG_PERF_CAP 240
static inline size_t TGPerfRank(size_t n,unsigned p){return n?(n*p+99)/100-1:0;}
static inline unsigned TGPerfDropped(double gap,double period){if(!isfinite(gap)||!isfinite(period)||gap<=0||period<=0)return 0;double frames=floor(gap/period+.5);return frames>1?(unsigned)fmin(frames-1,10000):0;}
#ifdef __OBJC__
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
// Kept the v0.53.1.6 interface so existing call sites remain compatible.
@protocol TGPerfFPSObserver <NSObject>
- (void)fpsTick:(CADisplayLink *)link;
- (void)fpsReset;
@end
void TGPerfInitialize(void);
void TGPerfAttachFPS(id<TGPerfFPSObserver> observer);
void TGPerfDetachFPS(id<TGPerfFPSObserver> observer);
BOOL TGPerfEnabled(void);
void TGPerfBegin(NSString *event);
void TGPerfMetric(NSString *event,double value);
void TGPerfCountReload(void);
void TGPerfLayout(double ms);
#endif
#endif
