#import <Foundation/Foundation.h>
dispatch_queue_t TGNetworkQueue(void);

// Submit background reads one at a time; interactive sends bypass the backlog.
void TGNetworkBackground(dispatch_block_t work);
void TGNetworkUrgent(dispatch_block_t work);
// Read-only update polling may yield its socket to a waiting send.
BOOL TGNetworkUrgentPending(void);

// Worker thread only; not main or the serial transport queue.
void TG53BackgroundSync(dispatch_block_t work);
