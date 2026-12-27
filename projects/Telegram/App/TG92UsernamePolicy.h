#ifndef TG92_USERNAME_POLICY_H
#define TG92_USERNAME_POLICY_H
#include <stddef.h>
#include <stdbool.h>
static inline bool TG92UsernameSyntax(const char *s,size_t n){
 if(!s||n<5||n>32)return false;
 for(size_t i=0;i<n;i++){unsigned char c=(unsigned char)s[i];if(!((c>='A'&&c<='Z')||(c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='_'))return false;}
 return true;
}
static inline bool TG92UsernameCanSave(bool changed,bool empty,bool hadName,bool available,bool sameChecked,bool busy){
 return changed&&!busy&&(empty?hadName:(available&&sameChecked));
}
#endif
