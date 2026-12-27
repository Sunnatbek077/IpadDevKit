#include <assert.h>
#include <stdio.h>
#include "TG74ReactionCommit.h"
int main(void){
    /* Count/selection cannot publish while the target animation is loading. */
    assert(TG74Decide(1,3,1,1,0,1,0,0,0,0)==TG74Wait);
    assert(!TG74AckMaySettle(1,1)); /* early identical RPC ACK cannot bypass */
    assert(TG74Decide(1,3,1,1,1,1,0,0,.1,0)==TG74Wait);
    assert(TG74Decide(1,3,1,1,1,1,1,0,0,0)==TG74CommitMotion);
    assert(TG74Decide(1,3,1,1,1,0,0,0,0,0)==TG74CommitMotion);
    assert(TG74Decide(1,3,1,1,1,1,0,0,.5,0)==TG74CommitMotion);
    assert(TG74Decide(1,3,1,1,1,1,0,1,0,0)==TG74CommitMotion);
    assert(TG74Decide(3,3,1,1,0,1,0,0,0,0)==TG74CommitStill);
    assert(TG74Decide(1,3,1,1,0,0,0,0,0,1)==TG74CommitStill);
    assert(TG74Decide(1,3,0,1,1,1,1,0,0,0)==TG74CommitStill);
    assert(TG74Decide(1,3,1,0,1,1,1,0,0,0)==TG74CommitStill);
    assert(TG74AckMaySettle(1,0)&&!TG74AckMaySettle(0,0));
    puts("reaction53174-policy-test PASS (cold wait, early ACK, shared readiness, fallback, accessibility)");
}
