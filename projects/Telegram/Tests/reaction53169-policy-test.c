#include "TG69ReactionPolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    for(int m=0;m<2;m++)for(int a=0;a<2;a++)for(int l=0;l<2;l++)for(int r=0;r<2;r++)for(int p=0;p<2;p++){
        int expected=m&&a&&l&&(r||p);
        assert(TG69ReactionMayPlay(m,a,l,r,p)==expected);
    }
    /* Same cached document repeated across posts: only the touched view plays. */
    for(int i=0;i<20;i++)assert(TG69ReactionMayPlay(1,1,i==5,1,0)==(i==5));
    assert(!TG69ReactionMayPlay(1,1,1,0,0)); /* finished one-shot */
    assert(!TG69ReactionMayPlay(1,1,0,0,1)); /* previous tap canceled */
    puts("reaction53169-policy-test PASS (idle, explicit tap, one-shot finish, supersession, reduced motion)");
}
