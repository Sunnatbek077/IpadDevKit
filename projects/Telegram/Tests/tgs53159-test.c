#include <assert.h>
#include <stdio.h>
#include "TG59NativeStickerPolicy.h"
int main(void){
    uint8_t bgra[]={10,20,30,40, 0,0,0,0, 80,40,20,100};
    assert(TG59BGRAtoRGBA(bgra,3));
    assert(bgra[0]==30&&bgra[1]==20&&bgra[2]==10&&bgra[3]==40);
    assert(bgra[4]==0&&bgra[5]==0&&bgra[6]==0&&bgra[7]==0);
    assert(bgra[8]==20&&bgra[9]==40&&bgra[10]==80&&bgra[11]==100);
    uint8_t clear[]={0,0,0,0};assert(!TG59BGRAtoRGBA(clear,1));
    assert(TG59SourceFrame(0,1,180)==0);
    assert(TG59SourceFrame(179,180,180)==179);
    assert(TG59SourceFrame(89,90,180)==178);
    assert(TG59SourceFrame(180,180,180)==179);
    assert(TG59SourceFrame(10,0,180)==0);
    assert(TG59NativePrebuffer(180,60,.005)==6);
    assert(TG59NativePrebuffer(180,60,.03)>100);
    assert(TG59NativePrebuffer(3,60,.005)==3);
    assert(TG59NativePrebuffer(180,60,1)<=180);
    puts("tgs53159-test PASS");return 0;
}
