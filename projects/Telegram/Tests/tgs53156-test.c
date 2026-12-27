#include "TG51StickerPolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    assert(TG56Rate(60,.008)==60);
    assert(TG56Rate(60,.020)==30);
    assert(TG56Rate(60,.100)==30);
    assert(TG56Rate(24,.100)==24);
    assert(TG56Count(3,60)==180);
    assert(TG56Count(3.1,60)==186);
    assert(TG56Prebuffer(180,60,.008)==15);
    assert(TG56Prebuffer(90,30,.050)==53);
    assert(TG56Prebuffer(90,30,.150)>75);
    assert(TG56Prebuffer(3,60,.100)==3);
    assert(TG56FrameIndex(1,60,180)==60);
    assert(TG56FrameIndex(3,60,180)==0);
    assert(TG56FrameIndex(3.5,60,180)==30);
    for(unsigned i=1;i<=310;i++){
        unsigned count=TG56Count(i/100.0,60);assert(count>=1&&count<=186);
        assert((size_t)count*112*112*4<10*1024*1024);
        assert(TG56Prebuffer(count,60,.025)<=count);
    }
    puts("tgs53156-test PASS (fixed rate, adaptive buffering, duration, memory bounds)");
}
