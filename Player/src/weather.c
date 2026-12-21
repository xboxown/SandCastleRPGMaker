/*
 * Weather, as the Windows engine makes it (GameTestWindow.Weather, from
 * Exult's weather eggs): the map's weather (Map Editor > Map Weather) and
 * Change Weather - rain slanted by the wind, snow drifting, hail, storms
 * (heavy rain, lightning flashing the screen white, thunder after it);
 * cloud shadows drifting over the land with the wind; the rain sound
 * looping. Not drawn while the main character is under a roof. It can come
 * and go by itself, hour by hour. It stops while the game is paused.
 */
#include "blend.h"
#include "pictures.h"
#include "weather.h"
#include "events.h"
#include "lighting.h"
#include "sound.h"
#include "world.h"
#include "platform.h"
#include "../third_party/cJSON.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

enum { W_CLEAR, W_RAIN, W_SNOW, W_HAIL, W_STORM };
#define OWNER_WEATHER 3
#define MAX_PARTICLES 300
#define MAX_CLOUDS 20

typedef struct Particle { double x, y, vx, vy, phase; } Particle;
typedef struct Cloud { double x, y, w, h; unsigned char *mask; int mw, mh; Picture *pic; uint32_t picShadow; } Cloud; /* mask: its shadow's alpha a pixel (made once for its size) */

static int kind, intensity = 50, clouds, cloudCover = 40, wind = 2, changes, changeChance, rainSound = -1, thunderSound = -1;
static int mapKind;
static Particle particles[MAX_PARTICLES]; static int particleCount;
static Cloud cloudList[MAX_CLOUDS]; static int cloudCount;
static double lightningMs = -1, flashMs = -1, thunderMs = -1;
static int weatherHour = -1, indoors;

static unsigned rng = 98765u;
static double rnd01(void) { rng = rng * 1103515245u + 12345u; return ((rng >> 8) & 0xFFFF) / 65536.0; }
static int rnd(int n) { return n > 0 ? (int)(rnd01() * n) : 0; }

static double wind_x(void) { return wind == 2 || wind == 1 || wind == 3 ? 1 : wind == 6 || wind == 7 || wind == 5 ? -1 : 0; }
static double wind_y(void) { return wind == 4 || wind == 3 || wind == 5 ? 1 : wind == 0 || wind == 1 || wind == 7 ? -1 : 0; }

static cJSON *get(cJSON *o, const char *k) { return o ? cJSON_GetObjectItem(o, k) : NULL; }
static int num(cJSON *o, const char *k, int fallback) { cJSON *v = get(o, k); return cJSON_IsNumber(v) ? v->valueint : fallback; }

static void new_particle(Particle *p)
{
    double wx = wind_x();
    p->phase = rnd01() * 6.28;
    if (kind == W_SNOW) { p->vx = wx * 12; p->vy = 22 + rnd01() * 14; }
    else if (kind == W_HAIL) { p->vx = wx * 30; p->vy = 170 + rnd01() * 40; }
    else { p->vx = wx * (kind == W_STORM ? 110 : 60); p->vy = (kind == W_STORM ? 260 : 200) + rnd01() * 60; }
}

/* BuildWeather: the drops and clouds for the weather now, and its rain sound. */
static void build(void)
{
    double heavy = (intensity < 1 ? 1 : intensity > 100 ? 100 : intensity) / 100.0;
    particleCount = kind == W_RAIN ? (int)(30 + 140 * heavy) : kind == W_STORM ? (int)(80 + 200 * heavy) : kind == W_SNOW ? (int)(25 + 110 * heavy) : kind == W_HAIL ? (int)(20 + 90 * heavy) : 0;
    if (particleCount > MAX_PARTICLES) particleCount = MAX_PARTICLES;
    for (int i = 0; i < particleCount; i++) { new_particle(&particles[i]); particles[i].x = rnd01() * SCREEN_W; particles[i].y = rnd01() * SCREEN_H; }
    sound_stop_owner(OWNER_WEATHER);
    if ((kind == W_RAIN || kind == W_STORM) && rainSound >= 0) sound_play_ex(rainSound, -1, 1, OWNER_WEATHER, 1);
    lightningMs = kind == W_STORM ? 3000 + rnd(6000) : -1;
    cloudCount = clouds ? (cloudCover / 8 < 1 ? 1 : cloudCover / 8 > 14 ? 14 : cloudCover / 8) : 0;
    if (kind == W_STORM || kind == W_RAIN) cloudCount += 3;
    if (cloudCount > MAX_CLOUDS) cloudCount = MAX_CLOUDS;
    double cx, cy;
    world_view_center(&cx, &cy);
    double left = cx - SCREEN_W / 2.0, top = cy - SCREEN_H / 2.0;
    for (int i = 0; i < cloudCount; i++)
    {
        Cloud *c = &cloudList[i];
        c->w = 90 + rnd(110); c->h = 50 + rnd(60);
        c->x = left + rnd01() * (SCREEN_W + 200) - 100; c->y = top + rnd01() * (SCREEN_H + 160) - 80;
    }
    lighting_weather(kind, intensity, clouds, cloudCover);
}

void weather_load(void)
{
    cJSON *w = get(get(get((cJSON *)world_json(), "Project"), "Map"), "Weather");
    kind = mapKind = num(w, "Kind", 0); intensity = num(w, "Intensity", 50);
    clouds = cJSON_IsTrue(get(w, "Clouds")); cloudCover = num(w, "CloudCover", 40); wind = num(w, "Wind", 2);
    changes = cJSON_IsTrue(get(w, "Changes")); changeChance = num(w, "ChangeChancePercent", 0);
    rainSound = num(w, "RainSoundResourceId", -1); thunderSound = num(w, "ThunderSoundResourceId", -1);
    weatherHour = events_hour();
    build();
}

/* Change Weather (and the weather changing by itself). clouds: -1 = as it is. */
void weather_change(int newKind, int newIntensity, int newClouds)
{
    kind = newKind;
    intensity = newIntensity < 1 ? 1 : newIntensity > 100 ? 100 : newIntensity;
    if (newClouds >= 0) clouds = newClouds;
    build();
}

void weather_update(double ms)
{
    if (changes && events_hour() != weatherHour)
    {
        weatherHour = events_hour();
        if (rnd(100) < (changeChance < 0 ? 0 : changeChance > 100 ? 100 : changeChance))
            weather_change(kind == W_CLEAR ? (mapKind == W_CLEAR ? W_RAIN : mapKind) : W_CLEAR, 20 + rnd(81), -1); /* clear, or the map's own weather */
    }
    double s = ms / 1000.0;
    /* Inside a Cave: no rain and no weather at all, not even heard. */
    static int hushedByCave;
    int inCave = events_player_in_cave();
    if (inCave) sound_stop_owner(OWNER_WEATHER);
    else if (hushedByCave && (kind == W_RAIN || kind == W_STORM) && rainSound >= 0) sound_play_ex(rainSound, -1, 1, OWNER_WEATHER, 1);
    hushedByCave = inCave;
    indoors = inCave || world_indoors();
    if (!indoors)
        for (int i = 0; i < particleCount; i++)
        {
            Particle *p = &particles[i];
            p->phase += s * 2;
            p->x += (p->vx + (kind == W_SNOW ? sin(p->phase) * 10 : 0)) * s;
            p->y += p->vy * s;
            if (p->y > SCREEN_H) { p->y -= SCREEN_H + 6; p->x = rnd01() * SCREEN_W; }
            if (p->x > SCREEN_W) p->x -= SCREEN_W; else if (p->x < 0) p->x += SCREEN_W;
        }
    /* clouds drift with the wind; one gone off the downwind side comes back on the other */
    double dx = (wind_x() == 0 && wind_y() == 0 ? 1 : wind_x()) * 8 * s, dy = wind_y() * 8 * s, cx, cy;
    world_view_center(&cx, &cy);
    double left = cx - SCREEN_W / 2.0, top = cy - SCREEN_H / 2.0;
    for (int i = 0; i < cloudCount; i++)
    {
        Cloud *c = &cloudList[i];
        c->x += dx; c->y += dy;
        if (c->x > left + SCREEN_W + 120) c->x = left - c->w - rnd(80);
        else if (c->x < left - c->w - 120) c->x = left + SCREEN_W + rnd(80);
        if (c->y > top + SCREEN_H + 100) c->y = top - c->h - rnd(60);
        else if (c->y < top - c->h - 100) c->y = top + SCREEN_H + rnd(60);
    }
    if (kind == W_STORM && lightningMs >= 0 && (lightningMs -= ms) <= 0)
    {
        lightningMs = 4000 + rnd(9000) * (1.5 - intensity / 100.0);
        if (!indoors) flashMs = 0;
        if (thunderSound >= 0 && !inCave) thunderMs = 300 + rnd(1500);
    }
    if (flashMs >= 0 && (flashMs += ms) > 520) flashMs = -1;
    if (thunderMs >= 0 && (thunderMs -= ms) <= 0) { thunderMs = -1; sound_play(thunderSound); }
}

static void blend(uint32_t *d, uint32_t rgb, int a)
{
    uint32_t c = *d, k = (uint32_t)(255 - a);
    (void)k;
    *d = blend_px(c, rgb, (uint32_t)a);
}

/* Cloud shadows: soft dark ellipses over the land (under the sky's light). */
void weather_draw_clouds(uint32_t *pixels)
{
    if (indoors || !cloudCount) return;
    double cx, cy;
    world_view_center(&cx, &cy);
    double left = cx - SCREEN_W / 2.0, top = cy - SCREEN_H / 2.0;
    uint32_t shadow = world_shade_colour(0xFF000000u) & 0xFFFFFFu; /* black, under the sky's light (drawn before it) */
    for (int i = 0; i < cloudCount; i++)
    {
        Cloud *c = &cloudList[i];
        int w = (int)c->w, h = (int)c->h;
        if (w <= 0 || h <= 0) continue;
        if (!c->mask || c->mw != w || c->mh != h)
        {
            /* RadialGradientBrush: 70 alpha black in the middle, none at the edge - worked out once for this size */
            free(c->mask);
            c->mask = (unsigned char *)malloc((size_t)w * (size_t)h);
            if (!c->mask) continue;
            c->mw = w; c->mh = h;
            double rx = w / 2.0, ry = h / 2.0;
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    double ex = (x + 0.5 - rx) / rx, ey = (y + 0.5 - ry) / ry, r = sqrt(ex * ex + ey * ey);
                    c->mask[y * w + x] = r >= 1 ? 0 : (unsigned char)(70 * (1 - r));
                }
        }
        int ox = (int)floor(c->x - left), oy = (int)floor(c->y - top);
#ifdef GPU_WORLD
        if (overGpu)
        {
            /* the shadow as a picture of its own, laid on by the chip */
            if (c->pic && (c->pic->width != w || c->pic->height != h || c->picShadow != shadow)) { picture_free(c->pic); c->pic = NULL; }
            if (!c->pic && (c->pic = (Picture *)calloc(1, sizeof(Picture))) != NULL)
            {
                c->pic->width = w; c->pic->height = h; c->pic->fleeting = 1; c->picShadow = shadow;
                c->pic->pixels = (uint32_t *)malloc(sizeof(uint32_t) * (size_t)w * (size_t)h);
                if (!c->pic->pixels) { picture_free(c->pic); c->pic = NULL; }
                else for (int k = 0; k < w * h; k++) c->pic->pixels[k] = (uint32_t)c->mask[k] << 24 | shadow;
            }
            if (c->pic) platform_gpu_draw(c->pic, 0, NULL, ox, oy, w, h, ox < 0 ? -ox : 0, ox + w > SCREEN_W ? SCREEN_W - ox : w, oy < 0 ? -oy : 0, oy + h > SCREEN_H ? SCREEN_H - oy : h, 255, 0);
            continue;
        }
#endif
        int x0 = ox < 0 ? -ox : 0, x1 = ox + w > SCREEN_W ? SCREEN_W - ox : w;
        int y0 = oy < 0 ? -oy : 0, y1 = oy + h > SCREEN_H ? SCREEN_H - oy : h;
        for (int y = y0; y < y1; y++)
        {
            const unsigned char *m = c->mask + y * w;
            for (int by = 0; by < frame_scale; by++)
            {
                uint32_t *d = &pixels[((oy + y) * frame_scale + by) * FRAME_W + ox * frame_scale];
                for (int x = x0; x < x1; x++)
                    if (m[x]) for (int bx = 0; bx < frame_scale; bx++) { uint32_t *q = &d[x * frame_scale + bx]; *q = blend_px(*q, shadow, m[x]); }
            }
        }
    }
}

/* One of the game's pixels, blended: a block of the picture's. */
static void blend_block(uint32_t *pixels, int x, int y, uint32_t colour, int a)
{
    for (int by = 0; by < frame_scale; by++)
        for (int bx = 0; bx < frame_scale; bx++) blend(&pixels[(y * frame_scale + by) * FRAME_W + x * frame_scale + bx], colour, a);
}

/* Rain, snow, hail - and a lightning flash - over the world. */
void weather_draw(uint32_t *pixels)
{
    if (!indoors)
        for (int i = 0; i < particleCount; i++)
        {
            const Particle *p = &particles[i];
            if (kind == W_SNOW || kind == W_HAIL)
            {
                uint32_t colour = kind == W_SNOW ? 0xFFFFFF : 0xE8F0FF;
                int a = kind == W_SNOW ? 230 : 255;
                for (int yy = 0; yy < 2; yy++)
                    for (int xx = 0; xx < 2; xx++)
                    {
                        int x = (int)p->x + xx, y = (int)p->y + yy;
                        if (x >= 0 && y >= 0 && x < SCREEN_W && y < SCREEN_H) blend_block(pixels, x, y, colour, a);
                    }
                continue;
            }
            /* a streak along its fall, 1 pixel wide */
            double len = 0.025, x2 = p->x + p->vx * len, y2 = p->y + p->vy * len;
            int steps = (int)fmax(fabs(x2 - p->x), fabs(y2 - p->y)) + 1;
            float fx = (float)p->x, fy = (float)p->y, ax = (float)(x2 - p->x) / (float)steps, ay = (float)(y2 - p->y) / (float)steps; /* (floats: a PS2 has no doubles) */
            for (int k = 0; k <= steps; k++)
            {
                int x = (int)(fx + ax * (float)k), y = (int)(fy + ay * (float)k);
                if (x >= 0 && y >= 0 && x < SCREEN_W && y < SCREEN_H) blend_block(pixels, x, y, 0xA8B8D8, 170);
            }
        }
    if (flashMs >= 0)
    {
        /* the flash: 0.85 at 40 ms, 0.2 at 120, 0.6 at 170, gone at 520 */
        double t = flashMs, o = t < 40 ? 0.85 * t / 40 : t < 120 ? 0.85 + (0.2 - 0.85) * (t - 40) / 80 : t < 170 ? 0.2 + 0.4 * (t - 120) / 50 : 0.6 * (1 - (t - 170) / 350);
        int a = (int)(o * 255);
        if (a > 0) for (int i = 0; i < FRAME_PIXELS; i++) blend(&pixels[i], 0xFFFFFF, a);
    }
}

/* ---------------- Saving: the weather as it is ---------------- */
void weather_save(cJSON *runtime)
{
    cJSON *w = cJSON_CreateObject();
    cJSON_AddNumberToObject(w, "Kind", kind); cJSON_AddNumberToObject(w, "Intensity", intensity); cJSON_AddBoolToObject(w, "Clouds", clouds);
    cJSON_AddNumberToObject(w, "CloudCover", cloudCover); cJSON_AddNumberToObject(w, "Wind", wind);
    cJSON_AddItemToObject(runtime, "Weather", w);
}

void weather_restore(cJSON *runtime)
{
    cJSON *w = get(runtime, "Weather");
    if (!w) return;
    kind = num(w, "Kind", kind); intensity = num(w, "Intensity", intensity); clouds = cJSON_IsTrue(get(w, "Clouds"));
    cloudCover = num(w, "CloudCover", cloudCover); wind = num(w, "Wind", wind);
    build();
}
