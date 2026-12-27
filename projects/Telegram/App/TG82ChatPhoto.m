#import "TG82ChatPhoto.h"
#import "TGChatManagement53119.h"
#import "TGSharedConnection.h"
#import "TGNetworkQueue.h"
#include "TG82PhotoWire.h"
#include "auth_store.h"
#include <Security/Security.h>
#include <CommonCrypto/CommonDigest.h>
#include <unistd.h>
#include <stdio.h>

void TG82PreparePhoto(UIImage *image,void (^completion)(NSData *,UIImage *)){
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{@autoreleasepool{
        NSData *jpeg=nil;UIImage *preview=nil;
        CGFloat w=image.size.width,h=image.size.height;
        if(image&&w>0&&h>0){CGFloat side=MIN(640,MIN(w,h)),scale=MAX(side/w,side/h);
            UIGraphicsBeginImageContextWithOptions(CGSizeMake(side,side),YES,1);
            [[UIColor whiteColor] setFill];UIRectFill(CGRectMake(0,0,side,side));
            [image drawInRect:CGRectMake((side-w*scale)/2,(side-h*scale)/2,w*scale,h*scale)];
            UIImage *square=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
            for(CGFloat quality=0.82;square&&quality>=0.40;quality-=0.14){jpeg=UIImageJPEGRepresentation(square,quality);if(jpeg.length&&jpeg.length<=TG82_PHOTO_MAX)break;jpeg=nil;}
            if(jpeg)preview=square;
        }
        dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(jpeg,preview);});
    }});
}
static bool TG82PartConfirmed(const uint8_t *p,size_t n,void *ctx){(void)ctx;TLReader r;bool b=false;tl_reader_init(&r,p,n);return tl_read_bool(&r,&b)&&b&&!tl_reader_remaining(&r);}
static void TG91UploadBytes(NSData *bytes,NSString *name,NSUInteger max,NSString *slot,void (^progress)(NSUInteger),void (^completion)(NSDictionary *,NSString *)){
    NSData *data=[bytes copy];NSString *account=[slot copy];NSString *filename=[name copy];
    TGNetworkUrgent(^{@autoreleasepool{
        TGAuthKey auth={0};TGRPCClient client={0};int fd=-1;int64_t clock=0;uint64_t id64=0;NSString *error=nil;NSDictionary *photo=nil;
        NSMutableData *request=[NSMutableData dataWithLength:TG82_PHOTO_PART+128];TLWriter w;
        do{
            if(!data.length||data.length>max||!TGCMSlotValid(account)){error=@"Invalid file or account changed.";break;}
            if(SecRandomCopyBytes(kSecRandomDefault,sizeof(id64),(uint8_t *)&id64)!=0||!id64){error=@"Could not allocate upload ID.";break;}
            if(tg_auth_store_load(&auth,&clock)!=TG_STORE_OK){error=@"Account session unavailable.";break;}
            fd=TGSharedConnect(tg_auth_dc_host(tg_auth_home_dc()),443,15);
            if(fd<0||!TGSharedStart(fd)||!TGSharedInit(&client,fd,&auth,clock)||!TGCMSlotValid(account)){error=@"Photo connection unavailable.";break;}
            tg_auth_clear(&auth);
            uint32_t parts=(uint32_t)((data.length+TG82_PHOTO_PART-1)/TG82_PHOTO_PART);
            for(uint32_t i=0;i<parts;i++){
                if(!TGCMSlotValid(account)){error=@"Account changed.";break;}
                NSUInteger start=(NSUInteger)i*TG82_PHOTO_PART,len=MIN((NSUInteger)TG82_PHOTO_PART,data.length-start);
                tl_writer_init(&w,request.mutableBytes,request.length);
                if(!((max==TG82_PHOTO_MAX)?TG82WritePhotoPart(&w,id64,i,(const uint8_t *)data.bytes+start,len):(i<16&&tl_write_u32(&w,0xb304a621u)&&tl_write_u64(&w,id64)&&tl_write_u32(&w,i)&&tl_write_bytes(&w,(const uint8_t *)data.bytes+start,len)))||!tg_rpc_call(&client,request.bytes,w.offset,TG82PartConfirmed,NULL)){error=client.last_error[0]?([NSString stringWithUTF8String:client.last_error]?:@"Photo part failed."):@"Photo part unconfirmed.";break;}
                NSUInteger percent=(i+1)*100/parts;dispatch_async(dispatch_get_main_queue(),^{if(TGCMSlotValid(account)&&progress)progress(percent);});
            }
            if(error)break;
            if(!TGCMSlotValid(account)){error=@"Account changed.";break;}
            unsigned char digest[CC_MD5_DIGEST_LENGTH];char hex[33];CC_MD5(data.bytes,(CC_LONG)data.length,digest);for(unsigned i=0;i<16;i++)snprintf(hex+2*i,3,"%02x",digest[i]);
            photo=@{@"_":@"inputFile",@"id":@(id64),@"parts":@(parts),@"name":filename,@"md5_checksum":[NSString stringWithUTF8String:hex]};
        }while(0);
        if(client.usable&&TGCMSlotValid(account))tg_rpc_persist(&client);
        if(fd>=0){TGSharedClear(&client);close(fd);}tg_auth_clear(&auth);
        dispatch_async(dispatch_get_main_queue(),^{BOOL valid=TGCMSlotValid(account);if(completion)completion(valid?photo:nil,valid?error:@"Account changed.");});
    }});
}

void TG82UploadChatPhoto(NSData *jpeg,NSString *slot,void (^progress)(NSUInteger),void (^completion)(NSDictionary *,NSString *)){
    TG91UploadBytes(jpeg,@"chat.jpg",TG82_PHOTO_MAX,slot,progress,^(NSDictionary *file,NSString *error){if(completion)completion(file?@{@"_":@"inputChatUploadedPhoto",@"file":file}:nil,error);});
}
void TG91UploadStickerBytes(NSData *data,NSString *name,NSString *slot,void (^progress)(NSUInteger),void (^completion)(NSDictionary *,NSString *)){
    TG91UploadBytes(data,name,2*1024*1024,slot,progress,completion);
}
