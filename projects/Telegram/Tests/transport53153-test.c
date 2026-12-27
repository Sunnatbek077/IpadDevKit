#include "tcp.h"
#include <assert.h>
#include <unistd.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <fcntl.h>
#include <errno.h>
#include <string.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+t.tv_nsec/1e9;}
static bool until(void *p){return now()<*(double *)p;}
struct Writer{int fd;uint8_t *data;size_t size;};
static void *send_large(void *opaque){struct Writer *w=opaque;assert(tg_abridged_send(w->fd,w->data,w->size));return NULL;}
int main(void){
 int fd[2];assert(!socketpair(AF_UNIX,SOCK_STREAM,0,fd));
 struct timeval timeout={2,0};assert(!setsockopt(fd[0],SOL_SOCKET,SO_RCVTIMEO,&timeout,sizeof(timeout)));
 assert(!(fcntl(fd[0],F_GETFL)&O_NONBLOCK));uint8_t byte=0;
 double start=now(),deadline=start+.12;tg_tcp_set_continue(until,&deadline);
 assert(!tg_tcp_recv(fd[0],&byte,1));assert(errno==ECANCELED);double elapsed=now()-start;
 tg_tcp_set_continue(NULL,NULL);assert(elapsed<.6);
 printf("Blocking socket cancellation: %.0f ms\n",elapsed*1000);
 // Idle reader must leave a partial abridged packet untouched.
 uint8_t header=2,body[8]={1,2,3,4,5,6,7,8},out[8]={0};
 assert(write(fd[1],&header,1)==1);assert(tg_abridged_ready(fd[0],65536)==0);
 assert(write(fd[1],body,3)==3);assert(tg_abridged_ready(fd[0],65536)==0);
 assert(write(fd[1],body+3,5)==5);assert(tg_abridged_ready(fd[0],65536)==1);
 size_t n=0;assert(tg_abridged_recv(fd[0],out,sizeof(out),&n)&&n==8&&!memcmp(body,out,8));
 // Extended header and a packet larger than the old 64 KiB cap.
 size_t len=128*1024;uint8_t *large=malloc(len),*copy=malloc(len);assert(large&&copy);memset(large,0xA5,len);
 pthread_t thread;struct Writer w={fd[1],large,len};assert(!pthread_create(&thread,NULL,send_large,&w));
 assert(tg_abridged_recv(fd[0],copy,len,&n)&&n==len&&!memcmp(copy,large,len));assert(!pthread_join(thread,NULL));
 free(large);free(copy);close(fd[0]);close(fd[1]);puts("transport53153-test PASS: cancellation, partial frame, 128 KiB frame");return 0;
}
