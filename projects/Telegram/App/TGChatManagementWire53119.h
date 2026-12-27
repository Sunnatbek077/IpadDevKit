#ifndef TG_CHAT_MANAGEMENT_WIRE_53119
#define TG_CHAT_MANAGEMENT_WIRE_53119
#include "tl.h"
#define TGCM_FOLDER 0x6847d0abu
#define TGCM_FOLDER_PEER 0xfbd2c296u
#define TGCM_PIN 0xa731e257u
#define TGCM_UNREAD 0x8c5006f8u
#define TGCM_DIALOG_PEER 0xfcaafeb7u
#define TGCM_GET_PINNED 0xd6b94df2u
#define TGCM_REORDER 0x3b1adf37u
#define TGCM_PEER_DIALOGS 0xe470bcfdu
#define TGCM_GET_UNREAD 0x21202222u
#define TGCM_CLEAR 0xb08f922au
#define TGCM_CLEAR_CHANNEL 0x9baa9647u
#define TGCM_INPUT_CHANNEL 0xf35aec28u
#define TGCM_CONTACTS 0x5dd69e12u
#define TGCM_IMPORT 0x2c800be5u
#define TGCM_PHONE_CONTACT 0x6a1dc4beu
#define TGCM_ADD 0xd9ba2e54u
#define TGCM_DELETE 0x096a0e00u
#define TGCM_RESOLVE_PHONE 0x8af94344u
#define TGCM_INPUT_USER 0xf21158c6u
static inline bool TGCMFolderHead(TLWriter *w){return tl_write_u32(w,TGCM_FOLDER)&&tl_write_vector(w,1)&&tl_write_u32(w,TGCM_FOLDER_PEER);}
static inline bool TGCMDialogHead(TLWriter *w,uint32_t method,bool enabled){return (method==TGCM_PIN||method==TGCM_UNREAD)&&tl_write_u32(w,method)&&tl_write_u32(w,enabled?1:0)&&tl_write_u32(w,TGCM_DIALOG_PEER);}
static inline bool TGCMClearHead(TLWriter *w,bool channel){return tl_write_u32(w,channel?TGCM_CLEAR_CHANNEL:TGCM_CLEAR)&&tl_write_u32(w,channel?0:1);}
static inline bool TGCMReorderHead(TLWriter *w,uint32_t folder,uint32_t count){return folder<=1&&count>0&&count<=256&&tl_write_u32(w,TGCM_REORDER)&&tl_write_u32(w,0)&&tl_write_u32(w,folder)&&tl_write_vector(w,count);}
static inline bool TGCMInputUser(TLWriter *w,uint64_t id,uint64_t hash){return id&&tl_write_u32(w,TGCM_INPUT_USER)&&tl_write_u64(w,id)&&tl_write_u64(w,hash);}
static inline bool TGCMInputChannel(TLWriter *w,uint64_t id,uint64_t hash){return id&&tl_write_u32(w,TGCM_INPUT_CHANNEL)&&tl_write_u64(w,id)&&tl_write_u64(w,hash);}
static inline bool TGCMImport(TLWriter *w,const char *phone,const char *first,const char *last){return phone&&first&&last&&tl_write_u32(w,TGCM_IMPORT)&&tl_write_vector(w,1)&&tl_write_u32(w,TGCM_PHONE_CONTACT)&&tl_write_u32(w,0)&&tl_write_u64(w,1)&&tl_write_string(w,phone)&&tl_write_string(w,first)&&tl_write_string(w,last);}
#define TG24_LEAVE_CHANNEL 0xf836aa95u
#define TG24_DELETE_CHANNEL 0xc0111fe3u
#define TG24_DELETE_CHAT_USER 0xa2185cabu
#define TG24_DELETE_GROUP 0x5bd0ee50u
#define TG24_INPUT_USER_SELF 0xf7c1b13fu
#define TG24_REPORT_SPAM 0xcf1592dbu
#define TG24_EDIT_BANNED 0x96e6cd81u
#define TG24_BANNED_RIGHTS 0x9f120418u
#define TG24_GET_PARTICIPANTS 0x77ced9d0u
#define TG24_RECENT 0xde3f3c79u
static inline bool TG24GroupAllowed(bool user,bool verified,bool creator,bool left,bool destroy){return !user&&verified&&!left&&(destroy?creator:!creator);}
static inline bool TG24DeleteHead(TLWriter *w,bool revoke){return tl_write_u32(w,TGCM_CLEAR)&&tl_write_u32(w,revoke?2:0);}
static inline bool TG24BasicLeave(TLWriter *w,uint64_t chat){return chat&&tl_write_u32(w,TG24_DELETE_CHAT_USER)&&tl_write_u32(w,0)&&tl_write_u64(w,chat)&&tl_write_u32(w,TG24_INPUT_USER_SELF);}
static inline bool TG24BasicDelete(TLWriter *w,uint64_t chat){return chat&&tl_write_u32(w,TG24_DELETE_GROUP)&&tl_write_u64(w,chat);}
static inline bool TG24ChannelAction(TLWriter *w,bool destroy,uint64_t id,uint64_t hash){return tl_write_u32(w,destroy?TG24_DELETE_CHANNEL:TG24_LEAVE_CHANNEL)&&TGCMInputChannel(w,id,hash);}
static inline bool TG24RemoveBasicHead(TLWriter *w,uint64_t chat){return chat&&tl_write_u32(w,TG24_DELETE_CHAT_USER)&&tl_write_u32(w,0)&&tl_write_u64(w,chat);}
static inline bool TG24BanRights(TLWriter *w){return tl_write_u32(w,TG24_BANNED_RIGHTS)&&tl_write_u32(w,1)&&tl_write_u32(w,0);}
#endif
