#ifndef TG_BOT_UX_H
#define TG_BOT_UX_H
#include <stdbool.h>
#include <stddef.h>
#include <string.h>
/* Only a command at the beginning of the entire composer is eligible. */
static inline bool TGBotCommandPrefixValid(const char *s,size_t n){
    if(!s||n<1||n>33||s[0]!='/')return false;
    for(size_t i=1;i<n;i++){unsigned char c=(unsigned char)s[i];if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='_'))return false;}
    return true;
}
/* command is the server name without '/', prefix includes '/'. ASCII only. */
static inline bool TGBotCommandMatches(const char *command,const char *prefix){
    if(!command||!prefix||!TGBotCommandPrefixValid(prefix,strlen(prefix)))return false;
    size_t n=strlen(command),k=strlen(prefix)-1;if(!n||n>32||k>n)return false;
    for(size_t i=0;i<k;i++){unsigned char a=(unsigned char)command[i],b=(unsigned char)prefix[i+1];if(a>='A'&&a<='Z')a=(unsigned char)(a+'a'-'A');if(b>='A'&&b<='Z')b=(unsigned char)(b+'a'-'A');if(a!=b)return false;}
    return true;
}
static inline bool TGBotExplicitBlocked(const char *s){return s&&strcmp(s,"YOU_BLOCKED_USER")==0;}
#endif
