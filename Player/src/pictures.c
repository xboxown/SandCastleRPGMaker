#include "pictures.h"
#include "pack.h"
#include "../third_party/cJSON.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define STB_IMAGE_IMPLEMENTATION
#define STBI_ONLY_PNG
#define STBI_ONLY_BMP
#define STBI_ONLY_GIF
#define STBI_ONLY_JPEG
#include "../third_party/stb_image.h"

static Sprite *sprites;
static int spriteCount;

static char *copy_text(const char *s)
{
    size_t n = strlen(s ? s : "");
    char *c = (char *)malloc(n + 1);
    memcpy(c, s ? s : "", n + 1);
    return c;
}

char *read_whole_file(const char *path, long *length)
{
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    fseek(f, 0, SEEK_SET);
    char *data = n >= 0 ? (char *)malloc((size_t)n + 1) : NULL;
    /* in pieces, short reads taken as they come: over the network (the PS2's host:) one big read can return part of it */
    long got = 0;
    while (data && got < n)
    {
        size_t want = (size_t)(n - got) < 262144 ? (size_t)(n - got) : 262144, r = fread(data + got, 1, want, f);
        if (r == 0) break;
        got += (long)r;
    }
    if (data && got != n) { printf("Game: %s: read %ld of %ld bytes\n", path, got, n); free(data); data = NULL; }
    fclose(f);
    if (data) { data[n] = 0; if (length) *length = n; }
    return data;
}

static Archive *pictureArchive;

static Archive *fontArchive;

const Picture *font_file_glyph(const char *font, int n)
{
    char name[128];
    long size;
    if (!fontArchive) return NULL;
    snprintf(name, sizeof name, "%s/%d.png", font, n);
    unsigned char *file = pack_archive_read(fontArchive, name, &size);
    if (!file) return NULL;
    int w, h, c;
    unsigned char *rgba = stbi_load_from_memory(file, (int)size, &w, &h, &c, 4);
    free(file);
    if (!rgba) return NULL;
    Picture *p = (Picture *)calloc(1, sizeof(Picture));
    p->width = w; p->height = h;
    p->pixels = (uint32_t *)malloc((size_t)w * (size_t)h * 4);
    p->shaded = NULL; p->shadeGen = 0; p->runs = NULL; p->runAt = NULL; p->partial = 0; p->fleeting = 0; p->opaque = 0;
    for (int i = 0; i < w * h; i++) p->pixels[i] = ((uint32_t)rgba[i * 4 + 3] << 24) | ((uint32_t)rgba[i * 4] << 16) | ((uint32_t)rgba[i * 4 + 1] << 8) | rgba[i * 4 + 2];
    stbi_image_free(rgba);
    return p;
}

int sprites_load(const char *folder)
{
    char path[1100];
    snprintf(path, sizeof path, "%s/sprites.sdbx", folder);
    char *text = (char *)pack_read(path, NULL);
    if (!text) return 0;
    cJSON *root = cJSON_Parse(text);
    free(text);
    snprintf(path, sizeof path, "%s/pictures.sdbx", folder);
    pictureArchive = pack_archive_open(path);
    snprintf(path, sizeof path, "%s/fonts.sdbx", folder);
    fontArchive = pack_archive_open(path); /* a game from before fonts.sdbx has none */
    if (!root) return 0;
    cJSON *groups = cJSON_GetObjectItem(root, "Groups"), *group, *sprite, *frame;
    int total = 0;
    cJSON_ArrayForEach(group, groups) total += cJSON_GetArraySize(cJSON_GetObjectItem(group, "Sprites"));
    sprites = (Sprite *)calloc((size_t)(total > 0 ? total : 1), sizeof(Sprite));
    cJSON_ArrayForEach(group, groups)
    {
        const char *groupName = cJSON_GetStringValue(cJSON_GetObjectItem(group, "Name"));
        cJSON_ArrayForEach(sprite, cJSON_GetObjectItem(group, "Sprites"))
        {
            Sprite *s = &sprites[spriteCount++];
            s->group = copy_text(groupName);
            s->name = copy_text(cJSON_GetStringValue(cJSON_GetObjectItem(sprite, "Name")));
            s->loop = cJSON_IsTrue(cJSON_GetObjectItem(sprite, "Loop"));
            cJSON *ox = cJSON_GetObjectItem(sprite, "OriginX"), *oy = cJSON_GetObjectItem(sprite, "OriginY");
            s->originX = cJSON_IsNumber(ox) ? ox->valueint : 0; s->originY = cJSON_IsNumber(oy) ? oy->valueint : 0;
            cJSON *nine = cJSON_GetObjectItem(sprite, "NineSlice");
            if (cJSON_IsObject(nine))
            {
                s->nineSlice = 1;
                s->sliceLeft = cJSON_GetObjectItem(nine, "Left")->valueint; s->sliceTop = cJSON_GetObjectItem(nine, "Top")->valueint;
                s->sliceRight = cJSON_GetObjectItem(nine, "Right")->valueint; s->sliceBottom = cJSON_GetObjectItem(nine, "Bottom")->valueint;
            }
            cJSON *frames = cJSON_GetObjectItem(sprite, "Frames");
            s->frameCount = cJSON_GetArraySize(frames);
            s->frames = (Frame *)calloc((size_t)(s->frameCount > 0 ? s->frameCount : 1), sizeof(Frame));
            int i = 0;
            cJSON_ArrayForEach(frame, frames)
            {
                s->frames[i].file = copy_text(cJSON_GetStringValue(cJSON_GetObjectItem(frame, "File")));
                s->frames[i].ms = cJSON_GetObjectItem(frame, "Ms")->valueint;
                {
                    cJSON *v;
                    v = cJSON_GetObjectItem(frame, "HandX"); s->frames[i].handX = cJSON_IsNumber(v) ? v->valueint : -1;
                    v = cJSON_GetObjectItem(frame, "HandY"); s->frames[i].handY = cJSON_IsNumber(v) ? v->valueint : -1;
                    v = cJSON_GetObjectItem(frame, "WeaponFrame"); s->frames[i].weaponFrame = cJSON_IsNumber(v) ? v->valueint : -1;
                    s->frames[i].weaponBehind = cJSON_IsTrue(cJSON_GetObjectItem(frame, "WeaponBehind"));
                    v = cJSON_GetObjectItem(frame, "GripX"); s->frames[i].gripX = cJSON_IsNumber(v) ? v->valueint : -1;
                    v = cJSON_GetObjectItem(frame, "GripY"); s->frames[i].gripY = cJSON_IsNumber(v) ? v->valueint : -1;
                    v = cJSON_GetObjectItem(frame, "AnchorX"); s->frames[i].anchorX = cJSON_IsNumber(v) ? v->valueint : -1;
                    v = cJSON_GetObjectItem(frame, "AnchorY"); s->frames[i].anchorY = cJSON_IsNumber(v) ? v->valueint : -1;
                    s->frames[i].holdsStill = cJSON_IsTrue(cJSON_GetObjectItem(frame, "HoldsStill"));
                }
                cJSON *sound = cJSON_GetObjectItem(frame, "Sound");
                s->frames[i].sound = cJSON_IsNumber(sound) ? sound->valueint : -1;
                s->totalMs += s->frames[i].ms;
                i++;
            }
        }
    }
    cJSON_Delete(root);
    return 1;
}

const Sprite *sprite_find(const char *group, const char *name)
{
    if (!name || !*name) return NULL;
    for (int i = 0; i < spriteCount; i++)
        if ((!group || !*group || strcmp(sprites[i].group, group) == 0) && strcmp(sprites[i].name, name) == 0) return &sprites[i];
    for (int i = 0; i < spriteCount; i++)
        if (strcmp(sprites[i].name, name) == 0) return &sprites[i];
    return NULL;
}

/* The index-th sprite of a group (case ignored), NULL past its last. */
const Sprite *sprite_in_group(const char *group, int index)
{
    for (int i = 0; i < spriteCount; i++)
    {
        const char *a = sprites[i].group, *b = group;
        while (*a && *b && (*a | 32) == (*b | 32)) { a++; b++; }
        if (!*a && !*b && index-- == 0) return &sprites[i];
    }
    return NULL;
}

/* The first sprite of a group that has frames (Ultima 6's Hit Spark: whichever the maker drew); NULL if none. */
const Sprite *sprite_first_in_group(const char *group)
{
    for (int i = 0; i < spriteCount; i++) if (strcmp(sprites[i].group, group) == 0 && sprites[i].frameCount > 0) return &sprites[i];
    return NULL;
}

/* A dialog frame by name (SpriteDatabase.FindDialogFrame): "None" = none, else that sprite of the group, else the group's first. */
const Sprite *sprite_dialog_frame(const char *name)
{
    if (name && strcmp(name, "None") == 0) return NULL;
    const Sprite *first = NULL;
    for (int i = 0; i < spriteCount; i++)
    {
        if (strcmp(sprites[i].group, "DialogFrame") != 0) continue;
        if (!first) first = &sprites[i];
        if (name && strcmp(sprites[i].name, name) == 0) return &sprites[i];
    }
    return first;
}

const Picture *frame_picture(const Frame *frame)
{
    Frame *f = (Frame *)frame;
    if (f->picture || !f->file || !*f->file) return f->picture;
    long size;
    unsigned char *file = pack_archive_read(pictureArchive, f->file, &size);
    if (!file) return NULL;
    int w, h, n;
    unsigned char *rgba = stbi_load_from_memory(file, (int)size, &w, &h, &n, 4);
    free(file);
    if (!rgba) return NULL;
    Picture *p = (Picture *)calloc(1, sizeof(Picture));
    p->width = w;
    p->height = h;
    p->pixels = (uint32_t *)malloc((size_t)w * (size_t)h * 4);
    p->shaded = NULL; p->shadeGen = 0; p->runs = NULL; p->runAt = NULL; p->partial = 0; p->fleeting = 0; p->opaque = 1;
    for (int i = 0; i < w * h; i++)
    {
        p->pixels[i] = ((uint32_t)rgba[i * 4 + 3] << 24) | ((uint32_t)rgba[i * 4] << 16) | ((uint32_t)rgba[i * 4 + 1] << 8) | rgba[i * 4 + 2];
        if (rgba[i * 4 + 3] != 255) p->opaque = 0;
    }
    stbi_image_free(rgba);
    f->picture = p;
    return p;
}

const Picture *sprite_picture_at(const Sprite *sprite, uint32_t ms)
{
    if (!sprite || sprite->frameCount == 0) return NULL;
    if (sprite->frameCount == 1 || sprite->totalMs <= 0) return frame_picture(&sprite->frames[0]);
    if (!sprite->loop && ms >= (uint32_t)sprite->totalMs) return frame_picture(&sprite->frames[sprite->frameCount - 1]); /* Loop off: it stops on its last frame */
    uint32_t t = ms % (uint32_t)sprite->totalMs;
    for (int i = 0; i < sprite->frameCount; i++)
    {
        if (t < (uint32_t)sprite->frames[i].ms) return frame_picture(&sprite->frames[i]);
        t -= (uint32_t)sprite->frames[i].ms;
    }
    return frame_picture(&sprite->frames[0]);
}

int sprite_frame_at(const Sprite *sprite, uint32_t ms)
{
    if (!sprite || sprite->frameCount <= 1 || sprite->totalMs <= 0) return 0;
    uint32_t t = ms % (uint32_t)sprite->totalMs;
    for (int i = 0; i < sprite->frameCount; i++)
    {
        if (t < (uint32_t)sprite->frames[i].ms) return i;
        t -= (uint32_t)sprite->frames[i].ms;
    }
    return 0;
}

/* A picture from a file on disk (a save's screenshot); NULL if it can't be read. Freed with picture_free. */
Picture *picture_from_file(const char *path)
{
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long size = ftell(f);
    fseek(f, 0, SEEK_SET);
    unsigned char *file = (unsigned char *)malloc((size_t)(size > 0 ? size : 1));
    int ok = file && fread(file, 1, (size_t)size, f) == (size_t)size;
    fclose(f);
    if (!ok) { free(file); return NULL; }
    int w, h, n;
    unsigned char *rgba = stbi_load_from_memory(file, (int)size, &w, &h, &n, 4);
    free(file);
    if (!rgba) return NULL;
    Picture *p = (Picture *)calloc(1, sizeof(Picture));
    p->width = w; p->height = h;
    p->pixels = (uint32_t *)malloc((size_t)w * (size_t)h * 4);
    p->shaded = NULL; p->shadeGen = 0; p->runs = NULL; p->runAt = NULL; p->partial = 0; p->fleeting = 0; p->opaque = 1;
    for (int i = 0; i < w * h; i++) { p->pixels[i] = ((uint32_t)rgba[i * 4 + 3] << 24) | ((uint32_t)rgba[i * 4] << 16) | ((uint32_t)rgba[i * 4 + 1] << 8) | rgba[i * 4 + 2]; if (rgba[i * 4 + 3] != 255) p->opaque = 0; }
    stbi_image_free(rgba);
    return p;
}

#include "gpuworld.h"
void picture_free(Picture *p)
{
#ifdef GPU_WORLD
    if (p && p->gpu) platform_gpu_forget(p);
#endif
    if (p) { free(p->pixels); free(p->shaded); free(p->runs); free(p->runAt); free(p); }
}

/* SpriteAnimator's frame sounds for a window's pictures (paperdolls, inventories): a frame with a sound plays it each time it comes round. */
#include "sound.h"
typedef struct Heard { const Sprite *sprite; int frame; } Heard;
static Heard heard[256]; static int heardCount;

void sprite_frame_sound(const Sprite *s, uint32_t ms)
{
    if (!s || s->frameCount <= 1) return;
    int f = sprite_frame_at(s, ms), slot = -1;
    for (int i = 0; i < heardCount; i++) if (heard[i].sprite == s) { slot = i; break; }
    if (slot < 0) { if (heardCount >= 256) return; slot = heardCount++; heard[slot] = (Heard){ s, f }; return; } /* first seen: its first frame isn't a change */
    if (heard[slot].frame == f) return;
    heard[slot].frame = f;
    if (s->frames[f].sound >= 0) sound_play(s->frames[f].sound);
}

void sprite_frame_sounds_reset(void) { heardCount = 0; }
