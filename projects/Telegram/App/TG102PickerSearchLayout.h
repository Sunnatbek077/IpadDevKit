#ifndef TG102_PICKER_SEARCH_LAYOUT_H
#define TG102_PICKER_SEARCH_LAYOUT_H
/* UIKit-independent sizing rules; all dimensions are points. */
typedef struct {
    double modeX, modeWidth, actionX, actionWidth, searchX, searchWidth;
    double titleX, titleWidth, rowX, rowWidth, submitWidth, fieldX, fieldWidth, clearX, clearWidth;
} TG102PickerSearchLayout;
static inline double TG102Min(double a,double b){return a<b?a:b;}
static inline double TG102Max(double a,double b){return a>b?a:b;}
static inline TG102PickerSearchLayout TG102PickerSearchLayoutForWidth(double width,int hasAction){
    TG102PickerSearchLayout l={0};
    width=TG102Max(0,width);
    l.searchWidth=TG102Min(44,width);l.searchX=width-l.searchWidth;
    l.modeX=TG102Min(8,l.searchX);
    l.actionWidth=hasAction?TG102Min(64,TG102Max(0,l.searchX-l.modeX-92)):0;
    l.actionX=l.searchX-l.actionWidth;
    l.modeWidth=TG102Min(TG102Max(112,width*.37),TG102Min(160,TG102Max(0,l.actionX-l.modeX)));
    l.titleX=l.modeX+l.modeWidth+TG102Min(8,TG102Max(0,l.actionX-l.modeX-l.modeWidth));
    l.titleWidth=TG102Max(0,l.actionX-l.titleX-4);
    l.rowX=TG102Min(8,width*.5);l.rowWidth=width-2*l.rowX;
    l.submitWidth=TG102Min(40,l.rowWidth*.25);l.clearWidth=TG102Min(44,l.rowWidth*.25);
    l.fieldX=l.submitWidth;l.clearX=l.rowWidth-l.clearWidth;l.fieldWidth=TG102Max(0,l.clearX-l.fieldX);
    return l;
}
#endif
