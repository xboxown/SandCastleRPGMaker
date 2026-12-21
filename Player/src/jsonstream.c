/* The game's data (game.sdbx, a save) read straight from the file into its cJSON tree, a piece at a time: never the whole
 * file, nor its decrypted text, nor (a save) its unpacked text in memory at once (b853 - on the PS2 those were 5 to 10 MB
 * over the tree itself, and New Game or loading a save during play didn't fit).
 *
 * The tree is the one cJSON_Parse makes of the same text: keys shared (cJSON_SharedKey, cJSON_StringIsConst),
 * "TileIndices" lists of whole numbers packed (cJSON_PackedInts), everything else as cJSON makes it - and its memory from
 * cJSON's hooks, so json_arena_begin/end (jsonarena.c) take it into blocks as they do a cJSON_Parse. */
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include "../third_party/cJSON.h"
#include "pack.h"
#include "inflate.h"
#include "jsonstream.h"

typedef long (*Source)(void *ctx, void *dst, long n);
typedef struct
{
    Source read; void *ctx;
    unsigned char buf[8192]; int at, have, ended;
    char *text; size_t textCap;   /* a string being read */
    int bad, depth;
} In;

static int peek(In *in)
{
    if (in->at == in->have)
    {
        if (in->ended) return -1;
        long n = in->read(in->ctx, in->buf, sizeof in->buf);
        if (n <= 0) { in->ended = 1; if (n < 0) in->bad = 1; return -1; }
        in->at = 0; in->have = (int)n;
    }
    return in->buf[in->at];
}
static int next(In *in) { int c = peek(in); if (c >= 0) in->at++; return c; }
static void spaces(In *in) { int c; while ((c = peek(in)) == ' ' || c == '\t' || c == '\n' || c == '\r') in->at++; }

static int text_put(In *in, size_t *n, char c)
{
    if (*n + 1 >= in->textCap)
    {
        size_t cap = in->textCap ? in->textCap * 2 : 256;
        char *bigger = (char *)realloc(in->text, cap);
        if (!bigger) { in->bad = 1; return 0; }
        in->text = bigger; in->textCap = cap;
    }
    in->text[(*n)++] = c;
    return 1;
}
static int hex4(In *in)
{
    int v = 0;
    for (int i = 0; i < 4; i++)
    {
        int c = next(in);
        v <<= 4;
        if (c >= '0' && c <= '9') v |= c - '0'; else if (c >= 'a' && c <= 'f') v |= c - 'a' + 10; else if (c >= 'A' && c <= 'F') v |= c - 'A' + 10;
        else { in->bad = 1; return 0; }
    }
    return v;
}
/* A string (the opening " already read) into in->text, ended with a 0; 0 if it's damaged */
static int string(In *in)
{
    size_t n = 0;
    for (;;)
    {
        int c = next(in);
        if (c < 0) { in->bad = 1; return 0; }
        if (c == '"') break;
        if (c != '\\') { if (!text_put(in, &n, (char)c)) return 0; continue; }
        c = next(in);
        switch (c)
        {
            case '"': case '\\': case '/': if (!text_put(in, &n, (char)c)) return 0; break;
            case 'b': text_put(in, &n, '\b'); break;
            case 'f': text_put(in, &n, '\f'); break;
            case 'n': text_put(in, &n, '\n'); break;
            case 'r': text_put(in, &n, '\r'); break;
            case 't': text_put(in, &n, '\t'); break;
            case 'u':
            {
                unsigned cp = (unsigned)hex4(in);
                if (cp >= 0xD800 && cp <= 0xDBFF) /* the first half of a pair */
                {
                    if (next(in) != '\\' || next(in) != 'u') { in->bad = 1; return 0; }
                    unsigned lo = (unsigned)hex4(in);
                    if (lo < 0xDC00 || lo > 0xDFFF) { in->bad = 1; return 0; }
                    cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00);
                }
                /* as UTF-8 (cJSON's utf16_literal_to_utf8) */
                if (cp < 0x80) text_put(in, &n, (char)cp);
                else if (cp < 0x800) { text_put(in, &n, (char)(0xC0 | cp >> 6)); text_put(in, &n, (char)(0x80 | (cp & 0x3F))); }
                else if (cp < 0x10000) { text_put(in, &n, (char)(0xE0 | cp >> 12)); text_put(in, &n, (char)(0x80 | (cp >> 6 & 0x3F))); text_put(in, &n, (char)(0x80 | (cp & 0x3F))); }
                else { text_put(in, &n, (char)(0xF0 | cp >> 18)); text_put(in, &n, (char)(0x80 | (cp >> 12 & 0x3F))); text_put(in, &n, (char)(0x80 | (cp >> 6 & 0x3F))); text_put(in, &n, (char)(0x80 | (cp & 0x3F))); }
                break;
            }
            default: in->bad = 1; return 0;
        }
        if (in->bad) return 0;
    }
    if (!text_put(in, &n, 0)) return 0;
    return 1;
}

static int is_number_char(int c) { return (c >= '0' && c <= '9') || c == '-' || c == '+' || c == '.' || c == 'e' || c == 'E'; }
static cJSON *number(In *in)
{
    char b[64]; int n = 0, c;
    while ((c = peek(in)) >= 0 && is_number_char(c)) { if (n < 63) b[n++] = (char)c; in->at++; }
    b[n] = 0;
    char *end;
    double d = strtod(b, &end);
    if (end == b) { in->bad = 1; return NULL; }
    return cJSON_CreateNumber(d);
}

static int word(In *in, const char *w) { for (; *w; w++) if (next(in) != *w) { in->bad = 1; return 0; } return 1; }

static void append(cJSON *parent, cJSON *item)
{
    cJSON *head = parent->child;
    if (!head) { parent->child = item; item->prev = item; return; }
    cJSON *last = head->prev;
    last->next = item; item->prev = last; head->prev = item;
}

static cJSON *value(In *in, const char *key);

static cJSON *array(In *in, const char *key)
{
    cJSON *a = cJSON_CreateArray();
    if (!a) { in->bad = 1; return NULL; }
    spaces(in);
    if (peek(in) == ']') { in->at++; return a; }
    if (key && !strcmp(key, "TileIndices"))
    {
        /* whole numbers, packed (as cJSON's parse_packed_ints) - the growing list in malloc's memory, the finished one the hooks' */
        int *values = NULL; long count = 0, cap = 0;
        for (;;)
        {
            spaces(in);
            int c = peek(in), negative = 0, digits = 0; long long v = 0;
            if (c == '-') { negative = 1; in->at++; }
            while ((c = peek(in)) >= '0' && c <= '9' && v <= 2147483647LL) { v = v * 10 + (c - '0'); digits++; in->at++; }
            c = peek(in);
            if (!digits || v > 2147483647LL || c == '.' || c == 'e' || c == 'E')
            {
                /* not a whole number: the list as an ordinary array from here (those so far as number pieces) */
                for (long i = 0; i < count; i++) { cJSON *num = cJSON_CreateNumber(values[i]); if (!num) { in->bad = 1; break; } append(a, num); }
                free(values);
                if (in->bad || (!digits && negative)) { in->bad = 1; cJSON_Delete(a); return NULL; }
                if (digits)
                {
                    /* the number cut short: the rest of it read as text */
                    char b[80]; int n = snprintf(b, sizeof b, "%s%lld", negative ? "-" : "", v);
                    while ((c = peek(in)) >= 0 && is_number_char(c) && n < 79) { b[n++] = (char)c; in->at++; }
                    b[n] = 0;
                    cJSON *num = cJSON_CreateNumber(strtod(b, NULL));
                    if (!num) { in->bad = 1; cJSON_Delete(a); return NULL; }
                    append(a, num);
                    spaces(in);
                    c = next(in);
                    if (c == ']') return a;
                    if (c != ',') { in->bad = 1; cJSON_Delete(a); return NULL; }
                }
                goto general;
            }
            if (count == cap)
            {
                long bigger = cap ? cap * 2 : 1024;
                int *grown = (int *)realloc(values, (size_t)bigger * sizeof(int));
                if (!grown) { free(values); in->bad = 1; cJSON_Delete(a); return NULL; }
                values = grown; cap = bigger;
            }
            values[count++] = (int)(negative ? -v : v);
            spaces(in);
            c = next(in);
            if (c == ',') continue;
            if (c == ']') break;
            free(values); in->bad = 1; cJSON_Delete(a); return NULL;
        }
        int *exact = (int *)cJSON_malloc((size_t)count * sizeof(int));
        if (!exact) { free(values); in->bad = 1; cJSON_Delete(a); return NULL; }
        memcpy(exact, values, (size_t)count * sizeof(int));
        free(values);
        a->type = cJSON_Array | cJSON_PackedInts;
        a->valuestring = (char *)exact;
        a->valueint = (int)count;
        return a;
    }
general:
    for (;;)
    {
        cJSON *v = value(in, NULL);
        if (!v) { cJSON_Delete(a); return NULL; }
        append(a, v);
        spaces(in);
        int c = next(in);
        if (c == ',') continue;
        if (c == ']') return a;
        in->bad = 1; cJSON_Delete(a); return NULL;
    }
}

static cJSON *object(In *in)
{
    cJSON *o = cJSON_CreateObject();
    if (!o) { in->bad = 1; return NULL; }
    spaces(in);
    if (peek(in) == '}') { in->at++; return o; }
    for (;;)
    {
        spaces(in);
        if (next(in) != '"' || !string(in)) { in->bad = 1; cJSON_Delete(o); return NULL; }
        char *key = cJSON_SharedKey(in->text);
        if (!key) { in->bad = 1; cJSON_Delete(o); return NULL; }
        spaces(in);
        if (next(in) != ':') { in->bad = 1; cJSON_Delete(o); return NULL; }
        cJSON *v = value(in, key);
        if (!v) { cJSON_Delete(o); return NULL; }
        v->string = key;
        v->type |= cJSON_StringIsConst;
        append(o, v);
        spaces(in);
        int c = next(in);
        if (c == ',') continue;
        if (c == '}') return o;
        in->bad = 1; cJSON_Delete(o); return NULL;
    }
}

static cJSON *value(In *in, const char *key)
{
    spaces(in);
    int c = peek(in);
    if (c < 0) { in->bad = 1; return NULL; }
    if (++in->depth > 1000) { in->bad = 1; return NULL; }
    cJSON *v = NULL;
    if (c == '{') { in->at++; v = object(in); }
    else if (c == '[') { in->at++; v = array(in, key); }
    else if (c == '"') { in->at++; v = string(in) ? cJSON_CreateString(in->text) : NULL; if (!v) in->bad = 1; }
    else if (c == 't') { if (word(in, "true")) v = cJSON_CreateTrue(); }
    else if (c == 'f') { if (word(in, "false")) v = cJSON_CreateFalse(); }
    else if (c == 'n') { if (word(in, "null")) v = cJSON_CreateNull(); }
    else if (c == '-' || (c >= '0' && c <= '9')) v = number(in);
    else in->bad = 1;
    in->depth--;
    if (!v) in->bad = 1;
    return v;
}

/* ---------------- The sources: a container, and inside it (a save) maybe the compressed text ---------------- */

typedef struct { PackReader *r; Inflater *z; unsigned char first[8]; int firstAt, firstHave; } FileSource;
static long from_pack(void *ctx, void *dst, long n)
{
    FileSource *s = (FileSource *)ctx;
    long done = 0;
    while (s->firstAt < s->firstHave && done < n) ((unsigned char *)dst)[done++] = s->first[s->firstAt++];
    if (done == n) return done;
    long got = pack_reader_read(s->r, (unsigned char *)dst + done, n - done);
    if (got < 0) return -1;
    return done + got;
}
static long from_inflate(void *ctx, void *dst, long n) { return inflate_read(((FileSource *)ctx)->z, dst, n); }
static long pack_only(void *ctx, void *dst, long n) { return pack_reader_read(((FileSource *)ctx)->r, dst, n); }

cJSON *json_stream_parse_file(const char *path, int *damaged)
{
    if (damaged) *damaged = 0;
    FileSource s; memset(&s, 0, sizeof s);
    s.r = pack_reader_open(path);
    if (!s.r) return NULL; /* not there / not one of the game's files */
    In *in = (In *)calloc(1, sizeof(In));
    if (!in) { pack_reader_close(s.r); return NULL; }
    long head = pack_reader_read(s.r, s.first, 8);
    if (head == 8 && !memcmp(s.first, "SCZ1", 4))
    {
        /* a compressed save (save.c): "SCZ1", the plain length, then the deflate stream */
        s.z = inflate_open(pack_only, &s);
        in->read = from_inflate;
    }
    else { s.firstHave = head > 0 ? (int)head : 0; in->read = from_pack; }
    in->ctx = &s;
    cJSON *root = (s.z || !s.firstHave || head >= 0) ? value(in, NULL) : NULL;
    if (root) { spaces(in); if (peek(in) >= 0 || in->bad) { cJSON_Delete(root); root = NULL; } }
    if (!root && damaged) *damaged = 1;
    free(in->text); free(in);
    inflate_close(s.z);
    pack_reader_close(s.r);
    return root;
}
