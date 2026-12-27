#include "TGBotUX.h"
#include <assert.h>
#include <stdio.h>
#define GOOD(s) assert(TGBotCommandPrefixValid((s),sizeof(s)-1))
#define BAD(s) assert(!TGBotCommandPrefixValid((s),sizeof(s)-1))
int main(void){
    GOOD("/");GOOD("/start");GOOD("/MY_BOTS2");GOOD("/12345678901234567890123456789012");
    BAD("");BAD("hello");BAD("/start ");BAD("/start arg");BAD("/hi@bot");BAD("/hi\n");BAD("/\xC3\xA9");BAD("/a\0b");BAD("/123456789012345678901234567890123");
    assert(!TGBotCommandPrefixValid(NULL,1));
    assert(TGBotExplicitBlocked("YOU_BLOCKED_USER"));assert(!TGBotExplicitBlocked(NULL));assert(!TGBotExplicitBlocked("USER_IS_BLOCKED"));assert(!TGBotExplicitBlocked("YOU_BLOCKED_USER extra"));
    puts("bot-ux-test: PASS (command prefix and explicit rejection)");return 0;
}
