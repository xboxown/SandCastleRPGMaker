/* A small streaming deflate compressor (deflate.c). */
#ifndef SANDCASTLE_DEFLATE_H
#define SANDCASTLE_DEFLATE_H
typedef struct Deflater Deflater;
typedef void (*DeflateOut)(void *ctx, const unsigned char *data, long n);
Deflater *deflate_open(DeflateOut out, void *ctx); /* NULL: no memory */
void deflate_put(Deflater *d, const void *data, long n);
long deflate_close(Deflater *d);                    /* the compressed size; d freed */
#endif
