#ifndef TG29_READ_POLICY_H
#define TG29_READ_POLICY_H
#include <stdint.h>
#include <stdbool.h>
/* A read snapshot never clears a message newer than the snapshot. */
static inline bool TG29VisualReadCovers(bool pending,uint32_t snapshot,uint32_t current){
    return pending && current<=snapshot;
}
static inline uint32_t TG29ReadWatermark(uint32_t confirmed,uint32_t requested){
    return confirmed>requested?confirmed:requested;
}
static inline bool TG29ReadNeedsHistory(uint32_t top,uint32_t unread){
    return top!=0 && unread!=0;
}
#endif
