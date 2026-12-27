#include "TG51StickerPolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    assert(TG51StickerSampleCount(3)==24); // unchanged WebM path
    assert(TG55TGSFrameCount(1,60)==28);
    assert(TG55TGSFrameCount(3,60)==88);
    assert(TG55TGSFrameCount(2,30)==60);
    assert(TG55TGSFrameCount(2,12)==24);
    assert(TG55TGSFrameCount(0,60)==1);
    assert(TG55TGSFrameCount(NAN,60)==1);
    assert(TG55TGSFrameCount(1,NAN)==1);
    for(unsigned n=1;n<=310;n++){
        double d=n/100.0;unsigned count=TG55TGSFrameCount(d,60),step=TG55TGSPreviewStep(count),coarse=0,fine=0;
        assert(count>=1&&count<=90);
        assert(count%step==0);
        for(unsigned i=0;i<count;i++)if(i%step==0)coarse++;else fine++;
        assert(coarse==count/step&&coarse+fine==count);
        assert((size_t)count*112*112*4<=5*1024*1024);
    }
    puts("tgs53155-test PASS (uniform preview, source FPS, final sample bounds, memory cap, unchanged WebM)");
}
