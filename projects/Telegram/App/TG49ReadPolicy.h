#ifndef TG49_READ_POLICY_H
#define TG49_READ_POLICY_H
#include "TG29ReadPolicy.h"
/* The fallback scan may not re-read peers known at the tap or consume messages
 * that arrived after it. Missing/invalid timestamps fail closed. */
static inline bool TG49MissingPeerEligible(bool known,double topDate,double tapped){
    return !known&&topDate>0&&topDate<=tapped;
}
#endif
