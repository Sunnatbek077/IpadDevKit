#include "pq.h"

static uint64_t gcd64(uint64_t a, uint64_t b)
{
    while (b) {
        uint64_t t = a % b;
        a = b;
        b = t;
    }

    return a;
}

static uint64_t addmod(
    uint64_t a, uint64_t b, uint64_t m
)
{
    return a >= m - b ?
           a - (m - b) : a + b;
}

static uint64_t mulmod(
    uint64_t a, uint64_t b, uint64_t m
)
{
#if defined(__SIZEOF_INT128__)
    return (uint64_t)(
        ((__uint128_t)a * b) % m
    );
#else
    uint64_t r = 0;

    a %= m;

    while (b) {
        if (b & 1)
            r = addmod(r, a, m);

        b >>= 1;

        if (b)
            a = addmod(a, a, m);
    }

    return r;
#endif
}

static uint64_t powmod(
    uint64_t a, uint64_t b, uint64_t m
)
{
    uint64_t r = 1;

    a %= m;

    while (b) {
        if (b & 1)
            r = mulmod(r, a, m);

        b >>= 1;

        if (b)
            a = mulmod(a, a, m);
    }

    return r;
}

static bool is_prime(uint64_t n)
{
    static const uint32_t small[] = {
        2, 3, 5, 7, 11, 13, 17,
        19, 23, 29, 31, 37
    };

    if (n < 2)
        return false;

    for (size_t i = 0;
         i < sizeof(small)/sizeof(small[0]);
         i++) {

        if (n == small[i])
            return true;

        if (n % small[i] == 0)
            return false;
    }

    static const uint64_t bases[] = {
        2, 325, 9375, 28178,
        450775, 9780504, 1795265022
    };

    uint64_t d = n - 1;
    unsigned s = 0;

    while (!(d & 1)) {
        d >>= 1;
        s++;
    }

    for (size_t i = 0;
         i < sizeof(bases)/sizeof(bases[0]);
         i++) {

        uint64_t a = bases[i] % n;

        if (!a)
            continue;

        uint64_t x = powmod(a, d, n);

        if (x == 1 || x == n - 1)
            continue;

        bool passed = false;

        for (unsigned j = 1; j < s; j++) {
            x = mulmod(x, x, n);

            if (x == n - 1) {
                passed = true;
                break;
            }
        }

        if (!passed)
            return false;
    }

    return true;
}

static uint64_t rho_step(
    uint64_t x, uint64_t c, uint64_t n
)
{
    return addmod(mulmod(x, x, n), c, n);
}

static uint64_t pollard_rho(uint64_t n)
{
    for (uint64_t attempt = 1;
         attempt <= 12;
         attempt++) {

        uint64_t c = attempt % n;
        uint64_t x = (attempt + 2) % n;
        uint64_t y = x;
        uint64_t d = 1;

        for (unsigned i = 0;
             i < 300000 && d == 1;
             i++) {

            x = rho_step(x, c, n);

            y = rho_step(
                rho_step(y, c, n), c, n
            );

            uint64_t diff =
                x > y ? x - y : y - x;

            d = gcd64(diff, n);
        }

        if (d > 1 && d < n)
            return d;
    }

    return 0;
}

bool tg_pq_factor(
    uint64_t pq,
    uint64_t *p,
    uint64_t *q
)
{
    if (!p || !q ||
        pq < 15 ||
        pq > INT64_MAX ||
        !(pq & 1) ||
        is_prime(pq))
        return false;

    uint64_t a = pollard_rho(pq);

    if (a <= 1 || pq % a != 0)
        return false;

    uint64_t b = pq / a;

    if (a > b) {
        uint64_t tmp = a;
        a = b;
        b = tmp;
    }

    if (a == b ||
        !is_prime(a) ||
        !is_prime(b))
        return false;

    *p = a;
    *q = b;

    return true;
}

bool tg_pq_decode(
    const uint8_t *data,
    size_t size,
    uint64_t *out
)
{
    if (!data || !out ||
        size == 0 || size > 8)
        return false;

    uint64_t value = 0;

    for (size_t i = 0; i < size; i++)
        value = (value << 8) | data[i];

    *out = value;

    return true;
}
