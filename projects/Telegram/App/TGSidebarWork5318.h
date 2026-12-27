#ifndef TG_SIDEBAR_WORK_5318_H
#define TG_SIDEBAR_WORK_5318_H
#include <stdbool.h>
#include <stddef.h>
/* Main-thread revisions only; worker results can commit only for the current snapshot. */
static inline bool TG18SearchNeedsWork(bool applied,size_t appliedRevision,size_t currentRevision){return !applied||appliedRevision!=currentRevision;}
static inline bool TG18SnapshotCurrent(size_t generation,size_t currentGeneration,size_t revision,size_t currentRevision){return generation==currentGeneration&&revision==currentRevision;}
#endif
