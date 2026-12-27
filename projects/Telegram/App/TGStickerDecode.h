#pragma once
#include <webp/decode.h>
#include <stdint.h>
#include <stdlib.h>
#define TG_STICKER_MAX_BYTES (512u*1024u)
#define TG_STICKER_MAX_SIDE 512
/* Returns owned premultiplied RGBA pixels. Reject animation and oversized input before allocation. */
static inline uint8_t *TGStickerDecodeScaled(const uint8_t *data,size_t size,int *w,int *h,int maxSide){
    if(!w||!h)return NULL;*w=*h=0;
    if(!data||!size||size>TG_STICKER_MAX_BYTES)return NULL;
    WebPDecoderConfig c;if(!WebPInitDecoderConfig(&c))return NULL;
    if(WebPGetFeatures(data,size,&c.input)!=VP8_STATUS_OK||c.input.has_animation||c.input.width<1||c.input.height<1||c.input.width>TG_STICKER_MAX_SIDE||c.input.height>TG_STICKER_MAX_SIDE)return NULL;
    int width=c.input.width,height=c.input.height;int side=width>height?width:height;
    if(maxSide>0&&side>maxSide){width=(width*maxSide+side/2)/side;height=(height*maxSide+side/2)/side;if(width<1)width=1;if(height<1)height=1;c.options.use_scaling=1;c.options.scaled_width=width;c.options.scaled_height=height;}
    size_t stride=(size_t)width*4,bytes=stride*(size_t)height;uint8_t *pixels=malloc(bytes);if(!pixels)return NULL;
    c.output.colorspace=MODE_rgbA;c.output.is_external_memory=1;c.output.u.RGBA.rgba=pixels;c.output.u.RGBA.stride=(int)stride;c.output.u.RGBA.size=bytes;c.options.use_threads=0;
    VP8StatusCode status=WebPDecode(data,size,&c);WebPFreeDecBuffer(&c.output);
    if(status!=VP8_STATUS_OK){free(pixels);return NULL;}*w=width;*h=height;return pixels;
}

static inline uint8_t *TGStickerDecode(const uint8_t *data,size_t size,int *w,int *h){return TGStickerDecodeScaled(data,size,w,h,512);}
