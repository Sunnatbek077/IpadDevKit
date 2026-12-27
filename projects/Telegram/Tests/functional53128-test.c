#include "TG28Policy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 assert(TG28DraftMayApply(true,false,false,false));
 assert(TG28DraftMayApply(false,true,false,false));
 assert(TG28DraftMayApply(false,false,true,false));
 assert(!TG28DraftMayApply(false,false,false,false));
 assert(!TG28DraftMayApply(true,true,true,true));
 assert(TG28FolderMayCreate(7,0,1));
 assert(TG28FolderMayCreate(12,16,0));
 assert(!TG28FolderMayCreate(13,1,1));
 assert(!TG28FolderMayCreate(1,0,0));
 assert(!TG28FolderMayCreate(1,32,1));
 assert(TG28FrameNeedsAttention(60,33.3));
 assert(TG28FrameNeedsAttention(54,16.7));
 assert(!TG28FrameNeedsAttention(60,16.8));
 puts("functional53128-test PASS (draft conflict policy, explicit folder creation, frame spike indicator)");
}
