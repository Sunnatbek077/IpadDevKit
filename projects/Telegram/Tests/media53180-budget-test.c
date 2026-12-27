#include "TG80MediaBudget.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    size_t normal=0,pressure=0;
    for(int i=0;i<TG80CacheCount;i++){
        TG80CacheKind k=(TG80CacheKind)i;
        assert(TG80MediaCount(k)>0);
        assert(TG80MediaLimit(k,1)<=TG80MediaLimit(k,0));
        normal+=TG80MediaLimit(k,0); pressure+=TG80MediaLimit(k,1);
    }
    assert(normal==64u*1024*1024);
    assert(pressure==44u*1024*1024);
    assert(TG80MediaLimit((TG80CacheKind)-1,0)==0);
    assert(TG80MediaCount(TG80CacheCount)==0);
    puts("media53180-budget-test PASS (64/44 MiB, count and invalid-key bounds)");
    return 0;
}
