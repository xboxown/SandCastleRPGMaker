/* Reading back what deflate.c wrote, as it comes: the deflate stream (RFC 1951) taken a piece at a time and handed out a
 * piece at a time, never the whole text in memory (b853: a 5 MB save unpacked in one block didn't fit on the PS2).
 *
 * deflate.c writes stored and fixed-Huffman blocks only; those are read here (a block with its own Huffman tables - not
 * one of ours - is refused). About 40 KB: the last 32 KB handed out, for the matches to copy from. */
#include <stdlib.h>
#include <string.h>
#include "inflate.h"

#define WIN 32768

struct Inflater
{
    InflateIn in; void *ctx;
    unsigned char inBuf[4096]; int inAt, inHave; int inEnded;
    unsigned bits; int bitCount;
    unsigned char win[WIN]; unsigned winPos;     /* everything handed out, the last WIN bytes of it */
    int final, inBlock, blockType;               /* the block being read: stored (0) or fixed (1) */
    long storedLeft;                             /* a stored block: bytes still to come */
    int copyLeft, copyDist;                      /* a match being copied out */
    int done, bad;
};

static int in_byte(Inflater *z)
{
    if (z->inAt == z->inHave)
    {
        if (z->inEnded) return -1;
        long n = z->in(z->ctx, z->inBuf, sizeof z->inBuf);
        if (n <= 0) { z->inEnded = 1; return -1; }
        z->inAt = 0; z->inHave = (int)n;
    }
    return z->inBuf[z->inAt++];
}
static int need(Inflater *z, int n) { while (z->bitCount < n) { int b = in_byte(z); if (b < 0) return 0; z->bits |= (unsigned)b << z->bitCount; z->bitCount += 8; } return 1; }
static int get_bits(Inflater *z, int n) { if (!need(z, n)) { z->bad = 1; return 0; } int v = (int)(z->bits & ((1u << n) - 1)); z->bits >>= n; z->bitCount -= n; return v; }
static int get_rev(Inflater *z, int n) { int v = 0; for (int i = 0; i < n; i++) v = (v << 1) | get_bits(z, 1); return v; } /* a Huffman code: its top bit first */

/* A literal/length symbol in the fixed codes (RFC 1951 3.2.6) */
static int fixed_symbol(Inflater *z)
{
    int c = get_rev(z, 7);
    if (c <= 0x17) return 256 + c;                          /* 0000000-0010111: 256-279 */
    c = (c << 1) | get_bits(z, 1);
    if (c >= 0x30 && c <= 0xBF) return c - 0x30;            /* 00110000-10111111: 0-143 */
    if (c >= 0xC0 && c <= 0xC7) return 280 + (c - 0xC0);    /* 11000000-11000111: 280-287 */
    c = (c << 1) | get_bits(z, 1);
    if (c >= 0x190 && c <= 0x1FF) return 144 + (c - 0x190); /* 110010000-111111111: 144-255 */
    z->bad = 1; return 0;
}

static const unsigned short LEN_BASE[29] = { 3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258 };
static const unsigned char LEN_EXTRA[29] = { 0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0 };
static const unsigned short DIST_BASE[30] = { 1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577 };
static const unsigned char DIST_EXTRA[30] = { 0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13 };

Inflater *inflate_open(InflateIn in, void *ctx)
{
    Inflater *z = (Inflater *)calloc(1, sizeof *z);
    if (!z) return NULL;
    z->in = in; z->ctx = ctx;
    return z;
}

static void emit(Inflater *z, unsigned char **out, unsigned char b) { z->win[z->winPos++ & (WIN - 1)] = b; *(*out)++ = b; }

long inflate_read(Inflater *z, void *dst, long n)
{
    if (!z || z->bad) return -1;
    unsigned char *out = (unsigned char *)dst, *end = out + n, *start = out;
    while (out < end && !z->done && !z->bad)
    {
        if (z->copyLeft)
        {
            while (z->copyLeft && out < end) { emit(z, &out, z->win[(z->winPos - (unsigned)z->copyDist) & (WIN - 1)]); z->copyLeft--; }
            continue;
        }
        if (!z->inBlock)
        {
            if (z->final) { z->done = 1; break; }
            z->final = get_bits(z, 1);
            z->blockType = get_bits(z, 2);
            if (z->blockType == 0)
            {
                z->bits = 0; z->bitCount = 0; /* to the next whole byte */
                int a = in_byte(z), b = in_byte(z), c = in_byte(z), d = in_byte(z);
                if (a < 0 || b < 0 || c < 0 || d < 0 || (a | b << 8) != ((~(c | d << 8)) & 0xFFFF)) { z->bad = 1; break; }
                z->storedLeft = a | b << 8;
            }
            else if (z->blockType != 1) { z->bad = 1; break; } /* (its own Huffman tables: not deflate.c's) */
            z->inBlock = 1;
            continue;
        }
        if (z->blockType == 0)
        {
            if (!z->storedLeft) { z->inBlock = 0; continue; }
            int b = in_byte(z);
            if (b < 0) { z->bad = 1; break; }
            emit(z, &out, (unsigned char)b); z->storedLeft--;
            continue;
        }
        int s = fixed_symbol(z);
        if (z->bad) break;
        if (s < 256) { emit(z, &out, (unsigned char)s); continue; }
        if (s == 256) { z->inBlock = 0; continue; }
        s -= 257;
        if (s >= 29) { z->bad = 1; break; }
        int len = LEN_BASE[s] + (LEN_EXTRA[s] ? get_bits(z, LEN_EXTRA[s]) : 0);
        int k = get_rev(z, 5);
        if (k >= 30) { z->bad = 1; break; }
        int dist = DIST_BASE[k] + (DIST_EXTRA[k] ? get_bits(z, DIST_EXTRA[k]) : 0);
        if ((unsigned)dist > z->winPos || dist > WIN) { z->bad = 1; break; }
        z->copyLeft = len; z->copyDist = dist;
    }
    if (z->bad) return -1;
    return (long)(out - start);
}

void inflate_close(Inflater *z) { free(z); }
