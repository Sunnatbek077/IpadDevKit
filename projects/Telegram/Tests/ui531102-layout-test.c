#include <assert.h>
#include <stdio.h>
#include "../App/TG102PickerSearchLayout.h"
int main(void){
    for(int w=0;w<=2048;w++){
        for(int action=0;action<=1;action++){
            TG102PickerSearchLayout l=TG102PickerSearchLayoutForWidth(w,action);
            assert(l.modeWidth>=0&&l.actionWidth>=0&&l.searchWidth>=0);
            assert(l.modeX+l.modeWidth<=l.actionX+0.0001);
            assert(l.actionX+l.actionWidth<=l.searchX+0.0001);
            assert(l.searchX+l.searchWidth<=w+0.0001);
            assert(l.titleWidth>=0&&l.titleX+l.titleWidth<=l.actionX+0.0001);
            assert(l.rowWidth>=0&&l.fieldWidth>=0&&l.fieldX+l.fieldWidth<=l.clearX+0.0001);
            assert(l.clearX+l.clearWidth<=l.rowWidth+0.0001);
            if(w>=320){
                assert(l.searchWidth==44&&l.modeWidth>=112);
                if(action)assert(l.actionWidth==64);
                assert(l.fieldWidth>=220);
            }
        }
    }
    puts("ui531102-layout-test PASS (4098 width/mode cases, no overlap, 44pt search hit area)");
    return 0;
}
