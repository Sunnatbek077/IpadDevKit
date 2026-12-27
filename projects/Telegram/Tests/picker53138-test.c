#include "TG38Stripped.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 uint8_t in[]={1,30,50,1,2,3,4};uint8_t out[4718]={0};
 size_t n=TG38ExpandStripped(in,sizeof(in),out,sizeof(out));
 assert(n==sizeof(in)+622&&out[164]==30&&out[166]==50);
 assert(!memcmp(out+623,in+3,sizeof(in)-3)&&out[n-2]==0xff&&out[n-1]==0xd9);
 assert(!TG38ExpandStripped(in,3,out,sizeof(out)));assert(!TG38ExpandStripped(in,sizeof(in),out,n-1));
 in[0]=2;assert(!TG38ExpandStripped(in,sizeof(in),out,sizeof(out)));in[0]=1;in[1]=0;assert(!TG38ExpandStripped(in,sizeof(in),out,sizeof(out)));
 assert(!TG38ExpandStripped(NULL,8,out,sizeof(out)));
 puts("picker53138-test PASS (stripped JPEG framing, bounds, dimensions)");return 0;
}
