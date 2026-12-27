#ifndef TG_PERF5317_CORE_H
#define TG_PERF5317_CORE_H
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
#include "TGPerf5316.h"
#define TG17_CAPACITY 512
#define TG17_NAME 48
/* Caller serializes access. Producers never wait for the consumer lock. */
typedef enum {TG17Frame=1,TG17Event,TG17Metric,TG17Reload,TG17Layout,TG17FPS,TG17Heartbeat} TG17Kind;
typedef struct {double t,a,b,c;uint32_t mode,epoch,kind;char name[TG17_NAME];} TG17Record;
typedef struct {TG17Record data[TG17_CAPACITY];size_t head,count;} TG17Ring;
static inline int TG17Push(TG17Ring *r,const TG17Record *v){if(r->count==TG17_CAPACITY)return 0;r->data[(r->head+r->count)%TG17_CAPACITY]=*v;r->count++;return 1;}
static inline size_t TG17Drain(TG17Ring *r,TG17Record *out,size_t cap){size_t n=r->count<cap?r->count:cap;for(size_t i=0;i<n;i++)out[i]=r->data[(r->head+i)%TG17_CAPACITY];r->head=(r->head+n)%TG17_CAPACITY;r->count-=n;return n;}
static inline int TG17Compare(const void *a,const void *b){double x=*(const double *)a,y=*(const double *)b;return (x>y)-(x<y);}
typedef struct {size_t n;double sum,p95,p99,max;unsigned dropped;} TG17Stats;
/* Values are milliseconds. Sorting is exclusively on the background writer. */
static inline TG17Stats TG17Summarize(double *gaps,size_t n,unsigned dropped){TG17Stats s={0};s.n=n;s.dropped=dropped;if(!n)return s;for(size_t i=0;i<n;i++)s.sum+=gaps[i];qsort(gaps,n,sizeof(*gaps),TG17Compare);s.p95=gaps[TGPerfRank(n,95)];s.p99=gaps[TGPerfRank(n,99)];s.max=gaps[n-1];return s;}
static inline double TG17SystemCPU(const uint32_t *old,const uint32_t *now,size_t n,size_t idle){uint64_t total=0,idleDelta=0;if(idle>=n)return -1;for(size_t i=0;i<n;i++){uint32_t d=now[i]-old[i];total+=d;if(i==idle)idleDelta=d;}return total?100.0*(double)(total-idleDelta)/(double)total:-1;}
#endif
