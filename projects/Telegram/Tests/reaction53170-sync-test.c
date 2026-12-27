#include "TG70ReactionSync.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    assert(!TG70ReactionCanStart(0,0,0,0,5,2));
    assert(!TG70ReactionCanStart(1,1,0,0,.25,5));
    assert(TG70ReactionCanStart(1,1,1,0,0,6));
    assert(TG70ReactionCanStart(1,0,0,0,0,6));
    assert(TG70ReactionCanStart(1,1,0,1,0,6));
    assert(TG70ReactionCanStart(1,1,0,0,2,5));
    assert(TG70ReactionCanStart(1,1,0,0,.1,.25));
    /* Same epoch, different asset frame rates, no drift after underrun. */
    assert(TG70ReactionFrameAt(0,60,120)==0);
    assert(TG70ReactionFrameAt(0,30,60)==0);
    assert(TG70ReactionFrameAt(.5,60,120)==30);
    assert(TG70ReactionFrameAt(.5,30,60)==15);
    assert(TG70ReactionFrameAt(1.5,60,120)==90);
    assert(TG70ReactionFrameAt(1.5,30,60)==45);
    assert(TG70ReactionFrameAt(2,60,120)==120);
    assert(TG70ReactionFrameAt(2.5,30,60)==60);
    puts("reaction53170-sync-test PASS (readiness barrier, single epoch, mixed FPS, bounded optional-effect wait)");
}
