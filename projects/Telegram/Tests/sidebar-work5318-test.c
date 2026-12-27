#include <assert.h>
#include <stdio.h>
#include "TGSidebarWork5318.h"
int main(void){
 assert(TG18SearchNeedsWork(false,0,0));
 assert(!TG18SearchNeedsWork(true,1,1));
 assert(TG18SearchNeedsWork(true,1,2));
 assert(TG18SnapshotCurrent(1,1,9,9));
 assert(!TG18SnapshotCurrent(1,2,9,9)); /* input/clear */
 assert(!TG18SnapshotCurrent(1,1,9,10)); /* data or global result */
 assert(!TG18SnapshotCurrent(1,2,9,10));
 puts("sidebar-work5318-test PASS (revision gates only)");return 0;
}
