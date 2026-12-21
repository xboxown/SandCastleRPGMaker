/* Reading a deflate stream as it comes (inflate.c) - the saves deflate.c writes. */
#ifndef SANDCASTLE_INFLATE_H
#define SANDCASTLE_INFLATE_H
typedef struct Inflater Inflater;
typedef long (*InflateIn)(void *ctx, void *dst, long n); /* the compressed bytes: up to n; 0 or less at the end */
Inflater *inflate_open(InflateIn in, void *ctx);
long inflate_read(Inflater *z, void *dst, long n);       /* up to n plain bytes; 0: the end; -1: damaged */
void inflate_close(Inflater *z);
#endif
