#import "TGVoiceEncoder.h"
#import <AudioToolbox/AudioToolbox.h>
#import <opus.h>
#import <ogg.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
static BOOL Page(FILE *f,ogg_page *p){return fwrite(p->header,1,p->header_len,f)==(size_t)p->header_len&&fwrite(p->body,1,p->body_len,f)==(size_t)p->body_len;}
static BOOL Packet(FILE *f,ogg_stream_state *s,unsigned char *p,long n,long seq,ogg_int64_t gp,BOOL bos,BOOL eos,BOOL flush){ogg_packet packet={0};packet.packet=p;packet.bytes=n;packet.b_o_s=bos;packet.e_o_s=eos;packet.granulepos=gp;packet.packetno=seq;if(ogg_stream_packetin(s,&packet))return NO;ogg_page page;while((flush?ogg_stream_flush(s,&page):ogg_stream_pageout(s,&page))>0)if(!Page(f,&page))return NO;return YES;}
NSDictionary *TGVoiceEncode(NSURL *input,NSURL *output){
    ExtAudioFileRef audio=NULL;OpusEncoder *enc=NULL;FILE *f=NULL;ogg_stream_state stream;BOOL initialized=NO,ok=NO;NSDictionary *result=nil;
    do {if(ExtAudioFileOpenURL((__bridge CFURLRef)input,&audio)!=noErr)break;
        AudioStreamBasicDescription fmt={0};fmt.mSampleRate=48000;fmt.mFormatID=kAudioFormatLinearPCM;fmt.mFormatFlags=kLinearPCMFormatFlagIsSignedInteger|kAudioFormatFlagIsPacked;fmt.mBytesPerPacket=2;fmt.mFramesPerPacket=1;fmt.mBytesPerFrame=2;fmt.mChannelsPerFrame=1;fmt.mBitsPerChannel=16;
        if(ExtAudioFileSetProperty(audio,kExtAudioFileProperty_ClientDataFormat,sizeof(fmt),&fmt)!=noErr)break;
        SInt64 length=0;UInt32 z=sizeof(length);if(ExtAudioFileGetProperty(audio,kExtAudioFileProperty_FileLengthFrames,&z,&length)!=noErr||length<=0||length>48000LL*600)break;
        int err=0,skip=0;enc=opus_encoder_create(48000,1,OPUS_APPLICATION_VOIP,&err);if(!enc||err!=OPUS_OK||opus_encoder_ctl(enc,OPUS_SET_BITRATE(28000))!=OPUS_OK||opus_encoder_ctl(enc,OPUS_SET_COMPLEXITY(4))!=OPUS_OK||opus_encoder_ctl(enc,OPUS_GET_LOOKAHEAD(&skip))!=OPUS_OK||skip<0||skip>65535)break;
        f=fopen(output.path.fileSystemRepresentation,"wb");if(!f||ogg_stream_init(&stream,(int)arc4random()))break;initialized=YES;
        unsigned char head[19]={'O','p','u','s','H','e','a','d',1,1,0,0,0x80,0xbb,0,0,0,0,0};head[10]=skip&255;head[11]=(skip>>8)&255;
        unsigned char tags[20]={'O','p','u','s','T','a','g','s',4,0,0,0,'T','G','L','G',0,0,0,0};
        if(!Packet(f,&stream,head,19,0,0,YES,NO,YES)||!Packet(f,&stream,tags,20,1,0,NO,NO,YES))break;
        int16_t pcm[960];unsigned char compressed[4000];uint32_t peaks[100]={0};SInt64 actual=0,encoded=0;long seq=2;BOOL eof=NO,failed=NO;
        while(!eof||encoded<actual+skip){memset(pcm,0,sizeof(pcm));UInt32 frames=0;
            if(!eof){while(frames<960){UInt32 got=960-frames;AudioBufferList list={0};list.mNumberBuffers=1;list.mBuffers[0].mNumberChannels=1;list.mBuffers[0].mDataByteSize=got*2;list.mBuffers[0].mData=pcm+frames;if(ExtAudioFileRead(audio,&got,&list)!=noErr){failed=YES;break;}if(!got){eof=YES;break;}frames+=got;}if(failed)break;for(UInt32 i=0;i<frames;i++){NSUInteger bin=(NSUInteger)MIN(99LL,(actual+i)*100/MAX(1LL,length));uint32_t v=(uint32_t)abs((int)pcm[i]);if(v>peaks[bin])peaks[bin]=v;}actual+=frames;}
            if(!frames&&eof&&encoded>=actual+skip)break;
            int n=opus_encode(enc,pcm,960,compressed,sizeof(compressed));if(n<0){failed=YES;break;}encoded+=960;BOOL last=eof&&encoded>=actual+skip;ogg_int64_t gp=last?actual+skip:encoded;if(!Packet(f,&stream,compressed,n,seq++,gp,NO,last,last)){failed=YES;break;}}
        if(failed||!actual||actual>48000LL*600||!eof||ferror(f))break;
        uint32_t max=1;for(int i=0;i<100;i++)if(peaks[i]>max)max=peaks[i];unsigned char wave[63]={0};for(unsigned i=0;i<100;i++){unsigned v=peaks[i]*31/max,bit=i*5;wave[bit/8]|=(unsigned char)(v<<(bit%8));if(bit%8>3)wave[bit/8+1]|=(unsigned char)(v>>(8-bit%8));}
        ok=YES;result=@{@"voice":@YES,@"duration":@((actual+47999)/48000),@"waveform":[NSData dataWithBytes:wave length:sizeof(wave)]};
    }while(0);
    if(initialized)ogg_stream_clear(&stream);if(enc)opus_encoder_destroy(enc);if(audio)ExtAudioFileDispose(audio);if(f&&fclose(f)!=0)ok=NO;if(!ok){[[NSFileManager defaultManager] removeItemAtURL:output error:nil];return nil;}return result;
}
