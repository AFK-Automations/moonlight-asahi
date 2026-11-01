#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <libavcodec/avcodec.h>
static int (*real_send)(AVCodecContext*, const AVPacket*) = NULL;
static FILE *out = NULL;
int avcodec_send_packet(AVCodecContext *ctx, const AVPacket *pkt) {
    if (!real_send) real_send = dlsym(RTLD_NEXT, "avcodec_send_packet");
    if (!out) { const char *p = getenv("PKTDUMP_FILE"); out = fopen(p ? p : "/tmp/pktdump.bin", "wb"); }
    if (out && pkt && pkt->data && pkt->size > 0) { fwrite(pkt->data, 1, pkt->size, out); fflush(out); }
    return real_send(ctx, pkt);
}
