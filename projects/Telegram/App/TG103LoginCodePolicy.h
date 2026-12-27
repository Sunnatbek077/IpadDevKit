#ifndef TG103_LOGIN_CODE_POLICY_H
#define TG103_LOGIN_CODE_POLICY_H
#include <stddef.h>
#include <stdbool.h>
static inline bool tg103_digit(char c){return c>='0'&&c<='9';}
/* Return next maximal numeric/hyphen sequence of exactly 5..7 digits.
 * Caller provides 8-byte output and bounds the input. */
static inline bool tg103_next_code(const char *input,size_t size,size_t *cursor,char out[8]){
 if(!input||!cursor||!out)return false;
 size_t i=*cursor;
 while(i<size){
  if(!tg103_digit(input[i])){i++;continue;}
  size_t n=0;
  do{if(tg103_digit(input[i])){if(n<7)out[n]=input[i];n++;}i++;}while(i<size&&(tg103_digit(input[i])||input[i]=='-'));
  if(n>=5&&n<=7){out[n]=0;*cursor=i;return true;}
 }
 *cursor=i;out[0]=0;return false;
}
#endif
