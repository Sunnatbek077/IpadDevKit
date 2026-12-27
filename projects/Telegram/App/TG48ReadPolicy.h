#ifndef TG48_READ_POLICY_H
#define TG48_READ_POLICY_H
#include <stdint.h>
#include <stdbool.h>
/* A server-confirmed read through the original snapshot is sufficient even
 * when newer messages have arrived. A zero watermark is not confirmation. */
static inline bool TG48HistoryConfirmed(uint32_t snapshot,uint32_t originalUnread,uint32_t serverRead,uint32_t serverUnread) {
    return !originalUnread || !serverUnread || (snapshot && serverRead>=snapshot);
}
static inline bool TG48MarkConfirmed(bool originallyMarked,bool serverMarked) {
    return !originallyMarked || !serverMarked;
}
#endif
