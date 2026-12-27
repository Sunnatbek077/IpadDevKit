// cc -O1 -Wall -fsanitize=address,undefined -I.. test_core.c -lm && ./a.out
#include <stdio.h>
#include "CalcCore.h"

static int fails = 0;

static void t(const char *expr, double want, int degrees) {
    CalcCtx c;
    memset(&c, 0, sizeof c);
    c.degrees = degrees; c.ans = 7; c.x = 5; c.y = 3; c.rnd = 0.25;
    double got = calc_eval(expr, &c);
    int ok = (isnan(want) && isnan(got)) ||
             (!isnan(want) && fabs(got - want) < 1e-9 * (1 + fabs(want)));
    if (!ok) { fails++; printf("FAIL  %-28s want %.10g got %.10g\n", expr, want, got); }
}

int main(void) {
    t("2+3*4", 14, 1); t("(1+2)*3", 9, 1); t("-2^2", -4, 1); t("2^3^2", 512, 1);
    t("2^-1", 0.5, 1); t("3-2-1", 0, 1); t("2*-3", -6, 1); t("-(-3)", 3, 1);
    t("sin(30)", 0.5, 1); t("sin(pi/2)", 1, 0); t("asin(0.5)", 30, 1); t("cos(60)", 0.5, 1);
    t("5!", 120, 1); t("0!", 1, 1); t("171!", NAN, 1); t("2.5!", NAN, 1);
    t("50%", 0.5, 1); t("200*15%", 30, 1);
    t("10 mod 3", 1, 1); t("-7 mod 3", 2, 1); t("10 mod 0", NAN, 1);
    t("10 nCr 3", 120, 1); t("ncr(10,3)", 120, 1); t("5 nPr 2", 20, 1); t("52 nCr 5", 2598960, 1);
    t("gcd(12,18)", 6, 1); t("12 gcd 18", 6, 1); t("4 lcm 6", 12, 1); t("lcm(0,5)", 0, 1);
    t("3 root 27", 3, 1); t("3 root -27", -3, 1); t("2 root -4", NAN, 1); t("2 root 16", 4, 1);
    t("6 and 3", 2, 1); t("5 xor 1", 4, 1); t("5 or 2", 7, 1); t("1 shl 4", 16, 1);
    t("256 shr 4", 16, 1); t("1 or 2 and 3", 3, 1); t("1+1 shl 2", 8, 1); t("1.5 and 1", NAN, 1);
    t("2pi", 2 * M_PI, 1); t("2(3+4)", 14, 1); t("(2)(3)", 6, 1); t("x*2", 10, 1); t("2x+y", 13, 1);
    t("ans+1", 8, 1); t("(e)3", 3 * M_E, 1); t("3(e)2", 6 * M_E, 1); t("3(e)2", 6 * M_E, 1);
    t("2(e)", 2 * M_E, 1); t("rand", 0.25, 1);
    t("1e3+1", 1001, 1); t("1.5e-3", 0.0015, 1); t("2e", 2 * M_E, 1); t("1e+20", 1e20, 1);
    t("sqrt(16)", 4, 1); t("sqrt(-1)", NAN, 1); t("ln(e)", 1, 1); t("log(1000)", 3, 1);
    t("sinh(0)", 0, 1); t("cosh(0)", 1, 1); t("abs(-3)", 3, 1); t("floor(-2.5)", -3, 1); t("ceil(2.1)", 3, 1);
    t("1/0", NAN, 1); t("", NAN, 1); t("2+", NAN, 1); t("(2", NAN, 1); t("2)", NAN, 1);
    t("foo", NAN, 1); t("foo(2)", NAN, 1); t("sin", NAN, 1); t("2 3", 6, 1); t("1,2", NAN, 1);
    t(".5+.5", 1, 1); t(".", NAN, 1); t("2*(3+4)^2", 98, 1); t("2^0.5", sqrt(2), 1);
    t("  2 +  3 ", 5, 1); t("SIN(30)", 0.5, 1); t("5 MOD 3", 2, 1);

    // Chuqur ichma-ich qavslar: qulamasligi kerak (stack overflow yo'q), NAN qaytaradi.
    { static char par[1200]; memset(par, '(', 300); par[300] = '1'; memset(par + 301, ')', 300); par[601] = 0; t(par, NAN, 1); }
    { static char mn[1200]; memset(mn, '-', 1000); mn[1000] = '1'; mn[1001] = 0; t(mn, NAN, 1); }
    { static char ok[200]; memset(ok, '(', 50); ok[50] = '1'; memset(ok + 51, ')', 50); ok[101] = 0; t(ok, 1, 1); }
    { static char longnum[200]; memset(longnum, '1', 150); longnum[150] = 0; t(longnum, NAN, 1); }

    printf(fails ? "%d FAILED\n" : "all passed\n", fails);
    return fails ? 1 : 0;
}
