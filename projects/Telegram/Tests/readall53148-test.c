#include "TG48ReadPolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    assert(TG48HistoryConfirmed(100,10,100,5));
    assert(TG48HistoryConfirmed(100,10,110,1));
    assert(!TG48HistoryConfirmed(100,10,99,1));
    assert(!TG48HistoryConfirmed(0,10,0,10));
    assert(TG48HistoryConfirmed(100,10,0,0));
    assert(TG48HistoryConfirmed(100,0,0,10));
    assert(TG48MarkConfirmed(false,true));
    assert(TG48MarkConfirmed(true,false));
    assert(!TG48MarkConfirmed(true,true));
    puts("readall53148-test PASS");return 0;
}
