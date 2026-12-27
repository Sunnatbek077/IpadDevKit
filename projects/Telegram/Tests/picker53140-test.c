#include "TGPickerWindow53140.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 for(size_t n=0;n<12;n++)assert(TG40AllowLookahead(n)==(n<8));
 TG40Range a=TG40Lookahead(1000,200,1),b=TG40Lookahead(1000,200,-1),c=TG40Lookahead(0,200,1);
 assert(a.start==950&&a.end==1450);
 assert(b.start==750&&b.end==1250);
 assert(c.start==0&&c.end==450);
 assert(TG40Distance(1210,1000,200,1)<TG40Distance(990,1000,200,1));
 assert(TG40Distance(990,1000,200,-1)<TG40Distance(1210,1000,200,-1));
 assert(TG40Distance(1100,1000,200,1)==0);
 puts("picker53140-test PASS (direction, viewport bounds, speculative admission reserve)");return 0;
}
