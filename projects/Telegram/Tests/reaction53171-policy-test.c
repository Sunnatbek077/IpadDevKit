#include "TG70ReactionSync.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 assert(!TG70ReactionCanStart(1,1,0,0,.44,3));
 assert(TG70ReactionCanStart(1,1,0,0,.45,3));
 assert(TG70ReactionCanStart(1,1,1,0,0,3));
 assert(!TG70ReactionCanStart(0,1,1,0,1,3));
 assert(TG70ReactionFrameAt(.25,60,120)==15);
 assert(TG70ReactionFrameAt(.25,30,60)==7);
 puts("reaction53171-policy-test PASS");
}
