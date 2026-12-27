#include "TGGesture53113.h"
#include <assert.h>
#include <stdio.h>
int main(void){
assert(TG113ReplyDirection(-200,10,-12,1));
assert(!TG113ReplyDirection(-20,200,-1,12));
assert(!TG113ReplyDirection(-20,-200,-1,-12));
assert(!TG113ReplyDirection(200,0,12,0));
assert(!TG113ReplyDirection(-200,0,-1,12));
assert(!TG113ReplyDirection(-200,200,-12,12));
assert(!TG113ReplyDirection(NAN,0,-12,0));
assert(TG113ReplyAbandon(-4,12));assert(TG113ReplyAbandon(-4,-12));
assert(!TG113ReplyAbandon(-20,5));assert(!TG113ReplyAbandon(0,2));
assert(TG113ReplyActivate(-60,5));assert(!TG113ReplyActivate(-59,0));
assert(!TG113ReplyActivate(-80,70));assert(!TG113ReplyActivate(80,0));
puts("gesture53113-test PASS (direction gate, vertical abandonment, reply threshold)");
}
