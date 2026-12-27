#ifndef PD_SCHEDULER_H
#define PD_SCHEDULER_H
#include <math.h>
/* Phase-based admission. No credits accumulate across idle periods or stalls. */
typedef struct { double due; int rate; } PDScheduler;
static inline int pd_schedule(PDScheduler *s, double now, int rate, int sourceRate) {
    if (rate<1) rate=1;
    if (rate>=sourceRate) { s->rate=0; s->due=0; return 1; }
    double period=1.0/rate;
    if (s->rate!=rate || now-s->due>0.15 || s->due-now>period*2) {
        s->rate=rate; s->due=now;
    }
    if (now+0.001<s->due) return 0;
    s->due += period;
    if (s->due<=now) s->due+= (floor((now-s->due)/period)+1)*period;
    return 1;
}
/* A single burst does not imply sustained decoder overload. */
typedef struct { unsigned busy, clear; double changed; } PDFlow;
static inline int pd_flow(PDFlow *s,int cap,int maximum,unsigned qmax,unsigned frames,unsigned lost,double now) {
    if (qmax>=3 && frames) { s->busy++; s->clear=0; }
    else if (qmax<=1 && !lost) { s->clear++; s->busy=0; }
    else { s->busy=0; s->clear=0; }
    int next=cap;
    if (s->busy>=3 && now-s->changed>=0.75) next=cap-5;
    else if(s->clear>=4 && now-s->changed>=0.75) next=cap+3;
    int floorRate=maximum<15?maximum:15;
    if(next<floorRate)next=floorRate;
    if(next>maximum)next=maximum;
    if(next!=cap){s->changed=now;s->busy=s->clear=0;}
    return next;
}
#endif
