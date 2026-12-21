/* A small streaming deflate compressor (RFC 1951: LZ77 + the fixed Huffman codes), for saves on the PS2's memory card.
 *
 * A save is the game's whole data as text - 5 MB for a middling game, more than a PS2 memory card has free (b853: "the disk
 * is full"). Text like that compresses many times over. This takes the text a piece at a time, as the save is written, and
 * hands out compressed bytes as they're made: about 400 KB of memory, whatever the save's size. Read back by stb_image's
 * own inflate (save.c), which the game already has for its PNG pictures. */
#include <stdlib.h>
#include <string.h>
#include "deflate.h"

#define WIN 32768                    /* how far back a match may reach */
#define LOOK 262                     /* the most a match can use ahead (258), and a little */
#define HASH_BITS 15
#define HASH_SIZE (1 << HASH_BITS)
#define CHAIN 24                     /* matches tried at each spot: the PS2's CPU is slow, and text matches early */

struct Deflater
{
    DeflateOut out; void *ctx;
    unsigned char buf[2 * WIN];      /* what's been given, the last WIN of it kept for matches */
    int fill, pos;                   /* bytes in buf; the next byte not yet coded */
    int head[HASH_SIZE];             /* the latest spot in buf each 3-byte hash was seen at (-1: never) */
    int prev[WIN];                   /* the spot before it with the same hash, by spot % WIN */
    unsigned bits; int bitCount;
    unsigned char outBuf[4096]; int outHave;
    long in, outTotal;
};

static void flush_out(Deflater *d) { if (d->outHave) { d->out(d->ctx, d->outBuf, d->outHave); d->outTotal += d->outHave; d->outHave = 0; } }
static void put_byte(Deflater *d, unsigned char b) { d->outBuf[d->outHave++] = b; if (d->outHave == (int)sizeof d->outBuf) flush_out(d); }
static void put_bits(Deflater *d, unsigned v, int n)
{
    d->bits |= v << d->bitCount; d->bitCount += n;
    while (d->bitCount >= 8) { put_byte(d, (unsigned char)d->bits); d->bits >>= 8; d->bitCount -= 8; }
}
/* A Huffman code: written from its top bit (deflate's codes go out reversed) */
static void put_code(Deflater *d, unsigned code, int n) { unsigned r = 0; for (int i = 0; i < n; i++) { r = (r << 1) | (code & 1); code >>= 1; } put_bits(d, r, n); }

static void put_symbol(Deflater *d, int s) /* a literal (0-255), the end (256), or a length code (257-285): the fixed codes */
{
    if (s < 144) put_code(d, 0x30 + s, 8);
    else if (s < 256) put_code(d, 0x190 + (s - 144), 9);
    else if (s < 280) put_code(d, s - 256, 7);
    else put_code(d, 0xC0 + (s - 280), 8);
}

static const unsigned short LEN_BASE[29] = { 3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258 };
static const unsigned char LEN_EXTRA[29] = { 0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0 };
static const unsigned short DIST_BASE[30] = { 1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577 };
static const unsigned char DIST_EXTRA[30] = { 0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13 };

static void put_match(Deflater *d, int len, int dist)
{
    int l = 28; while (LEN_BASE[l] > len) l--;
    put_symbol(d, 257 + l);
    if (LEN_EXTRA[l]) put_bits(d, (unsigned)(len - LEN_BASE[l]), LEN_EXTRA[l]);
    int k = 29; while (DIST_BASE[k] > dist) k--;
    put_code(d, (unsigned)k, 5);
    if (DIST_EXTRA[k]) put_bits(d, (unsigned)(dist - DIST_BASE[k]), DIST_EXTRA[k]);
}

static unsigned hash3(const unsigned char *p) { return ((unsigned)p[0] << 10 ^ (unsigned)p[1] << 5 ^ (unsigned)p[2]) * 2654435761u >> (32 - HASH_BITS); }
static void insert(Deflater *d, int at)
{
    if (at + 2 >= d->fill) return;
    unsigned h = hash3(d->buf + at);
    d->prev[at & (WIN - 1)] = d->head[h];
    d->head[h] = at;
}

/* Codes everything before end (end <= fill). */
static void code_to(Deflater *d, int end)
{
    while (d->pos < end)
    {
        int best = 0, bestDist = 0, at = d->pos, most = d->fill - at < 258 ? d->fill - at : 258;
        if (most >= 3)
        {
            int c = d->head[hash3(d->buf + at)], tries = CHAIN;
            const unsigned char *here = d->buf + at;
            while (c >= 0 && at - c <= WIN && tries-- > 0)
            {
                const unsigned char *there = d->buf + c;
                if (there[best] == here[best] && there[0] == here[0])
                {
                    int n = 0; while (n < most && there[n] == here[n]) n++;
                    if (n > best) { best = n; bestDist = at - c; if (n == most) break; }
                }
                int next = d->prev[c & (WIN - 1)];
                if (next >= c) break; /* (an old entry from before a slide) */
                c = next;
            }
        }
        if (best >= 3)
        {
            put_match(d, best, bestDist);
            for (int i = 0; i < best; i++) insert(d, at + i);
            d->pos += best;
        }
        else
        {
            put_symbol(d, d->buf[at]);
            insert(d, at);
            d->pos++;
        }
    }
}

/* The oldest WIN bytes dropped: everything moves down, the hash spots with it. */
static void slide(Deflater *d)
{
    memmove(d->buf, d->buf + WIN, (size_t)(d->fill - WIN));
    d->fill -= WIN; d->pos -= WIN;
    for (int i = 0; i < HASH_SIZE; i++) d->head[i] = d->head[i] >= WIN ? d->head[i] - WIN : -1;
    for (int i = 0; i < WIN; i++) d->prev[i] = d->prev[i] >= WIN ? d->prev[i] - WIN : -1;
}

Deflater *deflate_open(DeflateOut out, void *ctx)
{
    Deflater *d = (Deflater *)malloc(sizeof *d);
    if (!d) return NULL;
    d->out = out; d->ctx = ctx;
    d->fill = d->pos = 0; d->bits = 0; d->bitCount = 0; d->outHave = 0; d->in = d->outTotal = 0;
    for (int i = 0; i < HASH_SIZE; i++) d->head[i] = -1;
    for (int i = 0; i < WIN; i++) d->prev[i] = -1;
    put_bits(d, 1, 1); /* the last (and only) block */
    put_bits(d, 1, 2); /* fixed Huffman codes */
    return d;
}

void deflate_put(Deflater *d, const void *data, long n)
{
    const unsigned char *p = (const unsigned char *)data;
    d->in += n;
    while (n > 0)
    {
        int room = 2 * WIN - d->fill, take = n < room ? (int)n : room;
        memcpy(d->buf + d->fill, p, (size_t)take);
        d->fill += take; p += take; n -= take;
        if (d->fill == 2 * WIN)
        {
            code_to(d, d->fill - LOOK);
            slide(d);
        }
    }
}

/* The rest coded, the end written; the compressed size back (-1: d was NULL). d is freed. */
long deflate_close(Deflater *d)
{
    if (!d) return -1;
    code_to(d, d->fill);
    put_symbol(d, 256);
    if (d->bitCount) put_bits(d, 0, 8 - d->bitCount);
    flush_out(d);
    long total = d->outTotal;
    free(d);
    return total;
}
