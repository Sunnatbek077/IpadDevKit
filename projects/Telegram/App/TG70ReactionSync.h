#ifndef TG70_REACTION_SYNC_H
#define TG70_REACTION_SYNC_H
/* The center never starts until ready. An optional around clip joins at the
 * same epoch or is omitted for this tap; it must never play late.
 * Allow up to 0.45 seconds of extra motion preparation after the center is ready,
 * while leaving ample room before the existing 8-second intent expires. */
static inline int TG70ReactionCanStart(int centerReady,int effectExists,int effectReady,int effectFailed,double centerWait,double remaining){
    return centerReady&&(!effectExists||effectReady||effectFailed||centerWait>=.45||remaining<=.35);
}
/* Absolute frame index; return total at the end. A decoder underrun may
 * hold the last available frame but may not move the shared start epoch. */
static inline unsigned TG70ReactionFrameAt(double elapsed,double fps,unsigned total){
    if(elapsed<=0||fps<=0||!total)return 0;
    if(elapsed>=(double)total/fps)return total;
    return (unsigned)(elapsed*fps);
}
#endif
