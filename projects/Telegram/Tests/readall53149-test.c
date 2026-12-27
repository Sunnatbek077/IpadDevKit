#include "TG49ReadPolicy.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
int main(void){
    assert(TG29VisualReadCovers(true,100,100));
    assert(!TG29VisualReadCovers(true,100,101));
    assert(!TG29VisualReadCovers(false,100,100));
    assert(TG49MissingPeerEligible(false,100,100));
    assert(TG49MissingPeerEligible(false,99,100));
    assert(!TG49MissingPeerEligible(false,101,100));
    assert(!TG49MissingPeerEligible(true,99,100));
    assert(!TG49MissingPeerEligible(false,0,100));
    assert(!TG49MissingPeerEligible(false,NAN,100));
    puts("readall53149-test PASS");return 0;
}
