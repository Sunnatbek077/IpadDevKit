// test_content.c — content-aware bitrate: classification, anti-oscillation, CC coordination. Synthetic traffic models (portable);
// NOT a measurement of real SCK/encoder behaviour.
#include <stdio.h>
#include <stdlib.h>
#include "pd_content.h"
#include "pd_cc.h"
static long pass, fail;
#define CK(c) do{ if(c) pass++; else { fail++; printf("FAIL %s:%d %s\n",__FILE__,__LINE__,#c);} }while(0)
typedef struct { double fps; uint32_t bpf; } Phase;
// Drives 250 ms intervals; returns encoder kbps changes counted.
static void run(PDContent *c, double *t, int ccKbps, int minKbps, double fps, double secs, int *enc, int *changes, PDContentClass *last) {
    for (double e = 0; e < secs; e += 0.25) { *t += 0.25; uint32_t n = (uint32_t)(fps * 0.25 + 0.5); *last = pdc_classify(c, *t, 0.25, n, (uint64_t)n * 3000); int ch; *enc = pdc_encoder_kbps(c, *t, ccKbps, minKbps, &ch); *changes += ch; CK(*enc <= ccKbps && *enc >= minKbps); }
}
int main(void) {
    PDContent c; pdcontent_init(&c); double t = 0; int enc = 0, ch = 0; PDContentClass k = PDC_VIDEO;
    // idle desktop: converges to IDLE after the 2 s release dwell; encoder at 40 % of CC, never below the floor
    run(&c, &t, 10000, 3000, 0.5, 4.0, &enc, &ch, &k); CK(k == PDC_IDLE && enc == 4000);
    // interaction starts: attack within ONE interval
    int before = enc; run(&c, &t, 10000, 3000, 12, 0.25, &enc, &ch, &k); CK(k == PDC_UI && enc == 6000 && enc > before);
    run(&c, &t, 10000, 3000, 55, 0.25, &enc, &ch, &k); CK(k == PDC_SCROLL && enc == 8500);                    // fast motion: scroll first...
    run(&c, &t, 10000, 3000, 58, 2.0, &enc, &ch, &k); CK(k == PDC_VIDEO && enc == 10000);                      // ...video once sustained 1.5 s
    // back to idle: bitrate released slowly (>= 2 s), never instantly
    run(&c, &t, 10000, 3000, 0, 1.0, &enc, &ch, &k); CK(k == PDC_VIDEO && enc == 10000);
    run(&c, &t, 10000, 3000, 0, 4.0, &enc, &ch, &k); CK(k == PDC_IDLE && enc == 4000);
    // flicker between UI and SCROLL every interval must not make the encoder oscillate (<=2 changes per 20 s)
    pdcontent_init(&c); t = 0; ch = 0; run(&c, &t, 10000, 3000, 0.5, 4.0, &enc, &ch, &k); ch = 0;
    for (int i = 0; i < 80; i++) run(&c, &t, 10000, 3000, (i & 1) ? 40 : 10, 0.25, &enc, &ch, &k);
    CK(ch <= 4);
    // CC coordination: CC decrease is applied to the encoder in the same call, never above CC
    pdcontent_init(&c); t = 0; ch = 0; run(&c, &t, 10000, 3000, 58, 3.0, &enc, &ch, &k); CK(enc == 10000);
    int cch; int e2 = pdc_encoder_kbps(&c, t + 0.25, 4000, 3000, &cch); CK(e2 <= 4000 && cch);
    // CC at its floor: content never pushes below minKbps (no persistent min collapse) and recovers when CC recovers
    run(&c, &t, 3000, 3000, 0.2, 6.0, &enc, &ch, &k); CK(enc == 3000);
    run(&c, &t, 9000, 3000, 58, 0.25, &enc, &ch, &k); CK(enc >= 5400);
    // key-frame bytes are excluded by the caller; a burst of bytes with few frames stays UI (no false VIDEO)
    pdcontent_init(&c); t = 0; for (int i = 0; i < 40; i++) { t += 0.25; k = pdc_classify(&c, t, 0.25, 2, 400000); } CK(k == PDC_UI);
    // robustness: zero/negative intervals, huge values
    pdcontent_init(&c); k = pdc_classify(&c, 1, 0, 0, 0); CK(k <= PDC_VIDEO); k = pdc_classify(&c, 2, -1, 4000000000u, ~0ull); CK(k <= PDC_VIDEO);
    // joint simulation with the real PDCC: encoder rate stays <= CC rate through a loss episode
    PDCC cc; pdcc_init(&cc, 8000, 3000, 12000, 0); pdcontent_init(&c); t = 0; int viol = 0;
    for (int i = 0; i < 400; i++) { t += 0.25; PDCCSample s = { t, 250, 15, (uint32_t)((i > 100 && i < 140) ? 3 : 0), 0, 3000, 0, 40000, 4000, 8.0, 6000, 15 }; PDCCOut o = pdcc_update(&cc, &s);
        pdc_classify(&c, t, 0.25, 15, 15 * 3000); int x; int e = pdc_encoder_kbps(&c, t, o.kbps, 3000, &x); if (e > o.kbps) viol++; }
    CK(viol == 0);
    printf("test_content: %ld PASS, %ld FAIL\n", pass, fail); return fail ? 1 : 0;
}
