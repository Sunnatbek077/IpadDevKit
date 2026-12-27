#include "TGBubbleCache53111.h"
#include <assert.h>
#include <stdio.h>
int main(void){assert(TG111BubbleEligible(600,1024,128,128,0));assert(!TG111BubbleEligible(0,1,1,1,0));assert(!TG111BubbleEligible(NAN,1,1,1,0));assert(!TG111BubbleEligible(INFINITY,1,1,1,0));assert(!TG111BubbleEligible(600,1025,1,1,0));assert(!TG111BubbleEligible(600,1,129,1,0));assert(!TG111BubbleEligible(600,1,1,129,0));assert(!TG111BubbleEligible(600,1,1,1,1));puts("bubble-cache53111-test PASS (eligibility only)");}
