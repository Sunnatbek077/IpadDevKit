#include <assert.h>
#include <stdio.h>
#include "TGKeyboardWork.h"
int main(void){
 assert(TGKeyboardTargetY(100,1000,500,0,0,1)==500);
 assert(TGKeyboardTargetY(100,1000,300,0,0,1)==700);
 assert(TGKeyboardTargetY(100,1000,300,0,0,0)==100);
 assert(TGKeyboardTargetY(700,1000,500,0,0,0)==500);
 assert(TGKeyboardTargetY(-20,100,500,20,0,1)==-20);
 assert(TGKeyboardTargetY(-90,1000,500,20,10,0)==-20);
 assert(TGKeyboardTargetY(100,1000,500,20,10,1)==510);
 puts("keyboard-work: PASS (scroll anchor, viewport, insets)");return 0;
}
