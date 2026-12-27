#include "TG83MediaDiskPolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    unsigned wanted[]={192,256,368};
    for(int m=0;m<3;m++){
        uint64_t sum=0;for(int k=0;k<TG83DiskCount;k++){
            uint64_t cap=TG83DiskLimit(m,(TG83DiskKind)k);assert(cap>0);
            assert(TG83DiskFits(cap-1,1,cap));assert(!TG83DiskFits(cap,1,cap));
            assert(!TG83DiskFits(0,cap+1,cap));sum+=cap;
        }assert(sum==(uint64_t)wanted[m]*1024*1024);
    }
    assert(TG83DiskLimit(-1,TG83DiskPhoto)==TG83DiskLimit(2,TG83DiskPhoto));
    assert(TG83DiskLimit(99,TG83DiskRaster)==TG83DiskLimit(2,TG83DiskRaster));
    assert(TG83DiskLimit(2,TG83DiskCount)==0);
    assert(!TG83DiskFits(UINT64_MAX,1,UINT64_MAX));
    puts("media53183-disk-test PASS (budget split, edge cases, overflow)");
    return 0;
}
