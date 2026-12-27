// CalcCore.h - hisoblash yadrosi (oddiy C, UIKit ga bog'liq emas).
// Ifodani ASCII satr sifatida oladi: + - * / ^ ! % ( ) , sonlar, funksiyalar va
// so'z operatorlari (mod, nCr, nPr, gcd, lcm, root, and, or, xor, shl, shr).
//
// Ustuvorlik (pastdan yuqoriga):
//   or xor  <  and  <  shl shr  <  + -  <  * / mod nCr nPr gcd lcm root (va yashirin ko'paytirish)
//   <  unar + -  <  ^ (o'ngdan chapga)  <  ! %  <  son, konstanta, funksiya, ( )

#ifndef CALC_CORE_H
#define CALC_CORE_H

#include <math.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif
#ifndef M_E
#define M_E 2.71828182845904523536
#endif

#define CC_MAX_DEPTH 400

typedef struct {
    const char *s;
    int pos;
    int err;
    int depth;
    int degrees;
    double ans, x, y, rnd;
} CalcCtx;

static double cc_or(CalcCtx *c);
static double cc_unary(CalcCtx *c);
static double cc_power(CalcCtx *c);

static void cc_skip(CalcCtx *c) {
    while (c->s[c->pos] == ' ' || c->s[c->pos] == '\t') c->pos++;
}

static int cc_peekch(CalcCtx *c) {
    cc_skip(c);
    return (unsigned char)c->s[c->pos];
}

static int cc_eat(CalcCtx *c, char ch) {
    if (cc_peekch(c) == (unsigned char)ch) { c->pos++; return 1; }
    return 0;
}

static double cc_fail(CalcCtx *c) {
    c->err = 1;
    return NAN;
}

// Harflardan iborat so'zni (kichik harfda) o'qiydi, surmaydi. Uzunligini qaytaradi.
static int cc_peekword(CalcCtx *c, char *buf, int cap) {
    cc_skip(c);
    int i = 0, p = c->pos;
    while (isalpha((unsigned char)c->s[p]) && i < cap - 1) {
        buf[i++] = (char)tolower((unsigned char)c->s[p]);
        p++;
    }
    buf[i] = 0;
    return i;
}

static int cc_accept_word(CalcCtx *c, const char *word) {
    char w[16];
    int n = cc_peekword(c, w, 16);
    if (n > 0 && strcmp(w, word) == 0) { c->pos += n; return 1; }
    return 0;
}

static int cc_is_term_infix(const char *w) {
    return !strcmp(w, "mod") || !strcmp(w, "ncr") || !strcmp(w, "npr") ||
           !strcmp(w, "gcd") || !strcmp(w, "lcm") || !strcmp(w, "root");
}

static int cc_is_bit_word(const char *w) {
    return !strcmp(w, "and") || !strcmp(w, "or") || !strcmp(w, "xor") ||
           !strcmp(w, "shl") || !strcmp(w, "shr");
}

static int cc_is_constant(const char *w) {
    return !strcmp(w, "pi") || !strcmp(w, "e") || !strcmp(w, "ans") ||
           !strcmp(w, "x") || !strcmp(w, "y") || !strcmp(w, "rand");
}

static int cc_toint(double v, long long *out) {
    if (!isfinite(v) || fabs(v) > 9007199254740992.0 || v != floor(v)) return 0;
    *out = (long long)v;
    return 1;
}

static double cc_floormod(double a, double b) {
    if (b == 0.0) return NAN;
    double r = fmod(a, b);
    if (r != 0.0 && ((r < 0.0) != (b < 0.0))) r += b;
    return r;
}

static double cc_fact(double v) {
    long long n;
    if (!cc_toint(v, &n) || n < 0 || n > 170) return NAN;
    double r = 1.0;
    for (long long i = 2; i <= n; i++) r *= (double)i;
    return r;
}

static double cc_gcd(double a, double b) {
    long long x, y;
    if (!cc_toint(a, &x) || !cc_toint(b, &y)) return NAN;
    if (x < 0) x = -x;
    if (y < 0) y = -y;
    while (y != 0) { long long t = x % y; x = y; y = t; }
    return (double)x;
}

static double cc_lcm(double a, double b) {
    long long x, y;
    if (!cc_toint(a, &x) || !cc_toint(b, &y)) return NAN;
    if (x == 0 || y == 0) return 0.0;
    if (x < 0) x = -x;
    if (y < 0) y = -y;
    double g = cc_gcd((double)x, (double)y);
    return ((double)x / g) * (double)y;
}

static double cc_ncr(double a, double b) {
    long long n, k;
    if (!cc_toint(a, &n) || !cc_toint(b, &k) || n < 0 || k < 0) return NAN;
    if (k > n) return 0.0;
    if (k > n - k) k = n - k;
    if (k > 100000) return NAN;
    double r = 1.0;
    for (long long i = 1; i <= k; i++) {
        r = r * (double)(n - k + i) / (double)i;
        if (isinf(r)) return r;
    }
    return floor(r + 0.5);
}

static double cc_npr(double a, double b) {
    long long n, k;
    if (!cc_toint(a, &n) || !cc_toint(b, &k) || n < 0 || k < 0) return NAN;
    if (k > n) return 0.0;
    if (k > 100000) return NAN;
    double r = 1.0;
    for (long long i = 0; i < k; i++) {
        r *= (double)(n - i);
        if (isinf(r)) return r;
    }
    return r;
}

// n root x  =  x ning n-darajali ildizi (manfiy x faqat toq butun n uchun).
static double cc_root(double n, double x) {
    if (n == 0.0 || isnan(n) || isnan(x)) return NAN;
    if (n == 3.0) return cbrt(x);
    if (x >= 0.0) return pow(x, 1.0 / n);
    long long k;
    if (!cc_toint(n, &k) || (k % 2) == 0) return NAN;
    return -pow(-x, 1.0 / n);
}

static double cc_bitop(const char *w, double a, double b) {
    long long x, y;
    if (!cc_toint(a, &x) || !cc_toint(b, &y)) return NAN;
    if (!strcmp(w, "and")) return (double)(x & y);
    if (!strcmp(w, "or"))  return (double)(x | y);
    if (!strcmp(w, "xor")) return (double)(x ^ y);
    if (y < 0 || y > 62) return NAN;
    if (!strcmp(w, "shl")) return (double)(long long)((unsigned long long)x << y);
    if (!strcmp(w, "shr")) return (double)(x >> y);
    return NAN;
}

static double cc_apply2(const char *w, double a, double b) {
    if (!strcmp(w, "mod")) return cc_floormod(a, b);
    if (!strcmp(w, "ncr")) return cc_ncr(a, b);
    if (!strcmp(w, "npr")) return cc_npr(a, b);
    if (!strcmp(w, "gcd")) return cc_gcd(a, b);
    if (!strcmp(w, "lcm")) return cc_lcm(a, b);
    if (!strcmp(w, "root")) return cc_root(a, b);
    return NAN;
}

// Funksiya argumentlari soni: 0 - noma'lum, 1 yoki 2.
static int cc_arity(const char *w) {
    static const char *one[] = {"sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh", "tanh",
                                "ln", "log", "sqrt", "cbrt", "abs", "floor", "ceil", "round", "exp", "fact", NULL};
    for (int i = 0; one[i]; i++) if (!strcmp(w, one[i])) return 1;
    if (cc_is_term_infix(w)) return 2;
    return 0;
}

static double cc_apply1(CalcCtx *c, const char *w, double v) {
    double k = c->degrees ? M_PI / 180.0 : 1.0;
    if (!strcmp(w, "sin")) return sin(v * k);
    if (!strcmp(w, "cos")) return cos(v * k);
    if (!strcmp(w, "tan")) return tan(v * k);
    if (!strcmp(w, "asin")) return asin(v) / k;
    if (!strcmp(w, "acos")) return acos(v) / k;
    if (!strcmp(w, "atan")) return atan(v) / k;
    if (!strcmp(w, "sinh")) return sinh(v);
    if (!strcmp(w, "cosh")) return cosh(v);
    if (!strcmp(w, "tanh")) return tanh(v);
    if (!strcmp(w, "ln")) return v <= 0.0 ? NAN : log(v);
    if (!strcmp(w, "log")) return v <= 0.0 ? NAN : log10(v);
    if (!strcmp(w, "sqrt")) return v < 0.0 ? NAN : sqrt(v);
    if (!strcmp(w, "cbrt")) return cbrt(v);
    if (!strcmp(w, "abs")) return fabs(v);
    if (!strcmp(w, "floor")) return floor(v);
    if (!strcmp(w, "ceil")) return ceil(v);
    if (!strcmp(w, "round")) return round(v);
    if (!strcmp(w, "exp")) return exp(v);
    if (!strcmp(w, "fact")) return cc_fact(v);
    return NAN;
}

static double cc_number(CalcCtx *c) {
    const char *s = c->s;
    int start = c->pos, p = start, digits = 0;
    while (isdigit((unsigned char)s[p])) { p++; digits++; }
    if (s[p] == '.') {
        p++;
        while (isdigit((unsigned char)s[p])) { p++; digits++; }
    }
    if (digits == 0) return cc_fail(c);
    // Daraja faqat "e" dan keyin raqam kelsa (ixtiyoriy +/-): "2e" = 2*e, "2e3" = 2000.
    if (s[p] == 'e' || s[p] == 'E') {
        int q = p + 1;
        if (s[q] == '+' || s[q] == '-') q++;
        if (isdigit((unsigned char)s[q])) {
            while (isdigit((unsigned char)s[q])) q++;
            p = q;
        }
    }
    int len = p - start;
    if (len >= 63) return cc_fail(c);
    char buf[64];
    memcpy(buf, s + start, (size_t)len);
    buf[len] = 0;
    c->pos = p;
    return strtod(buf, NULL);
}

static double cc_word(CalcCtx *c) {
    char w[16];
    int n = cc_peekword(c, w, 16);
    if (n <= 0 || n >= 15) return cc_fail(c);
    c->pos += n;
    if (cc_is_constant(w)) {
        if (!strcmp(w, "pi")) return M_PI;
        if (!strcmp(w, "e")) return M_E;
        if (!strcmp(w, "ans")) return c->ans;
        if (!strcmp(w, "x")) return c->x;
        if (!strcmp(w, "y")) return c->y;
        return c->rnd;
    }
    int arity = cc_arity(w);
    if (arity == 0 || !cc_eat(c, '(')) return cc_fail(c);
    double a = cc_or(c);
    double r;
    if (arity == 2) {
        if (!cc_eat(c, ',')) return cc_fail(c);
        double b = cc_or(c);
        r = cc_apply2(w, a, b);
    } else {
        r = cc_apply1(c, w, a);
    }
    if (!cc_eat(c, ')')) return cc_fail(c);
    return r;
}

static double cc_primary(CalcCtx *c) {
    int ch = cc_peekch(c);
    if (ch == '(') {
        c->pos++;
        if (++c->depth > CC_MAX_DEPTH) { c->depth--; return cc_fail(c); }
        double v = cc_or(c);
        c->depth--;
        if (!cc_eat(c, ')')) return cc_fail(c);
        return v;
    }
    if (isdigit(ch) || ch == '.') return cc_number(c);
    if (isalpha(ch)) return cc_word(c);
    return cc_fail(c);
}

static double cc_postfix(CalcCtx *c) {
    double v = cc_primary(c);
    for (;;) {
        if (c->err) return NAN;
        int ch = cc_peekch(c);
        if (ch == '!') { c->pos++; v = cc_fact(v); }
        else if (ch == '%') { c->pos++; v /= 100.0; }
        else break;
    }
    return v;
}

static double cc_power(CalcCtx *c) {
    double base = cc_postfix(c);
    if (c->err) return NAN;
    if (cc_peekch(c) == '^') {
        c->pos++;
        double e = cc_unary(c);   // 2^-1 va 2^3^2 (o'ngdan chapga) uchun
        return pow(base, e);
    }
    return base;
}

static double cc_unary(CalcCtx *c) {
    if (++c->depth > CC_MAX_DEPTH) { c->depth--; return cc_fail(c); }
    double v;
    int ch = cc_peekch(c);
    if (ch == '-') { c->pos++; v = -cc_unary(c); }
    else if (ch == '+') { c->pos++; v = cc_unary(c); }
    else v = cc_power(c);
    c->depth--;
    return v;
}

static double cc_term(CalcCtx *c) {
    double v = cc_unary(c);
    for (;;) {
        if (c->err) return NAN;
        int ch = cc_peekch(c);
        if (ch == '*') {
            c->pos++;
            v *= cc_unary(c);
        } else if (ch == '/') {
            c->pos++;
            double d = cc_unary(c);
            v = (d == 0.0) ? NAN : v / d;
        } else if (isalpha(ch)) {
            char w[16];
            int n = cc_peekword(c, w, 16);
            if (cc_is_term_infix(w)) {
                c->pos += n;
                double r = cc_unary(c);
                v = cc_apply2(w, v, r);
            } else if (cc_is_bit_word(w)) {
                break;
            } else {
                v *= cc_power(c);          // yashirin ko'paytirish: 2pi, 2x, (e)pi
            }
        } else if (isdigit(ch) || ch == '.' || ch == '(') {
            v *= cc_power(c);              // 2(3+4), (2)(3), (e)3
        } else {
            break;
        }
    }
    return v;
}

static double cc_add(CalcCtx *c) {
    double v = cc_term(c);
    for (;;) {
        if (c->err) return NAN;
        int ch = cc_peekch(c);
        if (ch == '+') { c->pos++; v += cc_term(c); }
        else if (ch == '-') { c->pos++; v -= cc_term(c); }
        else break;
    }
    return v;
}

static double cc_shift(CalcCtx *c) {
    double v = cc_add(c);
    for (;;) {
        if (c->err) return NAN;
        if (cc_accept_word(c, "shl")) v = cc_bitop("shl", v, cc_add(c));
        else if (cc_accept_word(c, "shr")) v = cc_bitop("shr", v, cc_add(c));
        else break;
    }
    return v;
}

static double cc_and(CalcCtx *c) {
    double v = cc_shift(c);
    while (!c->err && cc_accept_word(c, "and")) v = cc_bitop("and", v, cc_shift(c));
    return c->err ? NAN : v;
}

static double cc_or(CalcCtx *c) {
    double v = cc_and(c);
    for (;;) {
        if (c->err) return NAN;
        if (cc_accept_word(c, "or")) v = cc_bitop("or", v, cc_and(c));
        else if (cc_accept_word(c, "xor")) v = cc_bitop("xor", v, cc_and(c));
        else break;
    }
    return v;
}

// Ifodani hisoblaydi. Xato yoki tugallanmagan ifodada NAN qaytaradi.
static double calc_eval(const char *expr, CalcCtx *c) {
    c->s = expr ? expr : "";
    c->pos = 0;
    c->err = 0;
    c->depth = 0;
    double v = cc_or(c);
    if (c->err) return NAN;
    cc_skip(c);
    if (c->s[c->pos] != 0) return NAN;
    return v;
}

#endif
