#ifndef TG_KEYBOARD_WORK_H
#define TG_KEYBOARD_WORK_H
/* Coordinate an existing scroll viewport; keep insets and the current anchor. */
static inline double TGKeyboardTargetY(double oldY, double contentHeight, double viewportHeight, double topInset, double bottomInset, int keepLatest) {
    double lo=-topInset, hi=contentHeight-viewportHeight+bottomInset;
    if(hi<lo)hi=lo;
    if(keepLatest)return hi;
    return oldY<lo?lo:(oldY>hi?hi:oldY);
}
#ifdef __OBJC__
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <dispatch/dispatch.h>
/* The service completions already run on the main queue. Hold their payload,
 * not a second request. Weak predicates and the original account/generation
 * checks remain in the caller. A bounded wait prevents a stalled observer
 * from retaining a completion forever. No frame-rate or animation changes. */
static inline void TGKeyboardApplyWhenQuiet(BOOL (^busy)(void), dispatch_block_t apply, CFTimeInterval deadline) {
    if(!busy() || CACurrentMediaTime()>=deadline){apply();return;}
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.05*NSEC_PER_SEC)),dispatch_get_main_queue(),^{TGKeyboardApplyWhenQuiet(busy,apply,deadline);});
}
static inline void TGKeyboardSetFrame(UIView *view, CGRect frame) {
    if(view && !CGRectEqualToRect(view.frame,frame))view.frame=frame;
}
#endif
#endif
