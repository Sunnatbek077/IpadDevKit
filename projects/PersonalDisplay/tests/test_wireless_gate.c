#include <assert.h>
#include <stdio.h>
#include "pd_proto.h"
typedef struct { int room; unsigned delivered, lost, nacks; uint32_t last; } Ctx;
static int room(void *p){return ((Ctx*)p)->room;}
static void frame(void *p,PDFrame *f){Ctx*c=p;c->delivered++;c->last=f->seq;free(f->data);}
static void loss(void *p,uint32_t seq,int why){(void)seq;(void)why;((Ctx*)p)->lost++;}
static void nack(void *p,uint32_t seq,const uint16_t*r,int n){(void)seq;(void)r;(void)n;((Ctx*)p)->nacks++;}
static void packet(PDReasm*r,uint32_t seq,int key,double t){uint8_t b=0;PDVHdr h={1,seq,1,seq,0,1,PD_T_DATA,key?PD_F_KEY:0};pdr_packet(r,t,&h,&b,1);}
int main(void){PDReasm r;Ctx c={1,0,0,0,0};PDReasmCB cb={frame,nack,loss};pdr_init(&r,cb,&c,12u<<20);r.canDeliver=room;
packet(&r,0,1,1);assert(c.delivered==1);c.room=0;for(unsigned i=1;i<=8;i++)packet(&r,i,0,1.001+i*.001);assert(c.delivered==1&&r.deferred>0&&c.lost==0);pdr_service(&r,1.030);assert(c.delivered==1);c.room=1;pdr_service(&r,1.032);assert(c.delivered==9&&c.last==8&&c.lost==0&&r.bytes==0);
uint8_t parity[PD_CHUNK]={0};PDVHdr h={1,8,1,8,0,1,PD_T_PARITY,0};pdr_packet(&r,1.033,&h,parity,PD_CHUNK);assert(r.lateParity==1&&r.late==0);
// A missing future frame cannot invalidate a completed head waiting for decoder admission.
c.room=0;packet(&r,9,0,2);packet(&r,11,0,2.001);pdr_service(&r,2.070);assert(c.lost==0);c.room=1;pdr_service(&r,2.071);assert(c.delivered==10&&c.lost==1);pdr_free_all(&r);assert(r.bytes==0);puts("wireless gate: bounded deferral, resume without packet, head ordering, parity accounting PASS");return 0;}
