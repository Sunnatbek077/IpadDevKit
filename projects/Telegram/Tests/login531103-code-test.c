#include "../App/TG103LoginCodePolicy.h"
#include <assert.h>
#include <string.h>
#include <stdio.h>
int main(void){
 const char *s="1234; 1-2-3-4-5---, 12345678; 111111, 1234567; 123456789"; size_t p=0;char out[8];
 assert(tg103_next_code(s,strlen(s),&p,out)&&!strcmp(out,"12345"));
 assert(tg103_next_code(s,strlen(s),&p,out)&&!strcmp(out,"111111"));
 assert(tg103_next_code(s,strlen(s),&p,out)&&!strcmp(out,"1234567"));
 assert(!tg103_next_code(s,strlen(s),&p,out));
 puts("login531103-code-test PASS (maximal groups, bounds, hyphens)");
}
