#ifndef TG72_REACTION_INTENT_H
#define TG72_REACTION_INTENT_H
#include <stdint.h>
#include <limits.h>
/* Predict only the current account's delta. Paid reactions are not included
 * in messages.sendReaction's normal-reaction vector. */
static inline int64_t TG72ReactionCount(int64_t count,int wasChosen,int chosen){
    if(count<0)count=0;
    if(wasChosen&&!chosen)return count>0?count-1:0;
    if(!wasChosen&&chosen)return count<INT64_MAX?count+1:count;
    return count;
}
static inline int TG72PendingSelection(double now,double deadline,int matches,int chosen){
    return matches&&chosen&&deadline>now;
}
#endif
