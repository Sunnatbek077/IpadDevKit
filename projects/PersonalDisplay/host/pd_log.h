// pd_log.h — PersonalDisplay v0.9.1 bounded persistent logger (plain C99 + pthreads). Shared by host/ and ipad/.
//   * callers only format into an in-memory ring (never touch the disk, never block): full ring => line dropped and counted
//   * one background thread appends to <dir>/pd-0.log; rotates at maxBytes keeping `files` files (pd-0 newest ... pd-(N-1))
//   * total disk use is bounded by files*maxBytes (+ one line); no credentials or session tokens are ever passed in
//   * process stats helpers (RSS, CPU seconds) that work on iOS 8 (mach task_info / getrusage), no ps/vm_stat needed
#ifndef PD_LOG_H
#define PD_LOG_H
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdarg.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>
#include <time.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <sys/resource.h>
#ifdef __APPLE__
#include <mach/mach.h>
#endif

#define PDL_LINES 512
#define PDL_LINE  384
typedef struct {
    pthread_mutex_t m; pthread_t th; int started, stop;
    char dir[300]; int files; size_t maxBytes, cur; FILE *fp;
    char ring[PDL_LINES][PDL_LINE]; unsigned head, count; unsigned long dropped, written; unsigned rotations;
    unsigned sid, gen;
} PDLog;
static PDLog pdl_g;
static inline void pdl_set_ctx(unsigned sid, unsigned gen) { pdl_g.sid = sid; pdl_g.gen = gen; }

static inline int pdl_mkpath(const char *dir) {
    char tmp[240]; size_t n = strlen(dir); if (n == 0 || n >= sizeof tmp) return -1; memcpy(tmp, dir, n + 1);
    for (size_t i = 1; i < n; i++) if (tmp[i] == '/') { tmp[i] = 0; mkdir(tmp, 0755); tmp[i] = '/'; }
    return (mkdir(tmp, 0755) == 0 || errno == EEXIST) ? 0 : -1;
}
static inline void pdl_path(char *out, size_t cap, const char *dir, int i) { snprintf(out, cap, "%s/pd-%d.log", dir, i); }
static inline void pdl_rotate_locked(PDLog *l) {
    if (l->fp) { fclose(l->fp); l->fp = NULL; }
    char a[300], b[300];
    pdl_path(a, sizeof a, l->dir, l->files - 1); unlink(a);
    for (int i = l->files - 2; i >= 0; i--) { pdl_path(a, sizeof a, l->dir, i); pdl_path(b, sizeof b, l->dir, i + 1); rename(a, b); }
    l->cur = 0; l->rotations++;
}
static inline void pdl_open_file_locked(PDLog *l) {
    if (l->fp) { return; }
    char p[300]; pdl_path(p, sizeof p, l->dir, 0);
    struct stat st; l->cur = (stat(p, &st) == 0) ? (size_t)st.st_size : 0;
    l->fp = fopen(p, "a");
}
// Drain ring -> file. Returns lines written.
static inline unsigned pdl_drain(PDLog *l) {
    unsigned n = 0;
    for (;;) {
        char line[PDL_LINE];
        pthread_mutex_lock(&l->m);
        if (!l->count) { if (l->fp) fflush(l->fp); pthread_mutex_unlock(&l->m); break; }
        memcpy(line, l->ring[l->head], PDL_LINE); l->head = (l->head + 1) % PDL_LINES; l->count--;
        pthread_mutex_unlock(&l->m);
        size_t len = strlen(line);
        pthread_mutex_lock(&l->m);
        if (l->maxBytes && l->cur + len > l->maxBytes) pdl_rotate_locked(l);
        pdl_open_file_locked(l);
        if (l->fp) { fwrite(line, 1, len, l->fp); l->cur += len; l->written++; }
        pthread_mutex_unlock(&l->m); n++;
    }
    return n;
}
static inline void *pdl_thread(void *arg) {
    PDLog *l = arg;
    for (;;) { usleep(50000); pdl_drain(l); pthread_mutex_lock(&l->m); int s = l->stop; pthread_mutex_unlock(&l->m); if (s) break; }
    pdl_drain(l); return NULL;
}
static inline int pdl_open(const char *dir, int files, size_t maxBytes) {
    PDLog *l = &pdl_g; if (l->started) return 0;
    unsigned sid = l->sid, gen = l->gen; memset(l, 0, sizeof *l); l->sid = sid; l->gen = gen;
    pthread_mutex_init(&l->m, NULL); snprintf(l->dir, sizeof l->dir, "%s", dir);
    l->files = files < 2 ? 2 : files; l->maxBytes = maxBytes;
    if (pdl_mkpath(dir) != 0) return -1;
    l->started = 1; pthread_create(&l->th, NULL, pdl_thread, l); return 0;
}
static inline void pdl_vprintf(const char *fmt, va_list ap) {
    PDLog *l = &pdl_g; if (!l->started) return;
    char body[PDL_LINE - 64]; vsnprintf(body, sizeof body, fmt, ap);
    struct timeval tv; gettimeofday(&tv, NULL); struct tm tm; time_t t = tv.tv_sec; localtime_r(&t, &tm);
    char line[PDL_LINE]; size_t bl = strlen(body); while (bl && (body[bl - 1] == '\n')) body[--bl] = 0;
    snprintf(line, sizeof line, "%02d:%02d:%02d.%03d [%x:%u] %s\n", tm.tm_hour, tm.tm_min, tm.tm_sec, (int)(tv.tv_usec / 1000), l->sid, l->gen, body);
    pthread_mutex_lock(&l->m);
    if (l->count >= PDL_LINES) l->dropped++;
    else { memcpy(l->ring[(l->head + l->count) % PDL_LINES], line, PDL_LINE); l->count++; }
    pthread_mutex_unlock(&l->m);
}
static inline void pdl_printf(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
static inline void pdl_printf(const char *fmt, ...) { va_list ap; va_start(ap, fmt); pdl_vprintf(fmt, ap); va_end(ap); }
static inline void pdl_close(void) {
    PDLog *l = &pdl_g; if (!l->started) return;
    pthread_mutex_lock(&l->m); l->stop = 1; pthread_mutex_unlock(&l->m); pthread_join(l->th, NULL);
    pthread_mutex_lock(&l->m); if (l->fp) { fclose(l->fp); l->fp = NULL; } pthread_mutex_unlock(&l->m); l->started = 0;
}

// ---- process statistics ---------------------------------------------------------------------------------------------
static inline uint64_t pdl_rss_bytes(void) {
#ifdef __APPLE__
    mach_task_basic_info_data_t info; mach_msg_type_number_t cnt = MACH_TASK_BASIC_INFO_COUNT;
    if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info, &cnt) == KERN_SUCCESS) return (uint64_t)info.resident_size;
    return 0;
#else
    FILE *f = fopen("/proc/self/statm", "r"); if (!f) return 0; unsigned long a = 0, r = 0; int k = fscanf(f, "%lu %lu", &a, &r); fclose(f);
    return k == 2 ? (uint64_t)r * (uint64_t)sysconf(_SC_PAGESIZE) : 0;
#endif
}
static inline double pdl_cpu_seconds(void) {
    struct rusage ru; if (getrusage(RUSAGE_SELF, &ru) != 0) return 0;
    return ru.ru_utime.tv_sec + ru.ru_utime.tv_usec / 1e6 + ru.ru_stime.tv_sec + ru.ru_stime.tv_usec / 1e6;
}
#endif
