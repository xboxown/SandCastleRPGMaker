/* The game's data (game.sdbx, a save) parsed into big blocks of memory instead of one malloc per piece.
 *
 * game.sdbx is ~160,000 cJSON pieces: each malloc'd on its own carried the C library's bookkeeping (8+ bytes each, and
 * the holes left between them) - on the PS2's 32 MB the game's data took 11 MB and a save no longer fitted ("not enough
 * memory", b853). Packed end to end in blocks it takes about a third less. The blocks belong to the tree they were parsed
 * for and are given back all at once when that tree is let go of (a new game, a save loaded: json_arena_release).
 *
 * cJSON's hooks: while a parse runs (json_arena_begin .. json_arena_end) every allocation comes from the blocks; at all other
 * times from malloc as before. A free of a piece in a block does nothing (the block goes back whole) - except the very last
 * piece handed out, which is taken back at once (a key cJSON parsed and then found it already had: cJSON.c intern_key). */
#include <stdlib.h>
#include <string.h>
#include "../third_party/cJSON.h"

#define BLOCK_BYTES (512 * 1024)
#define MOST_BLOCKS 128

typedef struct { char *base, *end; const void *owner; int alone; } Block; /* alone: one big piece's own - given back with it */
 /* owner: the tree's root; NULL while its parse runs */
static Block blocks[MOST_BLOCKS];
static int blockCount;
static int parsing;
static char *top, *limit, *last;
long jaAllocs, jaBytes, jaBack, jaBackBytes, jaBig, jaNodes, jaHuge, jaHugeBytes; /* testing */ /* the block being filled: the next free byte, its end, and the last piece handed out */

static void *arena_malloc(size_t n)
{
    if (!parsing) return malloc(n);
    size_t align = n >= sizeof(cJSON) ? 8 : 1; /* the pieces (doubles in them: 8); text needs none */
    char *p = top ? (char *)(((size_t)top + align - 1) & ~(align - 1)) : NULL;
    if (n > BLOCK_BYTES / 8 && blockCount < MOST_BLOCKS)
    {
        /* a big piece (a map's tiles): a block of its own, the one being filled kept on */
        char *b = (char *)malloc(n);
        if (!b) return NULL;
        blocks[blockCount].base = b; blocks[blockCount].end = b + n; blocks[blockCount].owner = NULL; blocks[blockCount].alone = 1; blockCount++;
        jaAllocs++; jaBytes += (long)n;
        return b;
    }
    if (!p || p + n > limit)
    {
        size_t size = n + 8 > BLOCK_BYTES ? n + 8 : BLOCK_BYTES;
        char *b = blockCount < MOST_BLOCKS ? (char *)malloc(size) : NULL;
        if (!b) return malloc(n); /* no block to be had: the piece on its own */
        if (top) jaBig += (long)(limit - top);
        blocks[blockCount].base = b; blocks[blockCount].end = b + size; blocks[blockCount].owner = NULL; blocks[blockCount].alone = 0; blockCount++;
        top = b; limit = b + size;
        p = (char *)(((size_t)top + align - 1) & ~(align - 1));
    }
    last = p;
    top = p + n;
    jaAllocs++; jaBytes += (long)n; if (n == sizeof(cJSON)) jaNodes++; else if (n > 1000) { jaHuge++; jaHugeBytes += (long)n; }
    return p;
}

static int in_blocks(const void *p)
{
    for (int i = 0; i < blockCount; i++) if ((const char *)p >= blocks[i].base && (const char *)p < blocks[i].end) return 1;
    return 0;
}

static void arena_free(void *p)
{
    if (!p) return;
    if (in_blocks(p))
    {
        for (int i = 0; i < blockCount; i++) if (blocks[i].alone && blocks[i].base == (char *)p) { free(p); blocks[i] = blocks[--blockCount]; return; }
        if (parsing && p == last) { jaBack++; jaBackBytes += (long)(top - last); top = last; last = NULL; } /* the last piece: taken back */
        return;
    }
    free(p);
}

void json_arena_install(void)
{
    cJSON_Hooks hooks = { arena_malloc, arena_free };
    cJSON_InitHooks(&hooks);
    cJSON_KeepRealloc(); /* realloc stays fine: printing never runs while a parse does, so its buffers are malloc's */
}

void json_arena_begin(void) { parsing = 1; top = limit = last = NULL; }

static void drop_blocks(const void *owner)
{
    int k = 0;
    for (int i = 0; i < blockCount; i++)
    {
        if (blocks[i].owner == owner) free(blocks[i].base);
        else blocks[k++] = blocks[i];
    }
    blockCount = k;
}

/* The parse done: its blocks are root's now (root NULL: the parse failed - they go back at once). */
void json_arena_end(const void *root)
{
    parsing = 0; top = limit = last = NULL;
    if (!root) { drop_blocks(NULL); return; }
    for (int i = 0; i < blockCount; i++) if (!blocks[i].owner) blocks[i].owner = root;
}

/* The tree root was let go of (cJSON_Delete(root) first): its blocks back to the system. */
void json_arena_release(const void *root) { if (root) drop_blocks(root); }

/* How much is in blocks now (testing). */
long json_arena_bytes(void) { long n = 0; for (int i = 0; i < blockCount; i++) n += (long)(blocks[i].end - blocks[i].base); return n; }

