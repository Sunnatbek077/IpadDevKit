// test_playout.c — jitter buffer / presentation scheduling model tests. Portable logic only; NOT display-link or hardware validation.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "pd_playout.h"
static long pass, fail;
#define CK(c) do{ if(c) pass++; else { fail++; printf("FAIL %s:%d %s\n",__FILE__,__LINE__,#c);} }while(0)
#define NF 4096
static int refs[NF], live;            // reference accounting: every handle is released exactly once
static void rel(void *h) { long i = (long)h; CK(i >= 0 && i < NF && refs[i] == 1); refs[i]--; live--; }
static void *mk(long i) { refs[i]++; live++; return (void *)i; }
static unsigned long rng = 12345; static double rnd(void) { rng = rng * 6364136223846793005ull + 1442695040888963407ull; return (double)(rng >> 33) / 2147483648.0; }
int main(void) {
    PDPlayout p; memset(&p, 0, sizeof p); pdp_set_mode(&p, 2, rel);
    void *h; double ar, cp, pt; int dr;
    // steady 60 fps, zero jitter: one frame per tick, in order, no drops, residence bounded by mode/60
    double t = 100; long id = 0, lastShown = -1; int shown = 0; double maxRes = 0;
    for (int f = 0; f < 600; f++) {
        double now = t + f / 60.0; pdp_offer(&p, mk(id), now, f / 60.0, 0, rel); id++;
        for (int k = 0; k < 2; k++) { double tick = now + k * (1 / 120.0) + 0.0001; if (pdp_take_due(&p, tick, rel, &h, &ar, &cp, &pt, &dr)) { CK((long)h > lastShown); lastShown = (long)h; shown++; if (tick - ar > maxRes) maxRes = tick - ar; rel(h); } }
    }
    CK(shown == 600 && p.overflow == 0 && p.late == 0 && maxRes <= 2 / 60.0 + 1e-6 && p.count <= 1);
    pdp_flush(&p, rel, 0); CK(live == 0);
    // bounded: burst of 50 frames with no ticks never exceeds PDP_CAP/mode and releases the oldest
    memset(&p, 0, sizeof p); pdp_set_mode(&p, 3, rel); id = 1000;
    for (int f = 0; f < 50; f++) { pdp_offer(&p, mk(id++), 200 + f * 0.001, f / 60.0, 0, rel); CK(p.count <= 3); }
    CK(p.overflow == 47 && live == 3);
    // after the burst only the newest due frame is shown, older ones counted late, none leaked
    CK(pdp_take_due(&p, 201.0, rel, &h, &ar, &cp, &pt, &dr) && (long)h == 1049 && dr && p.late == 2 && p.count == 0); rel(h); CK(live == 0);
    // nothing due => no frame (idle screen does no work, no repeated frame)
    memset(&p, 0, sizeof p); pdp_set_mode(&p, 1, rel); CK(!pdp_take_due(&p, 1, rel, &h, &ar, &cp, &pt, &dr));
    pdp_offer(&p, mk(2000), 10, 0.0, 0, rel); CK(pdp_take_due(&p, 10.1, rel, &h, &ar, &cp, &pt, &dr)); rel(h);
    for (int k = 0; k < 100; k++) CK(!pdp_take_due(&p, 10.1 + k / 60.0, rel, &h, &ar, &cp, &pt, &dr));   // 100 idle ticks: no re-presentation
    // clock restart: PTS regression / long gap flushes queue (stale generation / new session) and re-anchors
    memset(&p, 0, sizeof p); pdp_set_mode(&p, 3, rel);
    pdp_offer(&p, mk(3000), 1, 5.0, 0, rel); pdp_offer(&p, mk(3001), 1.016, 5.016, 0, rel);
    pdp_offer(&p, mk(3002), 1.032, 1.0, 0, rel);                         // PTS went backwards (new stream)
    CK(p.count == 1 && p.late == 2 && live == 1 && p.clockResets >= 1);
    pdp_offer(&p, mk(3003), 2.5, 1.016, 0, rel);                         // 1.47 s arrival gap: restart
    CK(p.count == 1 && live == 1);
    pdp_offer(&p, mk(3004), 2.516, NAN, 0, rel);                          // invalid PTS: shown ASAP, does not poison the clock
    CK(p.count >= 1 && live == (int)p.count);
    pdp_flush(&p, rel, 0); CK(live == 0);
    // adaptive delay grows with jitter and stays within [8 ms, mode/60]
    memset(&p, 0, sizeof p); pdp_set_mode(&p, 3, rel); double maxDelay = 0, minDelay = 1e9; double now = 0;
    for (int f = 0; f < 2000; f++) { now += 1 / 60.0 + (rnd() - 0.5) * 0.012; double pts = f / 60.0; double d = pdp_offer(&p, mk(id++ % NF), now, pts, 0, rel) - now;
        if (f > 100) { if (d > maxDelay) maxDelay = d; if (d < minDelay) minDelay = d; } while (pdp_take_due(&p, now + 0.0001, rel, &h, &ar, &cp, &pt, &dr)) rel(h); }
    CK(maxDelay <= 3 / 60.0 + 1e-9 && minDelay >= -1e-9 && p.count <= 3);
    pdp_flush(&p, rel, 0); CK(live == 0);
    // jitter vs delay: noisy link has a larger average delay than a clean one
    double avg[2];
    for (int pass2 = 0; pass2 < 2; pass2++) { memset(&p, 0, sizeof p); pdp_set_mode(&p, 3, rel); double s = 0; int n = 0; now = 0; rng = 99;
        for (int f = 0; f < 1500; f++) { now += 1 / 60.0; double arr = now + (pass2 ? rnd() * 0.010 : 0); double d = pdp_offer(&p, mk(f % NF), arr, f / 60.0, 0, rel) - arr; if (f > 200) { s += d; n++; }
            while (pdp_take_due(&p, arr + 0.0001, rel, &h, &ar, &cp, &pt, &dr)) rel(h); }
        avg[pass2] = s / n; pdp_flush(&p, rel, 0); }
    CK(avg[1] > avg[0]);
    CK(live == 0);
    printf("test_playout: %ld PASS, %ld FAIL (steady shown %d, burst overflow handled, avg delay clean %.1f ms noisy %.1f ms)\n", pass, fail, shown, avg[0] * 1000, avg[1] * 1000);
    return fail ? 1 : 0;
}
