#include <assert.h>
#include <stdio.h>
#include "TG60StartupPolicy.h"
int main(void){
    uint32_t clear[]={0,0,0};assert(!TG60HasAlphaBGRA(clear,3));
    uint32_t pixels[]={0,0x80402010u,0};assert(TG60HasAlphaBGRA(pixels,3));
    assert(!TG60HasAlphaBGRA(NULL,0));
    assert(TG60RasterFormatValid(0)&&TG60RasterFormatValid(1)&&TG60RasterFormatValid(2));
    assert(!TG60RasterFormatValid(3)&&!TG60RasterFormatValid(UINT32_MAX));
    assert(TG60NativePrebuffer(180,60,.005,1)==6);
    assert(TG60NativePrebuffer(180,60,.005,4)==5);
    assert(TG60NativePrebuffer(180,60,.012,4)==6);
    assert(TG60NativePrebuffer(180,60,.03,10)==TG59NativePrebuffer(180,60,.03));
    assert(TG60NativePrebuffer(3,60,.005,4)==3);
    assert(TG60NativePrebuffer(180,60,NAN,4)==6);
    for(unsigned f=1;f<=60;f++)for(unsigned n=1;n<=186;n++)
      for(unsigned t=1;t<=40;t++){
        unsigned v=TG60NativePrebuffer(n,f,t*.001,4);
        assert(v>=1&&v<=n);
        if(t*.001*f>.5)assert(v==TG59NativePrebuffer(n,f,t*.001));
      }
    puts("tgs53160-test PASS (format compatibility, alpha detection, conservative startup buffer)");
}
