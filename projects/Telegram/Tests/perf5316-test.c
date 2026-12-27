#include "TGPerf5316.h"
#include <assert.h>
#include <stdio.h>
int main(void){assert(TGPerfRank(0,95)==0);assert(TGPerfRank(20,95)==18);assert(TGPerfRank(100,99)==98);assert(TGPerfDropped(1./60,1./60)==0);assert(TGPerfDropped(3./60,1./60)==2);assert(TGPerfDropped(0,0)==0);assert(TGPerfDropped(NAN,1)==0);puts("perf5316-test PASS");return 0;}
