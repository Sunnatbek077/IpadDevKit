#include "TGPerf5317Core.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    static TG17Ring r;static TG17Record out[TG17_CAPACITY];TG17Record v={0};
    for(size_t i=0;i<TG17_CAPACITY;i++){v.t=(double)i;assert(TG17Push(&r,&v));}
    assert(!TG17Push(&r,&v));assert(TG17Drain(&r,out,100)==100);
    for(size_t i=0;i<100;i++)assert(out[i].t==(double)i);
    for(size_t i=0;i<100;i++){v.t=(double)(TG17_CAPACITY+i);assert(TG17Push(&r,&v));}
    assert(TG17Drain(&r,out,TG17_CAPACITY)==TG17_CAPACITY);
    for(size_t i=0;i<TG17_CAPACITY;i++)assert(out[i].t==(double)(i+100));
    assert(!TG17Drain(&r,out,TG17_CAPACITY));
    double gaps[100];for(size_t i=0;i<100;i++)gaps[i]=(double)(100-i);
    TG17Stats s=TG17Summarize(gaps,100,4);assert(s.n==100&&s.sum==5050&&s.p95==95&&s.p99==99&&s.max==100&&s.dropped==4);
    s=TG17Summarize(gaps,0,0);assert(!s.n&&!s.max);
    double one[]={16.67};s=TG17Summarize(one,1,0);assert(s.p95==one[0]&&s.p99==one[0]);
    uint32_t old[]={UINT32_MAX-4,100,20,0},now[]={5,110,40,0};
    assert(TG17SystemCPU(old,now,4,2)==50.0);assert(TG17SystemCPU(old,old,4,2)==-1);assert(TG17SystemCPU(old,now,4,4)==-1);
    assert(TGPerfDropped(50,1000./60)==2);puts("perf5317-test PASS (ring overflow/wrap/drain, percentiles, CPU delta, dropped estimate)");return 0;
}
