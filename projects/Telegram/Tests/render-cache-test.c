#include <assert.h>
#include <stdio.h>
#include "TGRenderCache.h"
int main(void){
 assert(TGRenderMetricEligible(100,0,320));
 assert(TGRenderMetricEligible(0,0,320));
 assert(!TGRenderMetricEligible(2049,0,320));
 assert(!TGRenderMetricEligible(100,1,320));
 assert(!TGRenderMetricEligible(100,0,NAN));
 assert(!TGRenderMetricEligible(100,0,0));
 assert(TGRenderGeometryHit(1,320,320,5,5));
 assert(!TGRenderGeometryHit(0,320,320,5,5));
 assert(!TGRenderGeometryHit(1,320,320.25,5,5));
 assert(!TGRenderGeometryHit(1,320,320,5,6));
 puts("render-cache: PASS (eligibility, exact width and revision guards)");return 0;
}
