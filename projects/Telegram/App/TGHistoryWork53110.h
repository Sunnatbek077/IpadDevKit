#ifndef TG_HISTORY_WORK_53110_H
#define TG_HISTORY_WORK_53110_H
#include <stddef.h>
#include <math.h>
/* Soft work budget: stop between rows, never approximate or interrupt one row. */
static inline int TG110ShouldYield(size_t rows, double elapsedMS) {
    return rows >= 8 || elapsedMS >= 4.0;
}
/* Only bypass scrollToRow when UIKit already reports the prepared exact size. */
static inline int TG110CanDirectScroll(double prepared, double content, double viewport) {
    return isfinite(prepared) && isfinite(content) && isfinite(viewport) &&
        prepared > 0 && content > 0 && viewport > 0 && fabs(prepared-content) <= 1.0;
}
#endif
