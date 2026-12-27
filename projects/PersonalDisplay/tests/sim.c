// Discrete-event simulation of the v0.8 UDP transport core (pd_proto.h).
// Build: cc -O2 -std=c99 -I../host -o sim sim.c -lm && ./sim
//
// What this checks (logic only — it is NOT a Wi-Fi model and proves nothing about
// real iPad decode or radio behaviour):
//   * in-order delivery, byte-exact payloads (checksummed against regenerated data)
//   * H.264 dependency rule: a non-key frame is never delivered unless its
//     predecessor (seq-1) was delivered; after any loss only a key frame resumes
//   * receiver memory bound, bounded retransmission, IDR request coalescing
//   * effect of selective NACK vs FEC-only under Gilbert-Elliott burst loss
#define _POSIX_C_SOURCE 200809L
#include <stdio.h>
#include <assert.h>
#include "pd_proto.h"

typedef struct { double t; int type; uint32_t seq,a; PDVHdr h; uint8_t *pay; uint16_t rg[32]; int np; } Ev;
enum { E_PKT, E_NACK, E_IDR, E_TICK, E_SVC };
static Ev **heap; static size_t hn,hcap;
static double rnd(void){return (rand()+0.5)/((double)RAND_MAX+1.0);}
static void hpush(Ev *e){
    if(hn==hcap){hcap=hcap?hcap*2:1<<16;heap=realloc(heap,hcap*sizeof *heap);}
    size_t i=hn++;heap[i]=e;
    while(i&&heap[(i-1)/2]->t>heap[i]->t){Ev *x=heap[i];heap[i]=heap[(i-1)/2];heap[(i-1)/2]=x;i=(i-1)/2;}
}
static Ev *hpop(void){
    Ev *top=heap[0];heap[0]=heap[--hn];size_t i=0;
    for(;;){size_t l=2*i+1,r=l+1,m=i;if(l<hn&&heap[l]->t<heap[m]->t)m=l;if(r<hn&&heap[r]->t<heap[m]->t)m=r;if(m==i)break;Ev *x=heap[i];heap[i]=heap[m];heap[m]=x;i=m;}
    return top;
}

typedef struct { double loss_good,loss_bad,p_gb,p_bg,base,jit,fbloss,blackStart,blackEnd; int nonack; const char *name; } Scn;
static Scn S; static int bad;
static double now_t;
static int chanLoss(void){
    if(now_t>=S.blackStart&&now_t<S.blackEnd)return 1;
    if(bad){if(rnd()<S.p_bg)bad=0;}else if(rnd()<S.p_gb)bad=1;
    return rnd()<(bad?S.loss_bad:S.loss_good);
}
static double chanDelay(void){return S.base-S.jit*log(rnd());}

static void fillframe(uint32_t seq,uint32_t len,uint8_t *b){uint32_t x=seq*2654435761u+12345u;for(uint32_t i=0;i<len;i++){x=x*1664525u+1013904223u;b[i]=(uint8_t)(x>>24);}}

// ---- host model
#define NF 3600
static PDTxRing ring; static uint32_t hseq,lastKeySeq; static double lastKeyT=-1,sendT[NF+16];
static int forceKey,awaitKey,pendingForce; static double forceAt;
static uint64_t sentFrames,sentKeys,sentPkts,retxPkts,idrHonored,idrIgnored,idrReq,wireBytes;
static uint32_t keyEvery=600;
static void netsend(double t,const PDVHdr *h,const uint8_t *pay,uint32_t n){
    wireBytes+=n+PD_VHDR;sentPkts++;
    now_t=t;if(chanLoss())return;
    Ev *e=calloc(1,sizeof *e);e->type=E_PKT;e->t=t+chanDelay();e->h=*h;e->pay=malloc(n?n:1);memcpy(e->pay,pay,n);e->a=n;hpush(e);
}
static void send_frame(double t,uint32_t seq,uint64_t pts,int key,const uint8_t *d,uint32_t len,double *tcur,int retxOnly,const uint16_t *rg,int np){
    uint32_t c=pd_chunks(len);const double sp=(PD_CHUNK+PD_VHDR)*8.0/80e6;double tt=*tcur>t?*tcur:t;
    PDVHdr h={1234,seq,len,pts,0,(uint16_t)c,PD_T_DATA,(uint8_t)((key?PD_F_KEY:0)|(retxOnly?PD_F_RETX:0))};
    if(retxOnly){
        for(int i=0;i<np;i++){uint32_t s=rg[2*i],n=rg[2*i+1];if(n==0xFFFF)n=c-s;
            for(uint32_t k=s;k<s+n&&k<c;k++){h.idx=(uint16_t)k;netsend(tt,&h,d+(size_t)k*PD_CHUNK,pd_chunk_len(len,k));retxPkts++;tt+=sp;}}
    }else{
        uint8_t par[PD_CHUNK];
        for(uint32_t g=0;g*PD_GROUP<c;g++){
            for(uint32_t k=g*PD_GROUP;k<(g+1)*PD_GROUP&&k<c;k++){h.idx=(uint16_t)k;h.type=PD_T_DATA;netsend(tt,&h,d+(size_t)k*PD_CHUNK,pd_chunk_len(len,k));tt+=sp;}
            pd_make_parity(d,len,g,par);h.idx=(uint16_t)(g*PD_GROUP);h.type=PD_T_PARITY;netsend(tt,&h,par,PD_CHUNK);tt+=sp;
        }
    }
    *tcur=tt;
}
static void host_tick(double t){
    int key=0;
    if(pendingForce&&t>=forceAt){forceKey=1;pendingForce=0;}
    if(hseq==0||forceKey||(hseq&&(hseq%keyEvery)==0&&!awaitKey))key=1;
    if(awaitKey&&!key)return; // frame encoded but not transmitted (receiver is resyncing)
    uint32_t len=key?(uint32_t)(150000+rnd()*250000):(uint32_t)(2000+pow(rnd(),3)*60000);
    uint8_t *d=malloc(len);fillframe(hseq,len,d);
    uint32_t seq=hseq++;sendT[seq]=t;
    pdtx_store(&ring,seq,(uint64_t)(t*1e6),(uint8_t)key,d,len,d,free,t);
    double tc=t;send_frame(t,seq,(uint64_t)(t*1e6),key,d,len,&tc,0,NULL,0);
    sentFrames++;if(key){sentKeys++;lastKeySeq=seq;lastKeyT=t;forceKey=0;awaitKey=0;}
}
static void host_nack(double t,const Ev *e){
    PDTxEnt *f=pdtx_find(&ring,e->seq,t);if(!f||!pdtx_reserve_repair(f,e->rg,e->np,t))return;
    double tc=t;send_frame(t,f->seq,f->pts,f->key,f->data,f->len,&tc,1,e->rg,e->np);
}
static void host_idr(double t,uint32_t failed){
    idrReq++;
    if(pd_seq_lt(failed,lastKeySeq)&&lastKeyT>=0){idrIgnored++;return;} // a newer key already exists
    if(forceKey||pendingForce){idrIgnored++;return;}
    idrHonored++;awaitKey=1;
    if(t-lastKeyT>=0.100)forceKey=1;else{pendingForce=1;forceAt=lastKeyT+0.100;}
}

// ---- receiver model
static PDReasm rx; static int haveRef,idrWanted;static uint32_t lastDel,failedSeq;static double nextIdr,lastDelT;
static uint64_t delivered,violations,mismatch,lossEvents,keyDelivered,gap50,gap100,nackSent,idrSent;
static double lat[NF+16];static int nlat;static double maxGap,memMax;
static void send_fb(double t,int type,uint32_t seq,const uint16_t *rg,int np){
    now_t=t;if(rnd()<S.fbloss)return;
    Ev *e=calloc(1,sizeof *e);e->type=type;e->t=t+chanDelay();e->seq=seq;e->np=np;if(np)memcpy(e->rg,rg,np*4);hpush(e);
}
static void on_frame(void *c,PDFrame *f){
    (void)c;
    uint8_t *e=malloc(f->len);fillframe(f->seq,f->len,e);if(memcmp(e,f->data,f->len))mismatch++;free(e);
    if(f->key)haveRef=1;else if(!haveRef||f->seq!=lastDel+1)violations++;
    if(f->key&&idrWanted){idrWanted=0;}
    if(f->key)keyDelivered++;
    lastDel=f->seq;delivered++;
    if(lastDelT>0){double g=f->complete-lastDelT;if(g>maxGap)maxGap=g;if(g>0.05)gap50++;if(g>0.1)gap100++;}
    lastDelT=f->complete;lat[nlat++]=(f->complete-sendT[f->seq])*1000;free(f->data);
}
static void on_nack(void *c,uint32_t seq,const uint16_t *rg,int np){(void)c;if(S.nonack)return;nackSent++;send_fb(now_t,E_NACK,seq,rg,np);}
static void on_lost(void *c,uint32_t seq,int why){(void)c;(void)why;lossEvents++;haveRef=0;if(!idrWanted){idrWanted=1;failedSeq=seq;nextIdr=now_t;}else if(pd_seq_lt(failedSeq,seq))failedSeq=seq; /* key that failed must be replaced by a newer one */}
static int cmpd(const void *a,const void *b){double x=*(double*)a,y=*(double*)b;return x<y?-1:x>y;}

static void run(Scn s,unsigned seed){
    S=s;srand(seed);bad=0;hn=0;
    pdtx_init(&ring,8u<<20,0.4);hseq=lastKeySeq=0;lastKeyT=-1;forceKey=awaitKey=pendingForce=0;
    sentFrames=sentKeys=sentPkts=retxPkts=idrHonored=idrIgnored=idrReq=wireBytes=0;
    PDReasmCB cb={on_frame,on_nack,on_lost};pdr_init(&rx,cb,NULL,12u<<20);
    haveRef=idrWanted=0;delivered=violations=mismatch=lossEvents=keyDelivered=gap50=gap100=nackSent=idrSent=0;nlat=0;maxGap=memMax=0;lastDelT=0;
    for(int i=0;i<NF;i++){Ev *e=calloc(1,sizeof *e);e->type=E_TICK;e->t=1.0+i/60.0;hpush(e);}
    for(double t=1.0;t<1.0+NF/60.0+1.0;t+=0.001){Ev *e=calloc(1,sizeof *e);e->type=E_SVC;e->t=t;hpush(e);}
    while(hn){
        Ev *e=hpop();now_t=e->t;
        switch(e->type){
        case E_TICK:host_tick(e->t);break;
        case E_PKT:pdr_packet(&rx,e->t,&e->h,e->pay,e->a);free(e->pay);break;
        case E_NACK:host_nack(e->t,e);break;
        case E_IDR:host_idr(e->t,e->seq);break;
        case E_SVC:
            pdr_service(&rx,e->t);
            if(idrWanted&&e->t>=nextIdr){send_fb(e->t,E_IDR,failedSeq,NULL,0);idrSent++;nextIdr=e->t+0.150;}
            break;}
        if(rx.bytes>memMax)memMax=(double)rx.bytes;
        free(e);
    }
    pdr_free_all(&rx);pdtx_clear(&ring);
    qsort(lat,nlat,sizeof(double),cmpd);
    printf("%-34s sent %4llu del %4llu (%.1f%%) keys %3llu | lost-events %3llu idrReq %3llu/%3llu honored %3llu | nack %5llu retx %5llu fec %5llu | lat p50 %5.1f p95 %6.1f p99 %6.1f | maxGap %6.1f ms gaps>50:%3llu >100:%3llu | rxMem %.1f MB | VIOL %llu BAD %llu | wire %.1f Mbps\n",
        s.name,(unsigned long long)sentFrames,(unsigned long long)delivered,100.0*delivered/(sentFrames?sentFrames:1),(unsigned long long)sentKeys,
        (unsigned long long)lossEvents,(unsigned long long)idrSent,(unsigned long long)idrReq,(unsigned long long)idrHonored,
        (unsigned long long)nackSent,(unsigned long long)retxPkts,(unsigned long long)rx.fec,
        nlat?lat[nlat/2]:0,nlat?lat[(int)(nlat*.95)]:0,nlat?lat[(int)(nlat*.99)]:0,maxGap*1000,(unsigned long long)gap50,(unsigned long long)gap100,
        memMax/1048576.0,(unsigned long long)violations,(unsigned long long)mismatch,wireBytes*8.0/(NF/60.0)/1e6);
    assert(violations==0&&mismatch==0&&memMax<=12.0*1048576.0);
}
int main(void){
    Scn base={0.0,0.0,0,1,0.003,0.0015,0.0,1e9,1e9,0,"clean LAN"};
    Scn a=base;run(a,1);
    Scn b=base;b.loss_good=0.002;b.loss_bad=0.5;b.p_gb=0.004;b.p_bg=0.25;b.name="burst loss ~1% + NACK";run(b,2);
    b.nonack=1;b.name="burst loss ~1% FEC-only";run(b,2);
    Scn c=base;c.loss_good=0.004;c.loss_bad=0.6;c.p_gb=0.012;c.p_bg=0.25;c.name="burst loss ~3% + NACK";run(c,3);
    c.nonack=1;c.name="burst loss ~3% FEC-only";run(c,3);
    Scn d=base;d.loss_good=0.01;d.loss_bad=0.6;d.p_gb=0.03;d.p_bg=0.2;d.name="heavy loss ~8% + NACK";run(d,4);
    Scn e=c;e.nonack=0;e.jit=0.006;e.name="3% loss + 6ms jitter/reorder";run(e,5);
    Scn f=c;f.nonack=0;f.fbloss=0.2;f.name="3% loss + 20% feedback loss";run(f,6);
    Scn g=base;g.blackStart=20.0;g.blackEnd=20.25;g.name="250 ms total blackout";run(g,7);
    Scn h=base;h.loss_good=0.004;h.loss_bad=0.6;h.p_gb=0.012;h.p_bg=0.25;h.base=0.012;h.jit=0.004;h.name="3% loss, 12ms base delay";run(h,8);
    puts("ALL ASSERTIONS PASSED (0 dependency violations, 0 payload mismatches, memory bounded)");
    return 0;
}
