#ifndef TG_FOLDER_PRESENTATION_H
#define TG_FOLDER_PRESENTATION_H
#include <stdbool.h>
#include <stdint.h>
static inline bool TGOFolderBadgeOverflow(uint64_t count){return count>99;}
static inline double TGOFolderClampOffset(double previous,double content,double viewport){double maximum=content>viewport?content-viewport:0;return previous<0?0:previous>maximum?maximum:previous;}
#endif
