#ifndef TG_VIDEO_REMUX_H
#define TG_VIDEO_REMUX_H
// Local file only. Stream copy, not software decoding or transcoding.
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/time.h>
#include <libavutil/error.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#import "TGVideoDiagnostics.h"

typedef struct { int cancelled; int64_t deadline; } TGRemuxControl;
static int TGRemuxInterrupt(void *opaque){
    TGRemuxControl *c=(TGRemuxControl *)opaque;
    return __atomic_load_n(&c->cancelled,__ATOMIC_RELAXED)||av_gettime_relative()>c->deadline;
}
static int TGRemuxLocal(const char *input,const char *output,TGRemuxControl *control,char *detail,size_t cap){
    AVFormatContext *in=NULL,*out=NULL; AVPacket *pkt=NULL; AVDictionary *opts=NULL;
    int rc=AVERROR(EINVAL),video=-1,audio=-1,videoOut=-1,audioOut=-1,frames=0;
    int64_t bytes=0; const char *stage="open input"; int success=0;
    if(cap)detail[0]=0;
    control->deadline=av_gettime_relative()+120LL*1000000LL;
    in=avformat_alloc_context(); if(!in){rc=AVERROR(ENOMEM);goto end;}
    in->interrupt_callback.callback=TGRemuxInterrupt;in->interrupt_callback.opaque=control;
    in->probesize=2*1024*1024;in->max_analyze_duration=3*AV_TIME_BASE;
    av_dict_set(&opts,"protocol_whitelist","file",0);
    rc=avformat_open_input(&in,input,NULL,&opts);av_dict_free(&opts);if(rc<0)goto end;
    stage="probe streams";rc=avformat_find_stream_info(in,NULL);if(rc<0)goto end;
    stage="select compatible codecs";rc=AVERROR(ENOSYS);
    if(in->nb_streams>32){snprintf(detail,cap,"Too many streams");goto end;}
    for(unsigned i=0;i<in->nb_streams;i++){
        AVStream *st=in->streams[i]; AVCodecParameters *cp=st->codecpar;
        if(cp->codec_type==AVMEDIA_TYPE_VIDEO && !(st->disposition&AV_DISPOSITION_ATTACHED_PIC) && video<0)video=(int)i;
        if(cp->codec_type==AVMEDIA_TYPE_AUDIO && audio<0)audio=(int)i;
    }
    if(video<0){snprintf(detail,cap,"No video track");goto end;}
    enum AVCodecID vc=in->streams[video]->codecpar->codec_id;
    enum AVCodecID ac=audio>=0?in->streams[audio]->codecpar->codec_id:AV_CODEC_ID_NONE;
    TGVideoDiag(@"remux.probe",[NSString stringWithFormat:@"container=%s video=%s audio=%s width=%d height=%d profile=%d level=%d",in->iformat->name,avcodec_get_name(vc),avcodec_get_name(ac),in->streams[video]->codecpar->width,in->streams[video]->codecpar->height,in->streams[video]->codecpar->profile,in->streams[video]->codecpar->level]);
    if(vc!=AV_CODEC_ID_H264 && vc!=AV_CODEC_ID_MPEG4){snprintf(detail,cap,"Video codec %s requires a software decoder",avcodec_get_name(vc));goto end;}
    if(audio>=0 && ac!=AV_CODEC_ID_AAC && ac!=AV_CODEC_ID_MP3){snprintf(detail,cap,"Audio codec %s requires a software decoder",avcodec_get_name(ac));goto end;}
    stage="create MP4";rc=avformat_alloc_output_context2(&out,NULL,"mp4",output);if(rc<0||!out){if(rc>=0)rc=AVERROR(ENOMEM);goto end;}
    out->interrupt_callback.callback=TGRemuxInterrupt;out->interrupt_callback.opaque=control;
    for(int n=0;n<2;n++){
        int index=n==0?video:audio;if(index<0)continue;
        AVStream *from=in->streams[index],*to=avformat_new_stream(out,NULL);
        if(!to){rc=AVERROR(ENOMEM);goto end;}
        rc=avcodec_parameters_copy(to->codecpar,from->codecpar);if(rc<0)goto end;
        to->codecpar->codec_tag=0;to->time_base=from->time_base;
        to->avg_frame_rate=from->avg_frame_rate;
        if(n==0)videoOut=to->index;else audioOut=to->index;
    }
    rc=avio_open2(&out->pb,output,AVIO_FLAG_WRITE,&out->interrupt_callback,NULL);if(rc<0)goto end;
    stage="MP4 header";rc=avformat_write_header(out,NULL);if(rc<0)goto end;
    pkt=av_packet_alloc();if(!pkt){rc=AVERROR(ENOMEM);goto end;}
    stage="copy packets";
    while(!TGRemuxInterrupt(control)){
        rc=av_read_frame(in,pkt);if(rc<0)break;
        int to=pkt->stream_index==video?videoOut:(pkt->stream_index==audio?audioOut:-1);
        if(to>=0){
            bytes+=pkt->size;if(bytes>512LL*1024*1024){rc=AVERROR(EFBIG);av_packet_unref(pkt);goto end;}
            if(to==videoOut)frames++;
            av_packet_rescale_ts(pkt,in->streams[pkt->stream_index]->time_base,out->streams[to]->time_base);
            pkt->stream_index=to;pkt->pos=-1;
            rc=av_interleaved_write_frame(out,pkt);av_packet_unref(pkt);if(rc<0)goto end;
        }else av_packet_unref(pkt);
    }
    if(TGRemuxInterrupt(control)){rc=AVERROR_EXIT;goto end;}
    if(rc!=AVERROR_EOF||!frames){if(rc==AVERROR_EOF)rc=AVERROR_INVALIDDATA;goto end;}
    stage="finish MP4";rc=av_write_trailer(out);if(rc<0)goto end;
    rc=avio_closep(&out->pb);if(rc<0)goto end;
    success=1;rc=0;
end:
    if(pkt)av_packet_free(&pkt);av_dict_free(&opts);
    if(in)avformat_close_input(&in);
    if(out){if(out->pb)avio_closep(&out->pb);avformat_free_context(out);}
    if(!success){unlink(output);if(cap&&!detail[0]){char msg[AV_ERROR_MAX_STRING_SIZE];av_strerror(rc,msg,sizeof(msg));snprintf(detail,cap,"%s: %s",stage,msg);}}
    TGVideoDiag(@"remux.result",[NSString stringWithFormat:@"stage=%s rc=%d packets=%d bytes=%lld",stage,rc,frames,(long long)bytes]);
    return rc;
}
#endif
