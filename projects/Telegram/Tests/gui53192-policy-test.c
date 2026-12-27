#include "TG92UsernamePolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
 assert(TG92UsernameSyntax("abc_1",5));
 assert(!TG92UsernameSyntax("abcd",4));
 assert(!TG92UsernameSyntax("ab cd",5));
 assert(!TG92UsernameSyntax("ab@cd",5));
 assert(!TG92UsernameSyntax("abcdef",33));
 assert(!TG92UsernameCanSave(1,0,1,1,0,0));
 assert(!TG92UsernameCanSave(1,0,1,1,1,1));
 assert(!TG92UsernameCanSave(0,0,1,1,1,0));
 assert(!TG92UsernameCanSave(1,1,0,0,0,0));
 assert(TG92UsernameCanSave(1,1,1,0,0,0));
 assert(TG92UsernameCanSave(1,0,1,1,1,0));
 puts("gui53192-policy-test PASS (username syntax, stale result, busy and remove gating)");
 return 0;
}
