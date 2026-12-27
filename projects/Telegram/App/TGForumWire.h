#ifndef TG_FORUM_WIRE_H
#define TG_FORUM_WIRE_H
#include "tl.h"
static inline bool TGForumListStart(TLWriter *w){return tl_write_u32(w,0x3ba47bffu)&&tl_write_u32(w,0);}
static inline bool TGForumListEnd(TLWriter *w,uint32_t date,uint32_t mid,uint32_t topic){return tl_write_u32(w,date)&&tl_write_u32(w,mid)&&tl_write_u32(w,topic)&&tl_write_u32(w,50);}
static inline bool TGForumHistoryStart(TLWriter *w){return tl_write_u32(w,584962828u);}
static inline bool TGForumHistoryEnd(TLWriter *w,uint32_t topic,uint32_t before){return topic&&tl_write_u32(w,topic)&&tl_write_u32(w,before)&&tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u32(w,30)&&tl_write_u32(w,0)&&tl_write_u32(w,0)&&tl_write_u64(w,0);}
static inline bool TGForumReplyTarget(uint32_t topic,uint32_t reply,uint32_t *replyID,uint32_t *topID){
    if(!topic||!replyID||!topID)return false;
    *replyID=topic==1?reply:(reply?reply:topic);
    *topID=topic!=1&&reply&&reply!=topic?topic:0;
    return true;
}
static inline bool TGForumAcceptMessage(uint32_t topic,uint32_t mid,uint32_t before,uint32_t top,uint32_t reply,bool forumFlag){
    if(!topic||!mid||(before&&mid>=before))return false;
    if(topic==1)return !forumFlag&&(!top||top==1);
    return mid>topic&&(top?top==topic:reply==topic);
}
#endif
