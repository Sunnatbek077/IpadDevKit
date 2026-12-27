#include <assert.h>
#include <stdio.h>
#include <math.h>
#include "TGHistoryWork53110.h"
#include "TGKeyboardWork.h"
int main(void) {
    assert(!TG110ShouldYield(1,0.1));
    assert(!TG110ShouldYield(7,3.99));
    assert(TG110ShouldYield(8,0.1));
    assert(TG110ShouldYield(1,4.0));
    assert(TG110CanDirectScroll(1000,1000.5,300));
    assert(TG110CanDirectScroll(100,100,300));
    assert(!TG110CanDirectScroll(1000,998.9,300));
    assert(!TG110CanDirectScroll(1000,1000,0));
    assert(!TG110CanDirectScroll(0,0,300));
    assert(!TG110CanDirectScroll(NAN,1000,300));
    assert(!TG110CanDirectScroll(1000,INFINITY,300));
    assert(TGKeyboardTargetY(0,1000,300,12,5,1)==705);
    assert(TGKeyboardTargetY(0,100,300,12,5,1)==-12);
    puts("history-work53110-test PASS (soft slice budget, exact content-size gate, bottom inset math)");
    return 0;
}
