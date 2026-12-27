#include "TG51StickerPolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    int64_t missing=INT64_MIN;
    assert(TG51PairOrder(10,10,missing)==0);
    assert(TG51PairOrder(10,20,missing)==-1);
    assert(TG51PairOrder(20,10,missing)==1);
    assert(TG51PairOrder(missing,10,missing)==0);
    assert(TG51PairOrder(10,missing,missing)==0);
    assert(TG51PairOrder(INT64_MAX,INT64_MIN+1,missing)==1);
    assert(TG51StickerSampleCount(3)==24);
    assert(TG51StickerSampleCount(1)==12);
    assert(TG51StickerSampleCount(.01)==1);
    assert(TG51StickerSampleCount(NAN)==1);
    assert(TG51KeepPoster(1,1)&&!TG51KeepPoster(0,1)&&!TG51KeepPoster(4,0));
    puts("sticker53151-test PASS (timestamp pairing, bounded frame sampling, poster/cancellation policy)");
    return 0;
}
