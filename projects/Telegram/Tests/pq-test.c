#include <stdio.h>
#include <inttypes.h>
#include <time.h>

#include "pq.h"

#define CHECK(name, condition) do { \
    if (!(condition)) { \
        fprintf(stderr, "[FAIL] %s\n", name); \
        return 1; \
    } \
    printf("[PASS] %s\n", name); \
} while (0)

int main(void)
{
    uint64_t p, q, n;

    printf("===== PQ FACTORIZATION TEST =====\n");
    printf("Architecture: %zu-bit\n", sizeof(void*) * 8);

    CHECK("Small semiprime",
          tg_pq_factor(15, &p, &q)
          && p == 3 && q == 5);

    CHECK("Prime rejected",
          !tg_pq_factor(97, &p, &q));

    CHECK("Repeated prime rejected",
          !tg_pq_factor(49, &p, &q));

    CHECK("Even PQ rejected",
          !tg_pq_factor(100, &p, &q));

    CHECK("Zero rejected",
          !tg_pq_factor(0, &p, &q));

    CHECK("Three-factor number rejected",
          !tg_pq_factor(105, &p, &q));

    CHECK("Oversized PQ rejected",
          !tg_pq_factor(UINT64_MAX, &p, &q));

    const uint8_t bytes[8] = {
        0x29,0x95,0x4c,0x3b,
        0x8d,0xea,0xea,0x13
    };

    CHECK("Big-endian PQ decode",
          tg_pq_decode(bytes, 8, &n)
          && n == UINT64_C(0x29954c3b8deaea13));

    clock_t start = clock();

    CHECK("Real Telegram PQ factorization",
          tg_pq_factor(n, &p, &q));

    CHECK("Factor ordering",
          p < q);

    CHECK("Factor multiplication",
          n % p == 0 && n / p == q);

    double ms =
        1000.0 * (clock() - start)
        / CLOCKS_PER_SEC;

    printf("PQ: %" PRIu64 "\n", n);
    printf("P:  %" PRIu64 "\n", p);
    printf("Q:  %" PRIu64 "\n", q);
    printf("CPU time: %.3f ms\n", ms);

    printf("===== ALL PQ TESTS PASSED =====\n");

    return 0;
}
