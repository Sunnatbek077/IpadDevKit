#ifndef TG74_REACTION_COMMIT_H
#define TG74_REACTION_COMMIT_H
#include "TG70ReactionSync.h"
typedef enum { TG74Wait=0, TG74CommitStill=1, TG74CommitMotion=2 } TG74CommitDecision;
/* A readiness decision is the only permission to publish the new display state.
 * The optional effect may be omitted, but it may not start in a later transaction. */
static inline TG74CommitDecision TG74Decide(double now,double deadline,int visible,int motion,
                                           int ready,int effectExists,int effectReady,int effectFailed,
                                           double centerWait,int terminal){
    if(!visible||!motion||now>=deadline)return TG74CommitStill;
    if(TG70ReactionCanStart(ready,effectExists,effectReady,effectFailed,centerWait,deadline-now))return TG74CommitMotion;
    return terminal?TG74CommitStill:TG74Wait;
}
static inline int TG74AckMaySettle(int identical,int preparing){return identical&&!preparing;}
#endif
