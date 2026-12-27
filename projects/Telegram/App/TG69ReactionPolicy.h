#ifndef TG69_REACTION_POLICY_H
#define TG69_REACTION_POLICY_H
/* A visible reaction may advance only the latest explicit user tap.
   Neither visibility, cache warmth nor sticker autoplay is a trigger. */
static inline int TG69ReactionMayPlay(int motion,int animated,int latestTap,int requested,int playing){
    return motion&&animated&&latestTap&&(requested||playing);
}
#endif
