#include <assert.h>
#include <stdio.h>
#include "pd_proto.h"
#include "pd_scheduler.h"
int main(void){
    for(int rate=15;rate<=60;rate++){
        PDScheduler s={0};int count=0;
        for(int i=0;i<3600;i++)count+=pd_schedule(&s,1+i/60.0,rate,60);
        assert(abs(count-rate*60)<=1);
        assert(pd_schedule(&s,100,rate,60));
        if(rate<60)assert(!pd_schedule(&s,100.0001,rate,60));
        if(rate==45||rate==60)printf("scheduler %d FPS: %d admissions / 3600 samples\n",rate,count);
    }
    PDFlow f={0};int cap=60;
    cap=pd_flow(&f,cap,60,4,15,0,1.0);assert(cap==60);
    cap=pd_flow(&f,cap,60,1,15,0,1.25);assert(cap==60);
    for(int i=0;i<3;i++)cap=pd_flow(&f,cap,60,4,15,0,2.0+i*.25);
    assert(cap==55);
    for(int i=0;i<4;i++)cap=pd_flow(&f,cap,60,0,15,0,3.0+i*.25);
    assert(cap==58);puts("flow: isolated burst ignored, sustained overload reduced, recovery passed");
    PDTxEnt e={0};e.len=2401;e.sent=1;
    uint16_t full[]={0,0xffff}, invalid[]={50,1};
    assert(!pdtx_reserve_repair(&e,invalid,1,1.1));
    assert(pdtx_reserve_repair(&e,full,1,1.1));assert(e.retxBytes==2401);
    assert(pdtx_reserve_repair(&e,full,1,1.2));assert(pdtx_reserve_repair(&e,full,1,1.3));
    assert(!pdtx_reserve_repair(&e,full,1,1.3));assert(!pdtx_reserve_repair(&e,full,1,1.5));
    puts("repair: invalid ranges, exact 3x byte budget and age limit passed");
    PDReasm r;PDReasmCB cb={0};pdr_init(&r,cb,0,4096);uint8_t data[PD_CHUNK]={0};
    PDVHdr h={1,0,1201,1,0,2,PD_T_DATA,PD_F_KEY};pdr_packet(&r,1,&h,data,1200);
    assert(r.bytes<=4096);h.type=9;pdr_packet(&r,1.1,&h,data,1200);assert(r.pkts==1);
    pdr_free_all(&r);assert(r.bytes==0);puts("receiver: malformed datagram rejection and release passed");
    return 0;
}
