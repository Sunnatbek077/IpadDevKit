#include "TG61RenderPolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    assert(TG61Pixels(24,2)==64);
    assert(TG61Pixels(56,2)==112);
    assert(TG61Pixels(80,2)==160);
    assert(TG61Pixels(88,2)==192);
    assert(TG61Pixels(160,2)==256);
    assert(TG61Pixels(NAN,2)==112);
    assert(TG61FrameCount(3,60,.001,112,112)==180);
    assert(TG61FrameCount(3,60,.001,192,192)==85);
    assert(TG61FrameCount(3,60,.001,256,256)==48);
    assert(TG61FrameCount(2,60,.05,192,192)==48);
    assert(TG61FrameCount(2,20,.05,192,192)==40);
    assert(TG61FrameCount(2,60,.01,1,256)==120);
    assert(TG61FrameCount(NAN,60,.01,192,192)==1);
    assert(TG61RasterDimensions(192,192,85,192));
    assert(!TG61RasterDimensions(192,192,86,192));
    assert(TG61RasterDimensions(128,256,96,256));
    assert(!TG61RasterDimensions(112,112,90,192));
    assert(!TG61RasterDimensions(256,256,49,256));
    assert(!TG61RasterDimensions(UINT32_MAX,1,2,256));
    puts("tgs53161-test PASS (Retina tiers, timing and memory bounds, raster revision eligibility)");
}
