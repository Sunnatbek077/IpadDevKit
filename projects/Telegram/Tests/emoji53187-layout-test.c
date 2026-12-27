#include "TG87EmojiLayout.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 TG87EmojiRect left=TG87EmojiGeometry(12,60,206,88,1,0);
 TG87EmojiRect right=TG87EmojiGeometry(12,60,206,88,1,1);
 TG87EmojiRect normal=TG87EmojiGeometry(12,16,96,88,0,0);
 TG87EmojiRect narrow=TG87EmojiGeometry(12,20,45,88,1,1);
 assert(left.x==12&&left.y==60&&left.side==88);
 assert(right.x==130&&right.y==60&&right.side==88);
 assert(normal.x==16&&normal.y==16&&normal.side==88);
 assert(narrow.x==12&&narrow.y==41.5&&narrow.side==45);
 puts("emoji53187-layout-test PASS (incoming/outgoing reply, standalone, narrow width)");return 0;
}
