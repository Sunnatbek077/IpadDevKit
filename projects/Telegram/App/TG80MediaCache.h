#import <UIKit/UIKit.h>
#include "TG80MediaBudget.h"
// Existing renderers keep their key formats and lifecycle; all registered caches share one budget policy.
NSCache *TG80MediaCache(TG80CacheKind kind);
void TG80MediaClearAll(void);
