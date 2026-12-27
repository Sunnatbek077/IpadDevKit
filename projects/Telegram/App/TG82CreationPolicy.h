#ifndef TG82_CREATION_POLICY_H
#define TG82_CREATION_POLICY_H
#include <stddef.h>
static inline int TG82UsernameValid(const char *s,size_t n){
    if(!s||n<5||n>32)return 0;
    unsigned char c=(unsigned char)s[0];if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')))return 0;
    for(size_t i=1;i<n;i++){c=(unsigned char)s[i];if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='_'))return 0;}
    return s[n-1]!='_';
}
#endif
