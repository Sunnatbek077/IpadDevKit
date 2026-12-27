#include "TG72ReactionIntent.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    assert(TG72ReactionCount(10,0,1)==11);
    assert(TG72ReactionCount(1,1,0)==0);
    assert(TG72ReactionCount(34,1,1)==34);
    assert(TG72ReactionCount(9,0,0)==9);
    assert(TG72ReactionCount(0,1,0)==0);
    assert(TG72ReactionCount(INT64_MAX,0,1)==INT64_MAX);
    assert(TG72PendingSelection(10,13,1,1));
    assert(!TG72PendingSelection(13,13,1,1));
    assert(!TG72PendingSelection(10,13,0,1));
    assert(!TG72PendingSelection(10,13,1,0));
    puts("reaction53172-policy-test PASS");
}
