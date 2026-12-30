/*
 * The inventory windows and the mouse, as the Windows engine has them
 * (GameTestWindow.Interaction and the gumps, from Exult's exult.cc,
 * drag.cc, contain.cc and Paperdoll_gump):
 *  - one mouse pipeline: a press becomes a drag once the pointer moves more
 *    than 2 pixels; a release without that is a click, which identifies
 *    only after the 500 ms double-click window; a second click on the same
 *    thing in time uses it instead;
 *  - a character's paperdoll (its body, what's in each slot, weight), the
 *    loose things they carry (the backpack list), and container windows
 *    (the container's art, its contents where they were put, laid out in
 *    a row when they have no spot yet) - several open at once, the last
 *    clicked on top, dragged by their art, Escape closes the top one;
 *  - drag and drop between the map, the windows, the slots and the
 *    characters, by Exult's rules: what's under the drop point first
 *    (a container takes it), the closest free slot it fits, else the
 *    character's own add rules; reach, weight and volume checked; a
 *    refused drop leaves the thing where it was.
 */
#include "blend.h"
#include "gumps.h"
#include "video.h"
#include "books.h"
#include "traps.h"
#include "prompt.h"
#include "mechanisms.h"
#include "magic.h"
#include "world.h"
#include "items.h"
#include "events.h"
#include "use.h"
#include "sound.h"
#include "font.h"
#include "combat.h"
#include "u8.h"
#include "vitals.h"
#include "dialog.h"
#include "platform.h"
#include "pictures.h"
#include "dolls.h"
#include "slider.h"
#include "u6.h"
#include "../third_party/cJSON.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define DOLL_W 320
#define DOLL_H 400
#define BOX_W 320
#define BOX_H 240
#define DOUBLE_CLICK_MS 500
#define DRAG_SLOP 2
#define SLOT_DROP_RADIUS 32
#define UNIT 8

enum { G_DOLL = 1, G_PACK, G_BOX, G_STATS };
enum { T_NONE, T_THING, T_ACTOR, T_SLOT, T_ROW, T_BOX_ITEM, T_GUMP, T_EXIT, T_DOLL_PART, T_DOLL_ITEM, T_DOLL_BODY, T_BUTTON, T_LINK };
enum { TR_USE = 2, TR_DROP = 3, TR_PICKUP = 6, TR_ENTER = 9 };

static const char *SLOT_NAMES[15] = { "Head", "Neck", "Body", "Arms", "Gloves", "Belt", "Back", "Legs", "Feet", "RightHand", "LeftHand", "Ring1", "Ring2", "Backpack", "Pouch" };

typedef struct Gump { int kind, x, y, characterId, uid; Item *box; cJSON *data; } Gump;
typedef struct Target { int kind, gump, slotKey, uid, actor; Item *item; int doll, part; } Target;
typedef struct Drag { int fromMap, uid, category, itemId, quantity; Item *item; DollState *dollState; int dollPart, dollIndex, partDoll, partDragged; } Drag;
static Drag drag;


static Gump gumps[24]; static int gumpCount;           /* in drawing order: the last is on top */
static Target pressed, lastClick, pendingIdentify;
static unsigned pressedDollGeneration; /* the paperdoll windows as they were when the button went down */
static int movingDoll = -1;
static int pressing, dragging, movingGump = -1, pressX, pressY, mouseX, mouseY, grabX, grabY, moveDX, moveDY;
static double sinceClick = 1e9, identifyIn = -1;
static const Sprite *ghost;
typedef struct Label { char text[64]; int x, y; uint32_t until; } Label;
static Label labels[8];
static int pressedButtonGump = -1, pressedButton = -1, saveScreenWanted;
static void (*choosing)(void *context, const GumpsPick *pick);
static void *choosingContext;
static uint32_t nowMs;

static cJSON *get(cJSON *o, const char *k) { return o ? cJSON_GetObjectItem(o, k) : NULL; }
static int num(cJSON *o, const char *k, int fallback) { cJSON *v = get(o, k); return cJSON_IsNumber(v) ? v->valueint : fallback; }
static double dbl(cJSON *o, const char *k, double fallback) { cJSON *v = get(o, k); return cJSON_IsNumber(v) ? v->valuedouble : fallback; }
static int flag(cJSON *o, const char *k) { return cJSON_IsTrue(get(o, k)); }
static const char *str(cJSON *o, const char *k) { const char *s = cJSON_GetStringValue(get(o, k)); return s ? s : ""; }
static cJSON *project(void) { return get((cJSON *)world_json(), "Project"); }

static cJSON *character_json(int characterId)
{
    cJSON *c;
    cJSON_ArrayForEach(c, get(get(project(), "Characters"), "Characters")) if (num(c, "Id", -2) == characterId) return c;
    return NULL;
}

/* A container's data; a body (its id below 0): System Settings' Body container. */
static cJSON *container_def(int id)
{
    if (id < 0) return get(get(project(), "Settings"), "BodyContainer");
    cJSON *c;
    cJSON_ArrayForEach(c, get(get(project(), "Containers"), "Containers")) if (num(c, "Id", -2) == id) return c;
    return NULL;
}

static const Picture *sprite_now(const Sprite *s) { if (s) sprite_frame_sound(s, nowMs); return s ? sprite_picture_at(s, nowMs) : NULL; }
static int quantize(int n) { return (n + UNIT - 1) / UNIT * UNIT; }

static const Sprite *item_look(const Item *it)
{
    int lit, spent;
    items_light(it, &lit, &spent);
    return world_item_look(items_category(it), items_item_id(it), lit, spent, items_is_locked(it), items_quantity(it), items_liquid(it, -1));
}

/* Its size on the screen (as on the map: its picture rounded up to whole 8-pixel units). */
static void item_size(const Item *it, int *w, int *h)
{
    const Picture *p = sprite_now(item_look(it));
    *w = p ? quantize(p->width) : 32; *h = p ? quantize(p->height) : 32;
}

static void draw_item(uint32_t *pixels, const Item *it, int x, int y)
{
    const Picture *p = sprite_now(item_look(it));
    int w, h;
    item_size(it, &w, &h);
    if (p) world_blit(pixels, p, x, y, w, h);
}

/* Whether a point is on a solid pixel of a picture drawn into a box (as blit_box draws it). */
static int solid_at(const Picture *p, int bx, int by, int bw, int bh, int x, int y)
{
    if (!p || p->width <= 0 || p->height <= 0) return 0;
    double s = fmin((double)bw / p->width, (double)bh / p->height);
    int dw = (int)(p->width * s + 0.5), dh = (int)(p->height * s + 0.5), ox = bx + (bw - dw) / 2, oy = by + (bh - dh) / 2;
    if (x < ox || y < oy || x >= ox + dw || y >= oy + dh) return 0;
    return (p->pixels[(size_t)((y - oy) * p->height / dh) * (size_t)p->width + (size_t)((x - ox) * p->width / dw)] >> 24) > 0;
}

/* ---------------- The windows ---------------- */

/* The inventory is laid out in 320 x 400 and shown at half that (scale_of); its buttons and pictures at their own size - twice
   that half, as the Windows engine's paperdollItemCounterScale (400 / 200) - not shrunk with it (they were half size). */
#define DOLL_COUNTER (DOLL_H / 200.0)
static double scale_of(const Gump *g) { return g->kind == G_DOLL ? 200.0 / DOLL_H : g->kind == G_BOX ? 200.0 / BOX_H : 1; }
static double atof_safe(const char *s) { double sc_strtod(const char *text, char **end); return sc_strtod(s, NULL); }

static int pack_rows(const Gump *g) { Item *loose[64]; return items_loose(g->characterId, loose, 64); }

static void stats_size(const Gump *g, int *w, int *h);
static const Picture *button_look(const Gump *g, int b, int *x, int *y, int *w, int *h);
static const Picture *stats_close(const Gump *g, int *x, int *y, int *w, int *h);
static void draw_stats(uint32_t *pixels, const Gump *g);
static void press_button(int gi, int b);

static void size_of(const Gump *g, int *w, int *h)
{
    if (g->kind == G_STATS) { stats_size(g, w, h); return; }
    if (g->kind == G_DOLL) { *w = DOLL_W / 2; *h = DOLL_H / 2; return; }
    if (g->kind == G_BOX) { *w = (int)(BOX_W * scale_of(g) + 0.5); *h = 200; return; }
    int rows = pack_rows(g);
    *w = 130; *h = 12 + (rows ? rows : 1) * (font_line_height(font_get("InGameFont")) + 1);
}

static cJSON *paperdoll_of(int characterId) { return get(character_json(characterId), "Paperdoll"); }

/* A slot's spot on the paperdoll (its design's pixels). */
static int slot_spot(int characterId, int slotKey, double *x, double *y)
{
    cJSON *pd = paperdoll_of(characterId);
    *x = 140; *y = 10;
    if (slotKey < 100)
    {
        cJSON *pos = get(get(pd, "SlotPositions"), SLOT_NAMES[slotKey]);
        if (pos) { *x = dbl(pos, "X", 140); *y = dbl(pos, "Y", 10); }
        return 1;
    }
    cJSON *c;
    cJSON_ArrayForEach(c, get(pd, "CustomSlots")) if (100 + num(c, "Id", -1) == slotKey) { *x = dbl(c, "X", 140); *y = dbl(c, "Y", 10); return 1; }
    return 0;
}

/* Every slot on their paperdoll (built-in ones not turned off, then custom ones). */
static int slot_keys(int characterId, int *out)
{
    int n = 0;
    for (int s = 0; s < 15; s++) if (items_slot_shown(characterId, s)) out[n++] = s;
    cJSON *c;
    cJSON_ArrayForEach(c, get(paperdoll_of(characterId), "CustomSlots")) if (n < 64) out[n++] = 100 + num(c, "Id", -1);
    return n;
}

static int find_gump(int kind, int characterId, Item *box, int uid)
{
    for (int i = 0; i < gumpCount; i++)
        if (gumps[i].kind == kind && (kind == G_BOX ? (uid > 0 ? gumps[i].uid == uid : gumps[i].box == box) : gumps[i].characterId == characterId)) return i;
    return -1;
}

static int to_front(int i)
{
    Gump g = gumps[i];
    memmove(&gumps[i], &gumps[i + 1], sizeof(Gump) * (size_t)(gumpCount - i - 1));
    gumps[gumpCount - 1] = g;
    return gumpCount - 1;
}

static int add_gump(Gump g)
{
    if (gumpCount >= 24) return -1;
    int w, h;
    size_of(&g, &w, &h);
    if (g.x + w > SCREEN_W) g.x = SCREEN_W - w;
    if (g.x < 0) g.x = 0;
    gumps[gumpCount++] = g;
    return gumpCount - 1;
}

/* OpenPaperdoll: its own window, or the one already open brought to the front. */
static double scale_of(const Gump *g);
static cJSON *stats_doll(int characterId);
static const Picture *link_picture(cJSON *link, int frame);

/* A paperdoll the inventory brings up, beside it (its DollX / DollY, in the inventory's own pixels). */
static void open_link(const Gump *g, cJSON *link)
{
    double s = scale_of(g);
    dolls_open_linked(g->characterId, num(link, "DesignId", -1), g->x + (int)(dbl(link, "DollX", 330) * s), g->y + (int)(dbl(link, "DollY", 0) * s));
}

void gumps_open_paperdoll(int characterId)
{
    if (u6_on()) { u6_show_character(characterId); return; } /* Ultima 6: no paperdolls - the member in the HUD's panel */
    cJSON *who = character_json(characterId);
    if (cJSON_IsFalse(get(who, "IsHuman"))) { char line[96]; snprintf(line, sizeof line, "%s has no inventory.", str(who, "Name")); gumps_refuse(P_RED_X, line); return; } /* not human: no paperdoll */
    int i = find_gump(G_DOLL, characterId, NULL, 0);
    if (i >= 0) { to_front(i); return; }
    sound_play(num(paperdoll_of(characterId), "OpenSoundResourceId", -1));
    int dolls = 0;
    for (int k = 0; k < gumpCount; k++) dolls += gumps[k].kind == G_DOLL;
    add_gump((Gump){ G_DOLL, 10 + dolls * 18, 0, characterId, 0, NULL, NULL });
    /* its "opens with the inventory" paperdolls (DollLinks) */
    i = find_gump(G_DOLL, characterId, NULL, 0);
    cJSON *link;
    if (i >= 0)
        cJSON_ArrayForEach(link, get(paperdoll_of(characterId), "DollLinks"))
            if (num(link, "Way", 0) == 1) open_link(&gumps[i], link);
}

static void open_pack(int characterId)
{
    int i = find_gump(G_PACK, characterId, NULL, 0);
    if (i >= 0) { to_front(i); return; }
    int doll = find_gump(G_DOLL, characterId, NULL, 0);
    add_gump((Gump){ G_PACK, doll >= 0 ? gumps[doll].x + 162 : 100, 20, characterId, 0, NULL, NULL });
}

static void open_box(Item *box, int uid)
{
    int i = find_gump(G_BOX, -1, box, uid);
    if (i >= 0) { to_front(i); return; }
    cJSON *data = container_def(items_item_id(box));
    if (!data) return;
    if (items_is_locked(box))
    {
        sound_play(num(data, "LockedRattleSoundResourceId", -1));
        if (uid > 0) world_bark_thing(uid, "Locked", 1000); else game_log("Locked.");
        return;
    }
    /* its own event pages first (a trapped chest): the window opens when none ran */
    if (items_item_id(box) >= 0 && events_fire_item(5, items_item_id(box), TR_USE)) return;
    sound_play(num(data, "OpenSoundResourceId", -1));
    int boxes = 0;
    for (int k = 0; k < gumpCount; k++) boxes += gumps[k].kind == G_BOX;
    add_gump((Gump){ G_BOX, 20 + boxes * 18, 0, -1, uid, box, data });
}

static void close_gump(int i)
{
    Gump g = gumps[i];
    memmove(&gumps[i], &gumps[i + 1], sizeof(Gump) * (size_t)(gumpCount - i - 1));
    gumpCount--;
    if (g.kind == G_BOX)
    {
        sound_play(num(g.data, "CloseSoundResourceId", -1));
        if (items_item_id(g.box) >= 0) events_fire_item(5, items_item_id(g.box), TR_ENTER); /* after it's closed */
    }
    if (g.kind == G_DOLL) { int p = find_gump(G_PACK, g.characterId, NULL, 0); if (p >= 0) close_gump(p); dolls_close_linked(g.characterId, -1); }
    if (g.kind == G_STATS) dolls_close_attached(num(stats_doll(g.characterId), "ControlsDesignId", -1));
}

int gumps_open(void) { return gumpCount; }
/* An event starting: every open window closes (GameTestWindow.CloseGumpsForEvent), never twice at once. */
void gumps_close_for_event(void)
{
    static int closing;
    if (closing) return;
    closing = 1;
    while (gumpCount > 0) close_gump(gumpCount - 1);
    dolls_close_command("Every paperdoll", NULL, -1);
    closing = 0;
}

int gumps_box_open(void)
{
    for (int i = 0; i < gumpCount; i++) if (gumps[i].kind == G_BOX) return 1;
    return 0;
}

int gumps_close_top(void) { if (books_escape()) return 1; if (mechanisms_map_click()) return 1; if (magic_book_open()) { magic_close_book(); return 1; } if (choosing) { choosing = NULL; game_log("Never mind."); return 1; } if (dolls_close_top()) return 1; if (dolls_modal_open()) return 1; if (!gumpCount) return 0; close_gump(gumpCount - 1); return 1; }

/* A map container double-clicked: its window (a never-opened one with its starting contents). */
void gumps_open_map_container(int uid)
{
    int category, itemId, quantity, x, y, instance;
    world_thing_info(uid, &category, &itemId, &quantity, &x, &y, &instance);
    if (category != CAT_CONTAINER) return;
    open_box(items_parked(uid, category, itemId, quantity), uid);
}

/* ---------------- Drawing ---------------- */

static void fill(uint32_t *pixels, int x, int y, int w, int h, uint32_t c)
{
    uint32_t a = c >> 24;
    FRAME_CLIP(x, y, w, h, x0, y0, x1, y1);
    for (int j = y0; j < y1; j++)
        for (int i = x0; i < x1; i++)
        {
            uint32_t *d = &pixels[j * FRAME_W + i];
            OVER_GPU(*d, c, a)
            uint32_t r = div255(((c >> 16) & 255) * a + ((*d >> 16) & 255) * (255 - a)), gg = div255(((c >> 8) & 255) * a + ((*d >> 8) & 255) * (255 - a)), b = div255((c & 255) * a + (*d & 255) * (255 - a));
            *d = 0xFF000000u | (r << 16) | (gg << 8) | b;
        }
}

/* A readout (Paperdoll > Expand: weight, labels): its text at its spot, aligned left / centre / right. */
static void draw_readout(uint32_t *pixels, const Gump *g, cJSON *r, const char *text)
{
    if (!flag(r, "Enabled")) return;
    const char *fontName = str(r, "FontName");
    const Font *f = font_get(fontName[0] ? fontName : "InGameFont");
    double s = scale_of(g);
    int scale = num(r, "Scale", 1) > 1 ? num(r, "Scale", 1) : 1;
    int w = font_text_width(f, text) * scale, x = g->x + (int)(dbl(r, "X", 0) * s), y = g->y + (int)(dbl(r, "Y", 0) * s);
    int align = num(r, "Align", 0);
    if (align == 1) x -= w / 2; else if (align == 2) x -= w;
    const char *tint = str(r, "Tint");
    uint32_t colour = tint[0] == '#' && strlen(tint) >= 7 ? 0xFF000000u | (uint32_t)strtoul(tint + (strlen(tint) >= 9 ? 3 : 1), NULL, 16) : 0;
    font_draw_frame(f, pixels, x, y, text, colour, scale, 0);
}

static int being_dragged(const Item *it) { return dragging && pressed.item == it; }
int gumps_dragging_item(const Item *it) { return being_dragged(it); }
static int thrownMapThing(void);
int gumps_dragged_map_thing(void) { if (thrownMapThing()) return thrownMapThing(); return dragging && drag.fromMap ? drag.uid : 0; } /* hidden on the map while it is dragged (the source visual hidden) */
int gumps_dragging_doll_part(const void *state, int part) { return dragging && drag.partDragged && drag.dollState == state && drag.dollPart == part; }
const DollState *gumps_drag_doll_state(void) { return dragging && !drag.partDragged ? drag.dollState : NULL; }
int gumps_drag_doll_part(void) { return dragging && drag.dollState && !drag.partDragged ? drag.dollPart : -1; }

/* ---------------- Serpent Isle's paperdoll: worn looks on the body (GameTestWindow.WornLooks.cs) ---------------- */

/* Exult's Paperdoll_gump::paint order, as built-in slot -> rank: backpack, cloak, legs, feet, body, belt, pouch, head, neck,
   arms, rings, gloves, left hand, right hand. */
static const int WORN_RANK[15] = { /* Head */ 7, /* Neck */ 8, /* Body */ 4, /* Arms */ 9, /* Gloves */ 12, /* Belt */ 5, /* Back */ 1,
    /* Legs */ 2, /* Feet */ 3, /* RightHand */ 14, /* LeftHand */ 13, /* Ring1 */ 10, /* Ring2 */ 11, /* Backpack */ 0, /* Pouch */ 6 };

/* The slot keys in the order they're drawn: as they come, or (worn on the body) built-in ones by Exult's order, custom ones after. */
static int drawn_keys(const Gump *g, int *keys)
{
    int n = slot_keys(g->characterId, keys);
    if (!flag(paperdoll_of(g->characterId), "WornOnBody")) return n;
    for (int i = 1; i < n; i++)
        for (int j = i; j > 0; j--)
        {
            int a = keys[j - 1] < 100 ? WORN_RANK[keys[j - 1]] : 100 + j - 1, b = keys[j] < 100 ? WORN_RANK[keys[j]] : 100 + j;
            if (a <= b) break;
            int t = keys[j]; keys[j] = keys[j - 1]; keys[j - 1] = t;
        }
    return n;
}

static cJSON *item_def(const Item *it)
{
    int c = items_category(it), id = items_item_id(it);
    cJSON *d;
    if (c == CAT_CONTAINER) return container_def(id);
    cJSON *list = c == CAT_OBJECT ? get(get(project(), "Objects"), "Objects") : get(get((cJSON *)world_json(), "Books"), "Books");
    cJSON_ArrayForEach(d, list) if (num(d, "Id", -2) == id) return d;
    return NULL;
}

/* Its worn look in this slot (in the left hand, on a woman, else its own) and where it goes over the body: 0 when it has none. */
static int worn_look(const Gump *g, const Item *it, int slotKey, const Picture **pic, int *x, int *y, int *w, int *h)
{
    cJSON *pd = paperdoll_of(g->characterId), *worn = get(item_def(it), "Worn"), *link = NULL;
    if (!flag(pd, "WornOnBody") || slotKey >= 100 || !worn) return 0;
    if (slotKey == 10 && str(get(worn, "LeftHand"), "SpriteName")[0]) link = get(worn, "LeftHand");
    else if (num(character_json(g->characterId), "Gender", 0) == 1 && str(get(worn, "Female"), "SpriteName")[0]) link = get(worn, "Female");
    else if (str(get(worn, "Look"), "SpriteName")[0]) link = get(worn, "Look");
    if (!link) return 0;
    *pic = sprite_now(sprite_find(str(link, "SpriteGroup"), str(link, "SpriteName")));
    if (!*pic) return 0;
    /* over the body's picture, as it's fitted into the paperdoll (its pixels scaled the same) */
    const Picture *body = sprite_now(sprite_find(str(pd, "BodySpriteGroup"), str(pd, "BodySpriteName")));
    double bs = body && body->width > 0 && body->height > 0 ? fmin((DOLL_W / 2.0) / body->width, (DOLL_H / 2.0) / body->height) : 1;
    double ix = body ? (DOLL_W / 2.0 - body->width * bs) / 2 : 0, iy = body ? (DOLL_H / 2.0 - body->height * bs) / 2 : 0;
    *x = g->x + (int)(ix + num(worn, "OffsetX", 0) * bs); *y = g->y + (int)(iy + num(worn, "OffsetY", 0) * bs);
    *w = (int)((*pic)->width * bs + 0.5); *h = (int)((*pic)->height * bs + 0.5);
    return 1;
}

static double gaugeValue, gaugeRange; /* what an Icons gauge counts */
static void draw_gauge(uint32_t *pixels, int x, int y, cJSON *g, int kind, double fraction);
static double stat_number(cJSON *c, int statId);
static cJSON *character_of(int characterId);

/* A label showing one of the character's stats: a number, or a gauge (bar, pie, sprite frames, icons). */
static void draw_stat_label(uint32_t *pixels, const Gump *g, cJSON *label)
{
    cJSON *c = character_of(g->characterId);
    int showAs = num(label, "ShowAs", 0), statId = num(label, "StatId", -1), maxId = num(label, "MaxStatId", -1);
    if (showAs == 0)
    {
        char key[16], text[64];
        snprintf(key, sizeof key, "%d", statId);
        const char *v = cJSON_GetStringValue(get(get(c, "StatValues"), key));
        snprintf(text, sizeof text, "%s", v && *v ? v : "0");
        draw_readout(pixels, g, label, text);
        return;
    }
    double s = scale_of(g), value = stat_number(c, statId), max = maxId >= 0 ? stat_number(c, maxId) : num(label, "Max", 30), min = num(label, "Min", 0);
    gaugeValue = value - min; gaugeRange = max - min;
    draw_gauge(pixels, g->x + (int)(dbl(label, "X", 0) * s), g->y + (int)(dbl(label, "Y", 0) * s), get(label, "Gauge"), showAs == 4 ? 3 : showAs == 3 ? 2 : showAs == 2 ? 1 : 0, max - min <= 0 ? 0 : (value - min) / (max - min));
}

static void draw_doll(uint32_t *pixels, const Gump *g)
{
    cJSON *pd = paperdoll_of(g->characterId);
    double s = scale_of(g);
    const Picture *body = sprite_now(sprite_find(str(pd, "BodySpriteGroup"), str(pd, "BodySpriteName")));
    if (body) world_blit(pixels, body, g->x, g->y, DOLL_W / 2, DOLL_H / 2);
    else fill(pixels, g->x, g->y, DOLL_W / 2, DOLL_H / 2, 0xEE1A1A1Au);
    int keys[64], n = drawn_keys(g, keys);
    for (int i = 0; i < n; i++)
    {
        Item *it = items_in_slot(g->characterId, keys[i]);
        double x, y;
        if (!it || being_dragged(it) || !slot_spot(g->characterId, keys[i], &x, &y)) continue;
        const Picture *pic; int wx, wy, ww, wh;
        if (worn_look(g, it, keys[i], &pic, &wx, &wy, &ww, &wh)) { world_blit(pixels, pic, wx, wy, ww, wh); continue; } /* worn on the body */
        draw_item(pixels, it, g->x + (int)(x * s), g->y + (int)(y * s));
    }
    double carried, max;
    items_weights(g->characterId, &carried, &max);
    char text[32];
    snprintf(text, sizeof text, "%.0f", carried); draw_readout(pixels, g, get(pd, "WeightCurrent"), text);
    snprintf(text, sizeof text, "%.0f", max); draw_readout(pixels, g, get(pd, "WeightMax"), text);
    cJSON *weightGauge = get(pd, "WeightGauge");
    if (flag(weightGauge, "Enabled"))
    {
        gaugeValue = carried; gaugeRange = max;
        draw_gauge(pixels, g->x + (int)(dbl(weightGauge, "X", 0) * s), g->y + (int)(dbl(weightGauge, "Y", 0) * s), weightGauge, num(weightGauge, "Kind", 0), max <= 0 ? 0 : carried / max);
    }
    cJSON *label;
    cJSON_ArrayForEach(label, get(pd, "Labels"))
    {
        if (num(label, "Kind", 0) == 0) { draw_readout(pixels, g, label, str(label, "Text")); continue; }
        if (num(label, "Kind", 0) == 2) { draw_stat_label(pixels, g, label); continue; }
        cJSON *var;
        cJSON_ArrayForEach(var, get(get(project(), "Variables"), "Variables"))
            if (num(var, "Id", -2) == num(label, "VariableId", -1)) { snprintf(text, sizeof text, "%g", events_variable(str(var, "Name"))); draw_readout(pixels, g, label, text); }
    }
    /* its frames: up, and pressed while it's held down (GameTestWindow.BuildExitButton) - not played as an animation */
    const Sprite *exitSprite = sprite_find(str(pd, "ExitButtonSpriteGroup"), str(pd, "ExitButtonSpriteName"));
    int exitHeld = pressing && pressed.kind == T_EXIT && pressed.gump >= 0 && &gumps[pressed.gump] == g;
    const Picture *exit = exitSprite && exitSprite->frameCount ? frame_picture(&exitSprite->frames[exitHeld && exitSprite->frameCount > 1 ? 1 : 0]) : NULL;
    /* where the Paperdoll layout puts it; at its own size, or in a 24 x 24 box */
    if (exit)
    {
        int own = flag(pd, "ExitButtonOwnSize");
        world_blit(pixels, exit, g->x + (int)(dbl(pd, "ExitButtonX", DOLL_W - 28) * s), g->y + (int)(dbl(pd, "ExitButtonY", 4) * s), (int)((own ? exit->width * DOLL_COUNTER : 24) * s + 0.5), (int)((own ? exit->height * DOLL_COUNTER : 24) * s + 0.5));
    }
    /* the buttons opening other paperdolls: frames closed, open */
    cJSON *dollLink;
    cJSON_ArrayForEach(dollLink, get(pd, "DollLinks"))
    {
        if (num(dollLink, "Way", 0) != 0) continue;
        const Picture *pic = link_picture(get(dollLink, "Sprite"), dolls_linked_open(g->characterId, num(dollLink, "DesignId", -1)) ? 1 : 0);
        if (!pic) pic = link_picture(get(dollLink, "Sprite"), 0);
        if (pic) world_blit(pixels, pic, g->x + (int)(dbl(dollLink, "X", 0) * s), g->y + (int)(dbl(dollLink, "Y", 0) * s), (int)(pic->width * DOLL_COUNTER * s + 0.5), (int)(pic->height * DOLL_COUNTER * s + 0.5));
    }
    for (int b = 0; b < 5; b++)
    {
        int bx, by, bw, bh;
        const Picture *pic = button_look(g, b, &bx, &by, &bw, &bh);
        if (pic) world_blit(pixels, pic, bx, by, bw, bh);
    }
}

static void frame_bounds(cJSON *data, double *x, double *y, double *w, double *h)
{
    cJSON *p, *points = get(get(data, "Frame"), "Points");
    double l = 1e9, t = 1e9, r = -1e9, b = -1e9;
    cJSON_ArrayForEach(p, points) { double px = dbl(p, "X", 0), py = dbl(p, "Y", 0); l = fmin(l, px); t = fmin(t, py); r = fmax(r, px); b = fmax(b, py); }
    if (l > r) { l = 60; t = 45; r = 260; b = 195; }
    *x = l; *y = t; *w = r - l; *h = b - t;
}

/* Exult Gump::paint for a container: anything without a spot is laid out in a row from the area's top-left (the row carrying on after those already laid out). */
static void lay_out(const Gump *g)
{
    Item **contents;
    int n = items_contents(g->box, &contents);
    double s = scale_of(g);
    if (n > 1)
    {
        double x0, y0, x1, y1;
        items_spot(contents[0], &x0, &y0);
        int same = 1;
        for (int i = 1; i < n && same; i++) { items_spot(contents[i], &x1, &y1); same = x1 == x0 && y1 == y0; }
        if (same) for (int i = 0; i < n; i++) items_set_spot(contents[i], -100000, -100000, 0);
    }
    double ax, ay, aw, ah;
    frame_bounds(g->data, &ax, &ay, &aw, &ah);
    double curX = 0, curY = 0;
    int loop = 0;
    for (int i = 0; i < n; i++)
    {
        int unplaced = items_unplaced(contents[i]);
        if (!unplaced && !items_auto_placed(contents[i])) continue;
        int iw, ih;
        item_size(contents[i], &iw, &ih);
        double w = iw / s, h = ih / s;
        if (unplaced) items_set_spot(contents[i], ax + fmin(curX + w, aw) - w, ay + fmin(curY + h, ah) - h, 1);
        curX += w - 1;
        if (curX >= aw) { curY += 8; curX = 0; if (curY >= ah) curY = 2 * (++loop); }
    }
}

static void draw_box(uint32_t *pixels, const Gump *g)
{
    double s = scale_of(g);
    const Picture *body = sprite_now(sprite_find(str(g->data, "PaperDollSpriteGroup"), str(g->data, "PaperDollSpriteName")));
    int w, h;
    size_of(g, &w, &h);
    if (body) world_blit(pixels, body, g->x, g->y, w, h);
    else fill(pixels, g->x, g->y, w, h, 0xEE1A1A1Au);
    lay_out(g);
    Item **contents;
    int n = items_contents(g->box, &contents);
    for (int i = 0; i < n; i++)
    {
        if (being_dragged(contents[i])) continue;
        double x, y;
        items_spot(contents[i], &x, &y);
        draw_item(pixels, contents[i], g->x + (int)(x * s), g->y + (int)(y * s));
    }
}

/* ObjectDisplayName: "Spent torch", "Broken window", "Used wand" once so; "12 Arrows" for a stack; "Bucket of water" for a full liquid container. */
static void display_name(int category, int itemId, int quantity, int spent, int liquid, char *out, size_t size)
{
    const char *name = items_name(category, itemId);
    char base[96];
    cJSON *def = NULL, *o;
    if (category == CAT_OBJECT) cJSON_ArrayForEach(o, get(get(project(), "Objects"), "Objects")) if (num(o, "Id", -2) == itemId) { def = o; break; }
    int type = num(def, "Type", -1);
    const char *prefix = spent && type == 4 ? "Spent " : spent && type == 12 ? "Broken " : spent && type == 21 ? "Used " : NULL;
    if (prefix)
    {
        int n = snprintf(base, sizeof base, "%s%s", prefix, name);
        for (int k = (int)strlen(prefix); k < n && k < (int)sizeof base; k++) if (base[k] >= 'A' && base[k] <= 'Z') base[k] = (char)(base[k] + 32);
    }
    else snprintf(base, sizeof base, "%s", name);
    if (type == 33 && liquid >= 0)
    {
        char what[64];
        snprintf(what, sizeof what, "%s", items_name(CAT_OBJECT, liquid));
        for (char *k = what; *k; k++) if (*k >= 'A' && *k <= 'Z') *k = (char)(*k + 32);
        size_t at = strlen(base);
        snprintf(base + at, sizeof base - at, " of %s", what);
    }
    if (quantity > 1) snprintf(out, size, "%d %s", quantity, base);
    else snprintf(out, size, "%s", base);
}

static void item_label(const Item *it, char *out, size_t size)
{
    int start = -1;
    if (items_category(it) == CAT_OBJECT)
    {
        cJSON *o;
        cJSON_ArrayForEach(o, get(get(project(), "Objects"), "Objects")) if (num(o, "Id", -2) == items_item_id(it)) start = num(get(o, "Liquid"), "StartsFullOfId", -1);
    }
    display_name(items_category(it), items_item_id(it), items_quantity(it), items_spent(it), items_liquid(it, start), out, size);
}

static void draw_pack(uint32_t *pixels, const Gump *g)
{
    int w, h;
    size_of(g, &w, &h);
    fill(pixels, g->x, g->y, w, h, 0xEE1A1A1Au);
    const Font *f = font_get("InGameFont");
    Item *loose[64];
    int n = items_loose(g->characterId, loose, 64), lh = font_line_height(f) + 1;
    for (int i = 0; i < n; i++)
    {
        if (being_dragged(loose[i])) continue;
        char text[96];
        item_label(loose[i], text, sizeof text);
        font_draw(f, pixels, g->x + 6, g->y + 6 + i * lh, text, 0);
    }
}

/* Ultima 8 (U8GameWindow.U8Equip, Pentagram's PaperdollGump::DraggingItem): while something is dragged over a paperdoll, the slot it
   would go to - the closest free one it fits - shows it see-through. */
static void draw_equip_preview(uint32_t *pixels)
{
    for (int i = gumpCount - 1; i >= 0; i--)
    {
        Gump *g = &gumps[i];
        if (g->kind != G_DOLL) continue;
        double s = scale_of(g);
        if (mouseX < g->x || mouseY < g->y || mouseX >= g->x + DOLL_W * s || mouseY >= g->y + DOLL_H * s) continue;
        double px = (mouseX - g->x) / s, py = (mouseY - g->y) / s, best = SLOT_DROP_RADIUS * SLOT_DROP_RADIUS, bx = 0, by = 0;
        int keys[64], n = slot_keys(g->characterId, keys), slot = -1;
        for (int k = 0; k < n; k++)
        {
            double sx, sy;
            Item *in = items_in_slot(g->characterId, keys[k]);
            if ((in && in != drag.item) || !slot_spot(g->characterId, keys[k], &sx, &sy)) continue;
            if (drag.item && !items_fits_slot(g->characterId, drag.item, keys[k])) continue;
            double cx = keys[k] >= 100 ? sx + 30 : sx + 16, cy = keys[k] >= 100 ? sy + 11 : sy + 16, d = (px - cx) * (px - cx) + (py - cy) * (py - cy);
            if (d < best) { best = d; slot = keys[k]; bx = sx; by = sy; }
        }
        if (slot >= 0)
        {
            const Picture *p = sprite_now(ghost);
            if (p) world_blit_alpha(pixels, p, g->x + (int)(bx * s), g->y + (int)(by * s), (int)(p->width * s + 0.5), (int)(p->height * s + 0.5), 128);
        }
        return;
    }
}

void gumps_draw(uint32_t *pixels, uint32_t ms)
{
    nowMs = ms;
    dolls_draw_hud(pixels, ms); /* always on screen: under every window */
    for (int i = 0; i < gumpCount; i++)
    {
        if (gumps[i].kind == G_DOLL) draw_doll(pixels, &gumps[i]);
        else if (gumps[i].kind == G_STATS) draw_stats(pixels, &gumps[i]);
        else if (gumps[i].kind == G_BOX) draw_box(pixels, &gumps[i]);
        else draw_pack(pixels, &gumps[i]);
    }
    if (u8_on() && dragging && ghost) draw_equip_preview(pixels); /* Ultima 8: see-through on the slot it would go to */
    dolls_draw(pixels, ms); /* PaperDoll Editor paperdolls, over the inventory windows */
    { int attachedId = -1; for (int i = 0; i < gumpCount; i++) if (gumps[i].kind == G_STATS && (attachedId = num(stats_doll(gumps[i].characterId), "ControlsDesignId", -1)) >= 0) dolls_place_attached(attachedId, gumps[i].x, gumps[i].y); }
    const Font *f = font_get("InGameFont");
    for (int i = 0; i < 8; i++) if (labels[i].until > ms && labels[i].text[0]) font_draw(f, pixels, labels[i].x, labels[i].y, labels[i].text, 0);
    if (dragging && ghost)
    {
        const Picture *p = sprite_now(ghost);
        if (p) world_blit(pixels, p, mouseX - grabX, mouseY - grabY, quantize(p->width), quantize(p->height));
    }
    magic_draw_book(pixels, ms); /* the open spellbook, over every window */
    books_draw(pixels, ms); /* a book being read */
    mechanisms_draw(pixels); /* a map being looked at */
    prompt_draw(pixels, ms); /* a question being answered */
}

static void show_label(const char *text, int x, int y)
{
    int slot = 0;
    for (int i = 0; i < 8; i++) if (labels[i].until <= nowMs) { slot = i; break; }
    const Font *f = font_get("InGameFont");
    int w = font_text_width(f, text);
    x -= w / 2;
    if (x < 0) x = 0;
    if (x + w > SCREEN_W) x = SCREEN_W - w;
    if (y < 0) y = 0;
    snprintf(labels[slot].text, sizeof labels[slot].text, "%s", text);
    labels[slot].x = x; labels[slot].y = y; labels[slot].until = nowMs + 2000;
}

/* ---------------- What the mouse is on ---------------- */

static Target hit(int x, int y)
{
    Target t = { T_NONE, -1, -1, 0, -1, NULL, -1, -1 };
    {
        int w, p;
        Item *it;
        int on = dolls_hit(x, y, &w, &p, &it);
        if (on) { t.kind = on == 1 ? T_DOLL_PART : on == 2 ? T_DOLL_ITEM : T_DOLL_BODY; t.doll = w; t.part = p; t.item = it; return t; }
        if (dolls_modal_open()) return t; /* a modal paperdoll: nothing else can be clicked */
    }
    for (int gi = gumpCount - 1; gi >= 0; gi--)
    {
        Gump *g = &gumps[gi];
        int w, h;
        size_of(g, &w, &h);
        if (x < g->x || y < g->y || x >= g->x + w || y >= g->y + h) continue;
        double s = scale_of(g);
        t.gump = gi;
        if (g->kind == G_PACK)
        {
            Item *loose[64];
            int n = items_loose(g->characterId, loose, 64), row = (y - g->y - 6) / (font_line_height(font_get("InGameFont")) + 1);
            if (y >= g->y + 6 && row >= 0 && row < n) { t.kind = T_ROW; t.item = loose[row]; return t; }
            t.kind = T_GUMP;
            return t;
        }
        if (g->kind == G_BOX)
        {
            Item **contents;
            int n = items_contents(g->box, &contents);
            for (int i = n - 1; i >= 0; i--)
            {
                double ix, iy;
                int iw, ih;
                items_spot(contents[i], &ix, &iy);
                item_size(contents[i], &iw, &ih);
                if (solid_at(sprite_now(item_look(contents[i])), g->x + (int)(ix * s), g->y + (int)(iy * s), iw, ih, x, y)) { t.kind = T_BOX_ITEM; t.item = contents[i]; return t; }
            }
            const Picture *body = sprite_now(sprite_find(str(g->data, "PaperDollSpriteGroup"), str(g->data, "PaperDollSpriteName")));
            if (!body || solid_at(body, g->x, g->y, w, h, x, y)) { t.kind = T_GUMP; return t; }
            t.gump = -1;
            continue; /* see-through: what's behind */
        }
        /* a paperdoll: the exit button, a slot's thing, an empty slot under the body art, the body */
        if (g->kind == G_STATS)
        {
            int cx, cy, cw, ch;
            const Picture *close = stats_close(g, &cx, &cy, &cw, &ch);
            if (close && x >= cx && y >= cy && x < cx + cw && y < cy + ch) { t.kind = T_EXIT; return t; }
            t.kind = T_GUMP;
            return t;
        }
        for (int b = 4; b >= 0; b--)
        {
            int bx, by, bw, bh;
            const Picture *pic = button_look(g, b, &bx, &by, &bw, &bh);
            if (pic && solid_at(pic, bx, by, bw, bh, x, y)) { t.kind = T_BUTTON; t.slotKey = b; return t; }
        }
        cJSON *pd = paperdoll_of(g->characterId);
        const Picture *exitPic = sprite_now(sprite_find(str(pd, "ExitButtonSpriteGroup"), str(pd, "ExitButtonSpriteName")));
        int ownExit = flag(pd, "ExitButtonOwnSize") && exitPic;
        int ex = g->x + (int)(dbl(pd, "ExitButtonX", DOLL_W - 28) * s), ey = g->y + (int)(dbl(pd, "ExitButtonY", 4) * s), exw = (int)((ownExit ? exitPic->width * DOLL_COUNTER : 24) * s + 0.5), exh = (int)((ownExit ? exitPic->height * DOLL_COUNTER : 24) * s + 0.5);
        if (x >= ex && y >= ey && x < ex + exw && y < ey + exh) { t.kind = T_EXIT; return t; }
        {
            cJSON *dollLink;
            int linkIndex = 0;
            cJSON_ArrayForEach(dollLink, get(pd, "DollLinks"))
            {
                if (num(dollLink, "Way", 0) == 0)
                {
                    const Picture *pic = link_picture(get(dollLink, "Sprite"), 0);
                    int lx = g->x + (int)(dbl(dollLink, "X", 0) * s), ly = g->y + (int)(dbl(dollLink, "Y", 0) * s);
                    if (pic && x >= lx && y >= ly && x < lx + (int)(pic->width * DOLL_COUNTER * s + 0.5) && y < ly + (int)(pic->height * DOLL_COUNTER * s + 0.5)) { t.kind = T_LINK; t.slotKey = linkIndex; return t; }
                }
                linkIndex++;
            }
        }
        int keys[64], n = drawn_keys(g, keys);
        for (int i = n - 1; i >= 0; i--) /* the topmost drawn first */
        {
            Item *it = items_in_slot(g->characterId, keys[i]);
            double sx, sy;
            if (!it || !slot_spot(g->characterId, keys[i], &sx, &sy)) continue;
            const Picture *pic; int wx, wy, ww, wh;
            if (worn_look(g, it, keys[i], &pic, &wx, &wy, &ww, &wh)) { if (solid_at(pic, wx, wy, ww, wh, x, y)) { t.kind = T_SLOT; t.slotKey = keys[i]; t.item = it; return t; } continue; }
            int iw, ih;
            item_size(it, &iw, &ih);
            if (solid_at(sprite_now(item_look(it)), g->x + (int)(sx * s), g->y + (int)(sy * s), iw, ih, x, y)) { t.kind = T_SLOT; t.slotKey = keys[i]; t.item = it; return t; }
        }
        const Picture *body = sprite_now(sprite_find(str(pd, "BodySpriteGroup"), str(pd, "BodySpriteName")));
        if (body && !solid_at(body, g->x, g->y, w, h, x, y)) { t.gump = -1; continue; }
        double dx = (x - g->x) / s, dy = (y - g->y) / s;
        for (int i = 0; i < n; i++)
        {
            double sx, sy;
            if (keys[i] >= 100 || items_in_slot(g->characterId, keys[i]) || !slot_spot(g->characterId, keys[i], &sx, &sy)) continue;
            if (dx >= sx - 4 && dx < sx + 36 && dy >= sy - 4 && dy < sy + 36) { t.kind = T_SLOT; t.slotKey = keys[i]; return t; }
        }
        t.kind = T_GUMP;
        return t;
    }
    int actor, uid;
    world_hit(x, y, &actor, &uid);
    if (actor >= 0) { t.kind = T_ACTOR; t.actor = actor; return t; }
    if (uid) { t.kind = T_THING; t.uid = uid; }
    return t;
}

static int same_target(const Target *a, const Target *b)
{
    return a->kind == b->kind && a->gump == b->gump && a->slotKey == b->slotKey && a->uid == b->uid && a->actor == b->actor && a->item == b->item && a->doll == b->doll && a->part == b->part;
}

/* ---------------- Click and double click ---------------- */

static const char *thing_name(int uid, char *buf, size_t size)
{
    int category, itemId, quantity, x, y, instance;
    world_thing_info(uid, &category, &itemId, &quantity, &x, &y, &instance);
    if (category == CAT_CONTAINER && itemId <= -1000)
    {
        snprintf(buf, size, "Body of %s", str(character_json(-1000 - itemId), "Name"));
        return buf;
    }
    display_name(category, itemId, quantity, category == CAT_OBJECT && world_thing_spent(uid), category == CAT_OBJECT ? world_thing_liquid(uid) : -1, buf, size);
    return buf;
}

static void identify(const Target *t)
{
    char name[96];
    if (u6_hud() && (t->kind == T_THING || t->kind == T_ACTOR)) { if (t->kind == T_ACTOR || world_thing_there(t->uid)) u6_click_look(t->kind == T_ACTOR ? t->actor : -1, t->kind == T_THING ? t->uid : 0); return; } /* Ultima 6: "Look-" in the text area, not a name over it */
    switch (t->kind)
    {
        case T_THING:
            if (world_thing_there(t->uid)) world_bark_thing(t->uid, thing_name(t->uid, name, sizeof name), 2000);
            if (u8_on() && world_thing_there(t->uid) && world_thing_object_id(t->uid) >= 0) events_object_event(t->uid, 20 /* By Look (Ultima 8) */, -1);
            break;
        case T_ACTOR:
        {
            const char *n = str(character_json(world_actor_character(t->actor)), "Name");
            world_bark(t->actor, t->actor == 0 && !n[0] ? "Yourself" : n, 2000);
            break;
        }
        case T_DOLL_PART:
            if (t->doll < dolls_window_count() && dolls_part_name(t->doll, t->part)[0]) { show_label(dolls_part_name(t->doll, t->part), mouseX, mouseY - 12); game_log(dolls_part_name(t->doll, t->part)); }
            break;
        case T_DOLL_ITEM:
            if (t->item && t->doll < dolls_window_count()) { item_label(t->item, name, sizeof name); show_label(name, mouseX, mouseY - 12); game_log(name); }
            break;
        case T_SLOT: case T_ROW: case T_BOX_ITEM:
            if (t->item && items_alive(t->item) && t->gump < gumpCount)
            {
                item_label(t->item, name, sizeof name);
                show_label(name, mouseX, mouseY - 12);
                game_log(name);
            }
            break;
    }
}

/* Use a carried thing that fits a spot somewhere: "On what?" - and on that object it goes (U6GameWindow.ThingsOn.cs UseToPutOn - b1122). */
static Item *putOnItem;
static cJSON *put_on_def(int id)
{
    cJSON *o;
    cJSON_ArrayForEach(o, get(get(project(), "Objects"), "Objects")) if (num(o, "Id", -2) == id) return o;
    return NULL;
}
static void put_on_target(void *context, const GumpsPick *pick)
{
    (void)context;
    Item *it = putOnItem;
    putOnItem = NULL;
    if (!it || !items_alive(it)) return;
    int id = items_item_id(it);
    char line[160], name[64];
    item_label(it, name, sizeof name);
    if (pick->uid > 0 && world_reachable_thing(pick->uid) && world_spot_put(pick->uid, id))
    {
        cJSON *holder = put_on_def(world_thing_object_id(pick->uid));
        items_use_up_one(it);
        snprintf(line, sizeof line, "\"%s\" is on \"%s\" now.", name, holder ? str(holder, "Name") : "it");
        game_log(line);
    }
    else game_log("Not possible.");
}

/* Double-clicking something carried: a container opens; a book or an object - its own By Use events, a light lit or put out. */
static void use_carried(Item *it)
{
    int category = items_category(it), id = items_item_id(it);
    if (category == CAT_CONTAINER) { open_box(it, 0); return; }
    if (category == CAT_OBJECT && events_fire_item(category, id, 32 /* Execute On Use Self - b1097: no "On what?" */)) return;
    if (category == CAT_OBJECT && dolls_use_item(it, 0)) return; /* its paperdoll (its own By Use first) */
    if (category == CAT_OBJECT && mechanisms_use_carried(it)) return; /* a key, lockpick, keychain, sextant, map, clock, instrument */
    if (category == CAT_OBJECT && magic_use_carried(it)) return; /* a potion, food, a useable object, a spellbook */
    if (events_fire_item(category, id, TR_USE)) return;
    if (category == CAT_OBJECT && items_use_light(it)) return;
    if (category == CAT_OBJECT && world_spot_free_for(id)) /* a thing that goes on a spot: "On what?" (b1122) */
    {
        char prompt[96], name[64];
        item_label(it, name, sizeof name);
        snprintf(prompt, sizeof prompt, "Use \"%s\" on what?", name);
        putOnItem = it;
        gumps_choose_target(prompt, put_on_target, &putOnItem);
        return;
    }
    if (category == CAT_BOOK) books_read(id); /* no By Use page of its own: it's read */
}

static void use_target(const Target *t)
{
    if (vitals_incapacitated(world_actor_character(0))) { game_log("You are unconscious."); return; }
    if (u6_hud() && (t->kind == T_THING || t->kind == T_ACTOR)) { u6_multi_use(t->kind == T_ACTOR ? t->actor : -1, t->kind == T_THING ? t->uid : 0); return; } /* Ultima 6: talk, use or attack - from the next square */
    switch (t->kind)
    {
        case T_ACTOR:
            if (t->actor == 0) gumps_open_paperdoll(world_actor_character(0)); /* Exult: double-clicking the avatar opens their inventory */
            else use_actor(t->actor);
            break;
        case T_THING:
        {
            int category, itemId, quantity, x, y, instance;
            world_thing_info(t->uid, &category, &itemId, &quantity, &x, &y, &instance);
            if (!world_reachable_thing(t->uid)) { gumps_refuse(P_BLOCKED, "You can't reach that from here."); return; } /* Game_window::double_clicked: blocked */
            use_thing(t->uid);
            break;
        }
        case T_SLOT:
        {
            Gump *g = &gumps[t->gump];
            if (t->item) use_carried(t->item);
            else if (t->slotKey == 13) open_pack(g->characterId); /* Exult: an empty backpack slot opens their own general contents */
            break;
        }
        case T_ROW: case T_BOX_ITEM: if (t->item && items_alive(t->item)) use_carried(t->item); break;
        case T_DOLL_PART: if (t->doll < dolls_window_count()) dolls_double_click(t->doll, t->part); break;
        case T_DOLL_ITEM: if (t->item) use_carried(t->item); break;
    }
}

static void click_released(const Target *t)
{
    if (t->kind == T_EXIT) { close_gump(t->gump); return; }
    if (t->kind == T_LINK && t->gump >= 0 && t->gump < gumpCount)
    {
        /* a link's button: opens its paperdoll, or closes it if it's open */
        const Gump *lg = &gumps[t->gump];
        cJSON *link = cJSON_GetArrayItem(get(paperdoll_of(lg->characterId), "DollLinks"), t->slotKey);
        sound_play(num(link, "ClickSoundResourceId", -1));
        if (dolls_linked_open(lg->characterId, num(link, "DesignId", -1))) dolls_close_linked(lg->characterId, num(link, "DesignId", -1));
        else open_link(lg, link);
        return;
    }
    if (t->kind == T_BUTTON)
    {
        Target now = hit(mouseX, mouseY);
        if (now.kind == T_BUTTON && now.gump == t->gump && now.slotKey == t->slotKey) press_button(t->gump, t->slotKey);
        lastClick.kind = T_NONE;
        return;
    }
    if (t->kind == T_DOLL_PART && t->doll < dolls_window_count() && dolls_part_acts_on_click(t->doll, t->part))
    {
        /* buttons, switches, sliders, controls act at once; a second click in time is a double click too (a save loads) */
        int twice = lastClick.kind != T_NONE && same_target(&lastClick, t) && sinceClick < DOUBLE_CLICK_MS;
        dolls_click(t->doll, t->part, mouseX, mouseY);
        identifyIn = -1;
        if (twice) { lastClick.kind = T_NONE; if (t->doll < dolls_window_count()) dolls_double_click(t->doll, t->part); }
        else { lastClick = *t; sinceClick = 0; }
        return;
    }
    if (t->kind == T_DOLL_BODY) { lastClick.kind = T_NONE; return; }
    if (t->kind == T_NONE && !u6_hud()) /* an empty square double-clicked: its map event's By Use page (the spring cleaning, b899) */
    {
        static int emptyX = -1, emptyY = -1; static double emptyAt = -1e9;
        int cx, cy, cf, px, py, pf;
        world_screen_cell(mouseX, mouseY, &cx, &cy, &cf);
        world_player_cell(&px, &py, &pf);
        double nowMs = (double)platform_ticks();
        if (cx == emptyX && cy == emptyY && nowMs - emptyAt < DOUBLE_CLICK_MS && nowMs >= emptyAt)
        {
            emptyX = -1;
            if (abs(cx - px) <= 2 && abs(cy - py) <= 2) events_use_square(cx, cy);
            else gumps_refuse(P_BLOCKED, "You can't reach that from here.");
        }
        else { emptyX = cx; emptyY = cy; emptyAt = nowMs; }
    }
    if (t->kind == T_GUMP || t->kind == T_NONE) { lastClick.kind = T_NONE; return; }
    if (lastClick.kind != T_NONE && same_target(&lastClick, t) && sinceClick < DOUBLE_CLICK_MS)
    {
        lastClick.kind = T_NONE;
        identifyIn = -1;
        use_target(t);
        return;
    }
    lastClick = *t;
    sinceClick = 0;
    pendingIdentify = *t;
    identifyIn = DOUBLE_CLICK_MS; /* Exult: identify waits out the double-click window */
}

/* ---------------- Dragging ---------------- */


static int start_drag(const Target *t)
{
    if (u8_on() && gumps_throwing()) { gumps_refuse(P_BLOCKED, "Wait - something is still in the air."); return 0; } /* Ultima 8: one throw at a time */
    if (vitals_incapacitated(world_actor_character(0)) || vitals_game_over()) return 0;
    memset(&drag, 0, sizeof drag);
    if (t->kind == T_THING)
    {
        int x, y, instance, uid = t->uid;
        if (world_thing_kit_body(uid)) /* a piece of an Object Kit: the whole body is lifted, as one thing (world_kit_lift) */
        {
            int body = world_thing_kit_body(uid);
            if (!world_reachable_thing(uid)) { gumps_refuse(P_BLOCKED, "You can't reach that from here."); return 0; }
            if (!items_can_lift(4, world_kit_object(body))) { gumps_refuse(P_TOO_HEAVY, "That's too heavy to move."); return 0; }
            uid = world_kit_lift(body);
            if (uid < 0) return 0;
            ((Target *)t)->uid = uid;
        }
        world_thing_info(t->uid, &drag.category, &drag.itemId, &drag.quantity, &x, &y, &instance);
        if (!u6_can_drag(x, y)) { memset(&drag, 0, sizeof drag); return 0; } /* Ultima 6: only from the next square */
        if (!items_can_lift(drag.category, drag.itemId)) { gumps_refuse(P_TOO_HEAVY, "That's too heavy to move."); return 0; }
        if (world_thing_occupied(t->uid)) { gumps_refuse(P_TOO_HEAVY, "Someone is on it - it's too heavy to move."); return 0; }
        if (!world_reachable_thing(t->uid)) { gumps_refuse(P_BLOCKED, "You can't reach that from here."); return 0; }
        drag.fromMap = 1; drag.uid = t->uid;
        ghost = world_thing_sprite(t->uid);
    }
    else if (t->kind == T_DOLL_ITEM && t->item)
    {
        drag.item = t->item; drag.dollState = dolls_window_state(t->doll); drag.dollPart = t->part;
        drag.category = items_category(t->item); drag.itemId = items_item_id(t->item); drag.quantity = items_quantity(t->item);
        ghost = item_look(t->item);
    }
    else if (t->kind == T_DOLL_PART && dolls_part_draggable(t->doll, t->part) && dolls_part_look(t->doll, t->part))
    {
        /* a part dragged onto another (a key part onto a keyhole): it goes back when let go */
        drag.partDragged = 1; drag.partDoll = t->doll; drag.dollPart = t->part; drag.dollState = dolls_window_state(t->doll);
        ghost = dolls_part_look(t->doll, t->part);
        const Picture *gp = sprite_now(ghost);
        grabX = gp ? gp->width / 2 : 8; grabY = gp ? gp->height / 2 : 8;
        identifyIn = -1; lastClick.kind = T_NONE;
        return 1;
    }
    else if ((t->kind == T_SLOT || t->kind == T_ROW || t->kind == T_BOX_ITEM) && t->item)
    {
        if (t->kind == T_SLOT && items_cursed(t->item)) { gumps_refuse(P_RED_X, items_cursed_text(t->item)); return 0; } /* a cursed item won't come off (Lift Curse) */
        if (t->kind == T_BOX_ITEM && gumps[t->gump].uid > 0)
        {
            int c, i, q, x, y, n;
            world_thing_info(gumps[t->gump].uid, &c, &i, &q, &x, &y, &n);
            if (!world_reachable_thing(gumps[t->gump].uid)) { gumps_refuse(P_OUT_OF_RANGE, "That's out of reach."); return 0; }
        }
        drag.item = t->item;
        drag.category = items_category(t->item); drag.itemId = items_item_id(t->item); drag.quantity = items_quantity(t->item);
        ghost = item_look(t->item);
    }
    else return 0;
    const Picture *p = sprite_now(ghost);
    grabX = p ? quantize(p->width) / 2 : 8; grabY = p ? quantize(p->height) / 2 : 8;
    identifyIn = -1;
    lastClick.kind = T_NONE;
    events_fire_item(drag.category, drag.itemId, TR_PICKUP);
    return 1;
}

/* The dragged thing in hand: off its map spot (kept parked till it lands) or out of where it was carried. */
static Item *lift(ItemPlace *from)
{
    if (drag.dollState) { drag.dollIndex = dolls_take_item(drag.dollState, drag.dollPart, drag.item); return drag.dollIndex >= 0 ? drag.item : NULL; }
    if (drag.fromMap) return items_unpark(drag.uid, drag.category, drag.itemId, world_thing_quantity(drag.uid));
    return items_detach(drag.item, from) ? drag.item : NULL;
}

static void put_back(Item *it, const ItemPlace *from)
{
    if (drag.dollState) { dolls_restore_item(drag.dollState, drag.dollPart, it, drag.dollIndex); return; }
    if (drag.fromMap) items_repark(drag.uid, it);
    else items_restore(from, it);
}

static Item *landingInto; /* the container a thing is being put into (landed: no "taken out" for a move inside it) */
static void landed(Item *it, const ItemPlace *from)
{
    if (from && from->holder && from->holder != landingInto && items_category(from->holder) == 5) /* out of a container: its By Item Taken Out (b899) */
        events_fire_item(5, items_item_id(from->holder), 29);
    if (drag.dollState) { dolls_item_taken(drag.dollState, drag.dollPart, drag.item); return; } /* taken out of a paperdoll's slot: By Taken Out */
    if (drag.fromMap) world_thing_remove(drag.uid);
    else items_detach_done(from, drag.category, drag.itemId); /* what was dragged: the item itself may already be joined to another stack */
}

/* CanContainerAccept and the rest: a refusal shows its pointer - too heavy, inside itself (Red X), otherwise Won't Fit (a full container, no volume left). */
static void refused(const char *why)
{
    if (!why || !why[0]) return;
    gumps_refuse(strncmp(why, "Too heavy", 9) == 0 ? P_TOO_HEAVY : strstr(why, "inside itself") ? P_RED_X : P_WONT_FIT, why);
}

static int navigate_sound(int characterId) { sound_play(num(paperdoll_of(characterId), "NavigateSoundResourceId", -1)); return 1; }

/* DropOnCharacter: the character's own add rules. */
static int drop_on_character(int characterId)
{
    cJSON *who = character_json(characterId);
    if (cJSON_IsFalse(get(who, "IsHuman"))) { char no[96]; snprintf(no, sizeof no, "%s can't be given things.", str(who, "Name")); gumps_refuse(P_RED_X, no); return 0; } /* not human: it goes back */
    ItemPlace from;
    Item *it = lift(&from);
    if (!it) return 0;
    char name[96];
    snprintf(name, sizeof name, "%s", items_name(drag.category, drag.itemId));
    if (!items_give_to(characterId, it)) { refused(items_refusal()); put_back(it, &from); return 0; }
    landed(NULL, &from);
    navigate_sound(characterId);
    char line[140];
    snprintf(line, sizeof line, "Picked up \"%s\".", name);
    game_log(line);
    return 1;
}

static int drop_into(Item *bag, int atSpot, double x, double y)
{
    if (bag == drag.item) return 0;
    ItemPlace from;
    Item *it = lift(&from);
    if (!it) return 0;
    char name[96];
    snprintf(name, sizeof name, "%s", items_name(drag.category, drag.itemId));
    if (!items_put_into(bag, it, atSpot, x, y)) { refused(items_refusal()); put_back(it, &from); return 0; }
    landingInto = bag;
    landed(NULL, &from);
    landingInto = NULL;
    if (from.holder != bag && items_category(bag) == 5) events_fire_item(5, items_item_id(bag), 28); /* its By Item Put In (the spring cleaning, b899) */
    cJSON *data = container_def(items_item_id(bag));
    sound_play(num(data, "NavigateSoundResourceId", -1));
    char line[200];
    snprintf(line, sizeof line, "You put \"%s\" into \"%s\".", name, str(data, "Name"));
    game_log(line);
    return 1;
}

static int drop_on_box(int gi, const Target *under)
{
    Gump *g = &gumps[gi];
    if (g->uid > 0)
    {
        int c, i, q, x, y, n;
        world_thing_info(g->uid, &c, &i, &q, &x, &y, &n);
        if (!world_reachable_thing(g->uid)) { gumps_refuse(P_OUT_OF_RANGE, "That's out of reach."); return 0; }
    }
    double s = scale_of(g), fx = (mouseX - grabX - g->x) / s, fy = (mouseY - grabY - g->y) / s;
    double ax, ay, aw, ah;
    frame_bounds(g->data, &ax, &ay, &aw, &ah);
    fx = fmin(fmax(fx, ax), ax + fmax(0, aw - 32)); fy = fmin(fmax(fy, ay), ay + fmax(0, ah - 32));
    /* a container icon under the drop point takes it first */
    if (under->kind == T_BOX_ITEM && under->item && under->item != drag.item && items_category(under->item) == CAT_CONTAINER) return drop_into(under->item, 0, 0, 0);
    if (!drag.fromMap && drag.item)
    {
        int ch, slot;
        Item *holder;
        if (items_where(drag.item, &ch, &holder, &slot) && holder == g->box)
        {
            if (flag(g->data, "IsBodyContainer")) { gumps_refuse(P_WONT_FIT, "Things can be taken out of a body, but not put back in."); return 0; }
            items_set_spot(drag.item, fx, fy, 0); /* moved within the window: on top of the pile */
            items_stack_at_top(g->box, drag.item);
            sound_play(num(g->data, "NavigateSoundResourceId", -1));
            return 1;
        }
    }
    return drop_into(g->box, 1, fx, fy);
}

/* Paperdoll_gump::add: a container in the slot under the drop point takes it; else the closest free slot it fits; else the character's add rules. */
static int drop_on_doll(int gi, const Target *under)
{
    Gump *g = &gumps[gi];
    /* the same kind of stack in the slot under the pointer: joined, if the total stays within 100 (Game_object::drop) */
    if (under->kind == T_SLOT && under->item && under->item != drag.item && drag.category == CAT_OBJECT && items_category(under->item) == CAT_OBJECT
        && items_item_id(under->item) == drag.itemId && items_stackable(CAT_OBJECT, drag.itemId) && items_quantity(under->item) + drag.quantity <= 100)
    {
        ItemPlace from;
        Item *it = lift(&from);
        if (!it) return 0;
        if (!items_check_weight(g->characterId, it)) { refused(items_refusal()); put_back(it, &from); return 0; }
        items_set_quantity(under->item, items_quantity(under->item) + items_quantity(it));
        landed(NULL, &from);
        items_free(it);
        navigate_sound(g->characterId);
        return 1;
    }
    if (under->kind == T_SLOT && under->item && under->item != drag.item && items_category(under->item) == CAT_CONTAINER) return drop_into(under->item, 0, 0, 0);
    double s = scale_of(g), px = (mouseX - g->x) / s, py = (mouseY - g->y) / s, best = SLOT_DROP_RADIUS * SLOT_DROP_RADIUS;
    int keys[64], n = slot_keys(g->characterId, keys), slot = -1;
    for (int i = 0; i < n; i++)
    {
        double sx, sy;
        Item *in = items_in_slot(g->characterId, keys[i]);
        if ((in && in != drag.item) || !slot_spot(g->characterId, keys[i], &sx, &sy)) continue;
        double cx = keys[i] >= 100 ? sx + 30 : sx + 16, cy = keys[i] >= 100 ? sy + 11 : sy + 16, d = (px - cx) * (px - cx) + (py - cy) * (py - cy);
        if (d < best) { best = d; slot = keys[i]; }
    }
    if (slot >= 0)
    {
        ItemPlace from;
        if (!drag.fromMap && items_in_slot(g->characterId, slot) == drag.item) return 0; /* back where it came from */
        Item *it = lift(&from);
        if (!it) return 0;
        if (items_fits_slot(g->characterId, it, slot) && items_equip_at(g->characterId, it, slot))
        {
            landed(NULL, &from);
            navigate_sound(g->characterId);
            return 1;
        }
        const char *why = items_refusal();
        if (why[0]) game_log(why);
        put_back(it, &from);
    }
    return drop_on_character(g->characterId);
}

static int drop_on_map(void);
/* ---------------- Ultima 8: throwing (U8GameWindow.U8Reach TryThrowU8, Pentagram's Item::getThrowRange, MissileTracker) ----------------
   Let go beyond reach: thrown, if within its throw range ((64 - weight + Strength)^2 / 2) with a clear path; it flies at 64 -
   weight + Strength, off by up to 4 x (30 - Dexterity) (at least 20) of Ultima 8's units, and lands where it falls - the
   ordinary drop there, without the reach. One at a time. */

static int landingThrow;
static struct { int on; Drag saved; int grabX, grabY; double landX, landY, fromX, fromY, toX, toY, durMs, elapsedMs, apex; const Sprite *look; char name[96]; } thrown;

static double payload_weight(void)
{
    if (drag.item) return items_weight_of(drag.item);
    if (drag.fromMap)
    {
        Item *parked = items_parked(drag.uid, drag.category, drag.itemId, drag.quantity);
        if (parked) return items_weight_of(parked);
    }
    return items_own_weight(drag.category, drag.itemId) * (drag.quantity > 1 ? drag.quantity : 1);
}

static int try_throw(int cellX, int cellY)
{
    double weight = payload_weight();
    int strength = combat_stat(0, 1, 10), dexterity = combat_stat(0, 2, 10);
    int speed = (int)floor(64 - weight + strength + 0.5);
    if (speed < 1) speed = 1;
    int ok = world_u8_can_throw_to(cellX, cellY, speed * speed / 2);
    if (ok == 0) { gumps_refuse(P_RED_X, "Too far to throw that."); return 0; }
    if (ok < 0) { gumps_refuse(P_BLOCKED, "Something is in the way."); return 0; }
    int inaccuracy = 4 * (30 - dexterity);
    if (inaccuracy < 20) inaccuracy = 20;
    double unitsToPx = world_tile_w() / 128.0, offX = (rand() % (2 * inaccuracy + 1) - inaccuracy) * unitsToPx, offY = (rand() % (2 * inaccuracy + 1) - inaccuracy) * unitsToPx;
    double camX, camY;
    world_camera_now(&camX, &camY);
    /* where it's let go of, on the canvas (the screen plus the camera), off by the throw: the map's offset in the diamond view */
    thrown.landX = mouseX + camX + offX - offY; thrown.landY = mouseY + camY + (offX + offY) / 2;
    world_screen_to_map(thrown.landX - camX, thrown.landY - camY, &thrown.toX, &thrown.toY);
    double px, py;
    world_actor_pixel(0, &px, &py);
    thrown.fromX = px; thrown.fromY = py - world_tile_h() / 2.0;
    double distanceUnits = sqrt((thrown.toX - px) * (thrown.toX - px) + (thrown.toY - py) * (thrown.toY - py)) / unitsToPx;
    double frames = distanceUnits / speed;
    if (frames < 4) frames = 4;
    thrown.durMs = frames * 1000 / 30; thrown.elapsedMs = 0;
    thrown.apex = 4 * frames * frames / 8 * 0.5;
    if (thrown.apex > 160) thrown.apex = 160;
    thrown.saved = drag; thrown.grabX = grabX; thrown.grabY = grabY; thrown.look = ghost;
    snprintf(thrown.name, sizeof thrown.name, "%s", items_name(drag.category, drag.itemId));
    thrown.on = 1;
    char line[140]; snprintf(line, sizeof line, "You throw \"%s\".", thrown.name);
    game_log(line);
    return 1;
}

/* UpdateThrownU8: it flies on; landed, it's put down where it came to (the drop, without the reach). */
static void thrown_update(double ms)
{
    if (!thrown.on || (thrown.elapsedMs += ms) < thrown.durMs) return;
    thrown.on = 0;
    Drag keep = drag; int keepX = mouseX, keepY = mouseY, keepGX = grabX, keepGY = grabY;
    double camX, camY;
    world_camera_now(&camX, &camY);
    drag = thrown.saved; grabX = thrown.grabX; grabY = thrown.grabY;
    mouseX = (int)floor(thrown.landX - camX); mouseY = (int)floor(thrown.landY - camY);
    landingThrow = 1; world_u8_landing(1);
    int landed = (!drag.fromMap || world_thing_there(drag.uid)) && drop_on_map();
    landingThrow = 0; world_u8_landing(0);
    drag = keep; mouseX = keepX; mouseY = keepY; grabX = keepGX; grabY = keepGY;
    if (!landed) { char line[140]; snprintf(line, sizeof line, "\"%s\" bounces back.", thrown.name); game_log(line); }
}

/* The thing in the air, drawn by its middle, up and down again (a lift's shift is a straight rise in the diamond view). */
void gumps_draw_thrown(uint32_t *pixels)
{
    if (!thrown.on) return;
    double t = thrown.durMs > 0 ? thrown.elapsedMs / thrown.durMs : 1;
    if (t > 1) t = 1;
    double x = thrown.fromX + (thrown.toX - thrown.fromX) * t, y = thrown.fromY + (thrown.toY - thrown.fromY) * t;
    world_draw_center(pixels, sprite_now(thrown.look), x, y, thrown.apex * 4 * t * (1 - t));
}

int gumps_throwing(void) { return thrown.on; }
static int thrownMapThing(void) { return thrown.on && thrown.saved.fromMap ? thrown.saved.uid : 0; } /* the thing waits out of sight where it was till it lands */

static int drop_on_map(void)
{
    if (!landingThrow && (mouseX < 0 || mouseY < 0 || mouseX >= SCREEN_W || mouseY >= SCREEN_H)) { gumps_refuse(P_RED_X, "You can't drop that there."); return 0; } /* (a thrown thing lands wherever the view is now) */
    int actor, uid;
    world_hit(mouseX, mouseY, &actor, &uid);
    /* onto the avatar, or a party member standing there: theirs */
    if (actor == 0) return drop_on_character(world_actor_character(0));
    if (actor > 0 && items_in_party(world_actor_character(actor)) && !vitals_dead(world_actor_character(actor)))
    {
        if (u8_on() && !world_u8_reaches_actor(actor)) /* Ultima 8: handed over only within reach (U8Reach) */
        {
            char line[140]; snprintf(line, sizeof line, "%s is too far away to hand it to.", world_actor_name(actor));
            gumps_refuse(P_BLOCKED, line);
            return 0;
        }
        return drop_on_character(world_actor_character(actor));
    }
    int x, y, fl;
    world_screen_cell(mouseX, mouseY, &x, &y, &fl); /* the ghost's middle */
    if (x < 0 || y < 0 || x >= world_map_w() || y >= world_map_h()) { gumps_refuse(P_RED_X, "You can't drop that there."); return 0; }
    int px, py, pf;
    world_actor_cell(0, &px, &py, &pf);
    if (u8_on() && !landingThrow && !world_reachable(x, y, world_actor_lift(0))) return try_throw(x, y); /* Ultima 8 (GameMapGump::DropItem): beyond reach it's thrown, if it can be */
    if (!world_reachable(x, y, world_actor_lift(0))) { gumps_refuse(P_BLOCKED, "You can't reach that from here."); return 0; }
    if (u6_on() && !world_sight_line_clear(px, py, x, y)) { gumps_refuse(P_BLOCKED, "Not possible."); return 0; } /* Ultima 6: not through a wall (Nuvie's lineTest) */
    if (drag.fromMap && !world_thing_there(drag.uid)) return 0;
    /* a stack of the same stackable thing grows: what's under the pointer first (drag.cc drop_on_map: found->drop), else one on the cell it lands on */
    int stack = drag.category == CAT_OBJECT ? world_thing_at_cell(CAT_OBJECT, drag.itemId, x, y, drag.fromMap ? drag.uid : 0) : 0;
    if (drag.category == CAT_OBJECT && uid && (!drag.fromMap || uid != drag.uid) && world_thing_object_id(uid) == drag.itemId && world_thing_quantity(uid) + drag.quantity <= 100) stack = uid;
    if (stack && items_stackable(drag.category, drag.itemId) && world_thing_quantity(stack) + drag.quantity <= 100)
    {
        ItemPlace from;
        Item *it = lift(&from);
        if (!it) return 0;
        landed(it, &from);
        world_thing_add_quantity(stack, items_quantity(it));
        items_free(it);
        sound_play(num(get(get(project(), "Settings"), "Sounds"), "DropOnMapSoundId", -1));
        events_fire_item(drag.category, drag.itemId, drag.category == 4 ? (drag.fromMap ? 31 : 30) : TR_DROP); /* an object: By Pushed / Moved, By Put Down (b899) */
        traps_dropped(stack, drag.category, drag.itemId); /* By Item Dropped On It */
        return 1;
    }
    /* things on it (b1104): dropped on an object with a free spot that takes it - it goes on the spot */
    if (!drag.fromMap && drag.category == 4)
    {
        int holder = world_spot_put_at(x, y, drag.itemId);
        if (holder)
        {
            ItemPlace from;
            Item *it = lift(&from);
            if (it) { landed(it, &from); items_free(it); }
            sound_play(num(get(get(project(), "Settings"), "Sounds"), "DropOnMapSoundId", -1));
            events_object_event(holder, 34 /* By Item Put On */, -1);
            return 1;
        }
    }
    /* a closed container there (one that doesn't take things on top) takes it */
    int box = world_thing_at_cell(CAT_CONTAINER, -1, x, y, drag.fromMap ? drag.uid : 0);
    if (box)
    {
        int c, i, q, bx, by, n;
        world_thing_info(box, &c, &i, &q, &bx, &by, &n);
        cJSON *data = container_def(i);
        if (data && !flag(data, "AllowElevation")) return drop_into(items_parked(box, c, i, q), 0, 0, 0);
    }
    int put = 0;
    if (drag.fromMap)
    {
        if (!world_thing_drop_at(drag.uid, mouseX - grabX, mouseY - grabY, fl)) { gumps_refuse(P_RED_X, "You can't reach there from here."); return 0; }
        put = drag.uid;
    }
    else
    {
        ItemPlace from;
        Item *it = lift(&from);
        if (!it) return 0;
        int newUid = world_thing_put(items_category(it), items_item_id(it), items_quantity(it), x, y, fl);
        if (newUid < 0) { put_back(it, &from); gumps_refuse(P_RED_X, "You can't drop that there."); return 0; }
        if (!world_thing_drop_at(newUid, mouseX - grabX, mouseY - grabY, fl)) /* exactly where it was shown - unless that's out of reach */
        {
            world_thing_remove(newUid);
            put_back(it, &from);
            gumps_refuse(P_RED_X, "You can't reach there from here.");
            return 0;
        }
        items_park(newUid, it);
        landed(it, &from);
        put = newUid;
    }
    sound_play(num(get(get(project(), "Settings"), "Sounds"), "DropOnMapSoundId", -1));
    events_fire_item(drag.category, drag.itemId, drag.category == 4 ? (drag.fromMap ? 31 : 30) : TR_DROP); /* an object: By Pushed / Moved, By Put Down (b899) */
    if (!drag.fromMap && drag.category == CAT_CONTAINER) /* By Throw Away (b1098): a container landed more than a square from the player */
    {
        int px, py, pf; world_player_cell(&px, &py, &pf);
        int ddx = abs(x - px), ddy = abs(y - py);
        if ((ddx > ddy ? ddx : ddy) > 1) events_fire_item(drag.category, drag.itemId, 33);
    }
    if (put && world_thing_there(put)) traps_dropped(put, drag.category, drag.itemId); /* By Item Dropped On It: tiles under it, what it rests on, the cell's event */
    return 1;
}

/* For a paperdoll's drop: the dragged thing lifted, put back, landed. */
static ItemPlace dollFrom;
static Item *doll_lift(void) { return lift(&dollFrom); }
static void doll_put_back(Item *it) { put_back(it, &dollFrom); }
static void doll_landed(Item *it) { landed(it, &dollFrom); }
static int dropping;

/* Paperdoll > Use up the item just combined: one of the dragged thing, while its drop is going on. */
int gumps_use_up_combined(void)
{
    if (!dropping) return 0;
    if (drag.dollState) { Item *it = drag.item; if (items_quantity(it) > 1) { items_use_up_one(it); return 1; } int i = dolls_take_item(drag.dollState, drag.dollPart, it); if (i >= 0) items_free(it); return 1; }
    if (drag.fromMap)
    {
        if (world_thing_quantity(drag.uid) > 1) world_thing_add_quantity(drag.uid, -1);
        else { items_free(items_unpark(drag.uid, drag.category, drag.itemId, 1)); world_thing_remove(drag.uid); }
        return 1;
    }
    items_use_up_one(drag.item);
    return 1;
}

static void drop(void)
{
    Target under = hit(mouseX, mouseY);
    if (drag.partDragged) { if (under.kind == T_DOLL_PART || under.kind == T_DOLL_ITEM || under.kind == T_DOLL_BODY) { if (under.doll == drag.partDoll) dolls_part_dropped(drag.partDoll, drag.dollPart, mouseX, mouseY); } return; }
    if (under.kind == T_DOLL_PART || under.kind == T_DOLL_ITEM || under.kind == T_DOLL_BODY)
    {
        char name[96];
        snprintf(name, sizeof name, "%s", items_name(drag.category, drag.itemId));
        const DollState *payloadDoll = drag.item ? (const DollState *)items_doll(drag.item) : NULL;
        dropping = 1;
        dolls_drop(under.doll, mouseX, mouseY, mouseX - grabX, mouseY - grabY, drag.category, drag.itemId, doll_lift, doll_put_back, doll_landed, payloadDoll, name);
        dropping = 0;
        return;
    }
    if (under.gump >= 0 && (under.kind == T_BOX_ITEM || under.kind == T_ROW || under.kind == T_SLOT) && under.item && under.item != drag.item
        && events_has_combine(items_category(under.item), items_item_id(under.item)))
    {
        dropping = 1;
        events_set_used(drag.fromMap ? drag.uid : 0, drag.fromMap ? NULL : drag.item); /* the item used on it (b1065) */
        int ran = events_combine(0, items_category(under.item), items_item_id(under.item), drag.category, drag.itemId);
        events_set_used(0, NULL);
        dropping = 0;
        if (ran) return;
    }
    if (under.gump >= 0 && under.kind != T_THING && under.kind != T_ACTOR)
    {
        Gump *g = &gumps[under.gump];
        if (g->kind == G_BOX) drop_on_box(under.gump, &under);
        else if (g->kind == G_DOLL) drop_on_doll(under.gump, &under);
        else
        {
            int ch, slot;
            Item *holder;
            if (!drag.fromMap && items_where(drag.item, &ch, &holder, &slot) == 1 && ch == g->characterId && !holder && slot < 0) return; /* back onto its own list */
            drop_on_character(g->characterId);
        }
        return;
    }
    if (under.kind == T_THING && !drag.dollState)
    {
        dropping = 1;
        int sown = mechanisms_drop_on(under.uid, drag.category, drag.itemId);
        dropping = 0;
        if (sown) return;
        int c, i, q, x, y, n;
        world_thing_info(under.uid, &c, &i, &q, &x, &y, &n);
        if ((!drag.fromMap || drag.uid != under.uid) && events_has_combine(c, i))
        {
            if (!world_reachable_thing(under.uid)) { gumps_refuse(P_BLOCKED, "You can't reach that from here."); return; }
            dropping = 1;
            events_set_used(drag.fromMap ? drag.uid : 0, drag.fromMap ? NULL : drag.item); /* the item used on it (b1065) */
            int ran = events_combine(under.uid, c, i, drag.category, drag.itemId); /* its pages run; "Use up the item just combined" works while they do */
            events_set_used(0, NULL);
            dropping = 0;
            if (ran) return;
        }
    }
    drop_on_map();
}

/* ---------------- The mouse ---------------- */

static int pick_target(int x, int y);

int gumps_mouse_down(int x, int y)
{
    mouseX = x; mouseY = y;
#ifdef PS2_DIAG_SHOTS
    printf("Game: Down at %d,%d: cinema %d prompt %d books %d\n", x, y, events_cinema(), 0, 0);
#endif
    if (events_cinema()) return 1;
    if (prompt_click(x, y, platform_ticks())) return 1; /* a question being answered */
    if (books_click()) return 1; /* a book being read: the next page */
    if (mechanisms_click(x, y)) return 1; /* the sleep slider, a map being looked at, the party asleep */
    if (pick_target(x, y)) return 1; /* a target being chosen: this press picks it */
    if (magic_book_click(x, y, platform_ticks())) return 1; /* the open spellbook takes every click */
    pressed = hit(x, y);
#ifdef PS2_DIAG_SHOTS
    printf("Game: Press at %d,%d: target kind %d, window %d, part %d\n", x, y, (int)pressed.kind, pressed.doll, pressed.part);
#endif
    pressing = 1; dragging = 0; pressX = x; pressY = y;
    if (pressed.kind == T_BUTTON) { pressedButtonGump = pressed.gump; pressedButton = pressed.slotKey; }
    else pressedButton = -1; /* not a button: none shows pressed (the last one pressed - the heart - did, while the exit was held) */
    if (pressed.doll >= 0) { int top = dolls_to_front(pressed.doll); pressed.doll = top; }
    pressedDollGeneration = dolls_generation();
    if (pressed.kind == T_DOLL_BODY) { movingDoll = pressed.doll; moveDX = x - dolls_window_x(movingDoll); moveDY = y - dolls_window_y(movingDoll); pressing = 0; return 1; }
    if (pressed.kind == T_GUMP) { movingGump = to_front(pressed.gump); moveDX = x - gumps[movingGump].x; moveDY = y - gumps[movingGump].y; pressing = 0; return 1; }
    if (pressed.gump >= 0) { int top = to_front(pressed.gump); if (pressed.kind != T_EXIT) pressed.gump = top; else pressed.gump = top; }
    return 1;
}

void gumps_pointer_at(int x, int y) { mouseX = x; mouseY = y; }
/* Ultima 8's combat mouse: the point is on a window (it takes its own clicks). */
int gumps_window_at(int x, int y) { Target t = hit(x, y); return t.gump >= 0 || t.doll >= 0; }

void gumps_mouse_move(int x, int y)
{
    mouseX = x; mouseY = y;
    if (movingGump >= 0 && movingGump < gumpCount) { gumps[movingGump].x = x - moveDX; gumps[movingGump].y = y - moveDY; return; }
    if (movingDoll >= 0 && movingDoll < dolls_window_count()) { dolls_move_window(movingDoll, x - moveDX, y - moveDY); return; }
    if (!pressing || dragging) return;
    /* the paperdoll pressed has closed since (the title's New Game): nothing to drag (AmigaOS 4 crash, issues.odt) */
    if (pressed.doll >= 0 && pressedDollGeneration != dolls_generation()) { pressing = 0; return; }
    if (abs(x - pressX) <= DRAG_SLOP && abs(y - pressY) <= DRAG_SLOP) return; /* Exult: wait for greater motion */
    if (start_drag(&pressed)) dragging = 1;
    else pressing = 0;
}

/* ---------------- How many (drag.cc Dragging_info::drop) ---------------- */

/* The window the drag came from is the one it's dropped on (moving within a chest, onto a pouch in it, between one character's slots). */
static int same_window(const Target *under)
{
    if (pressed.kind == T_DOLL_ITEM) return under->doll >= 0 && under->doll == pressed.doll && (under->kind == T_DOLL_PART || under->kind == T_DOLL_ITEM || under->kind == T_DOLL_BODY);
    if (pressed.kind != T_SLOT && pressed.kind != T_ROW && pressed.kind != T_BOX_ITEM) return 0; /* from the map: never */
    return pressed.gump >= 0 && under->gump == pressed.gump && under->kind != T_THING && under->kind != T_ACTOR;
}

/* The drop with so many of the stack: a stack of that many dropped, the rest put back where it was (joined back on if it never left). */
static void drop_count(int count)
{
    int whole = drag.quantity, rest = whole - count;
    if (rest <= 0) { drop(); return; }
    if (drag.fromMap)
    {
        int uid = drag.uid, x, y, ox, oy, z;
        world_thing_spot(uid, &x, &y, &ox, &oy, &z);
        world_thing_add_quantity(uid, count - whole);
        drag.quantity = count;
        drop();
        int nx, ny, nox, noy, nz;
        world_thing_spot(uid, &nx, &ny, &nox, &noy, &nz);
        if (world_thing_there(uid) && nx == x && ny == y && nox == ox && noy == oy && nz == z) world_thing_add_quantity(uid, rest); /* it never left */
        else world_thing_copy_at(uid, rest, x, y, ox, oy, z);
        return;
    }
    Item *it = drag.item;
    if (drag.dollState)
    {
        DollState *state = drag.dollState;
        int part = drag.dollPart;
        Item *copy = items_copy_stack(it, rest);
        items_set_quantity(it, count);
        drag.quantity = count;
        drop();
        int at = dolls_take_item(state, part, it);
        if (at >= 0) { dolls_restore_item(state, part, it, at); items_set_quantity(it, items_quantity(it) + rest); items_free(copy); } /* it never left */
        else dolls_restore_item(state, part, copy, -1);
        return;
    }
    ItemPlace from, now;
    if (!items_place_of(it, &from)) { drop(); return; }
    Item *copy = items_copy_stack(it, rest);
    items_set_quantity(it, count);
    drag.quantity = count;
    drop();
    if (items_place_of(it, &now) && now.characterId == from.characterId && now.holder == from.holder && now.slotKey == from.slotKey) { items_set_quantity(it, items_quantity(it) + rest); items_free(copy); } /* it never left */
    else items_put_back_copy(&from, copy);
}

static int askedX, askedY; /* where the stack was let go: the "how many?" box's own click must not move the drop (FinishDrop keeps its point) */

static void quantity_chosen(int ok, int count, void *context)
{
    (void)context;
    int nowX = mouseX, nowY = mouseY;
    mouseX = askedX; mouseY = askedY;
    if (ok && count > 0) drop_count(count);
    mouseX = nowX; mouseY = nowY;
    ghost = NULL;
    memset(&drag, 0, sizeof drag);
}

/* A stack of more than one dropped on the map, or on another window than its own, asks how many (prompt_for_number: 0 to all of it,
   starting at all) - unless Ctrl is held (Exult's alternate drop: the whole stack). 0 or Escape: nothing moves. */
static void drop_asking(void)
{
    Target under = hit(mouseX, mouseY);
    if (!drag.partDragged && drag.quantity > 1 && !same_window(&under) && !(u8_on() ? u8_held("WholeStack") : platform_ctrl_held())) /* (Ultima 8: its Whole Stack key) */
    {
        ghost = NULL;
        askedX = mouseX; askedY = mouseY;
        slider_open(str(get(get(project(), "Settings"), "Slider"), "QuantityQuestion"), 0, drag.quantity, 1, drag.quantity, quantity_chosen, NULL);
        return;
    }
    drop();
    ghost = NULL;
    memset(&drag, 0, sizeof drag);
}

void gumps_mouse_up(int x, int y)
{
    mouseX = x; mouseY = y;
    if (movingGump >= 0) { movingGump = -1; return; }
    if (movingDoll >= 0) { movingDoll = -1; return; }
    if (!pressing) return;
    pressing = 0;
    if (dragging) { dragging = 0; drop_asking(); world_kit_settle(); return; } /* (an Object Kit put down: its body built at once) */
    click_released(&pressed);
}

/* The rest of a frame: identify after the double-click window; windows whose thing is gone close. */
void gumps_update(double ms)
{
    thrown_update(ms); /* Ultima 8: something thrown flies on */
    sinceClick += ms;
    dolls_update(ms);
    if (identifyIn >= 0 && (identifyIn -= ms) < 0) { identifyIn = -1; identify(&pendingIdentify); }
    for (int i = gumpCount - 1; i >= 0; i--)
    {
        Gump *g = &gumps[i];
        int gone = g->kind == G_BOX ? (g->uid > 0 ? !world_thing_there(g->uid) : !items_alive(g->box)) : vitals_dead(g->characterId) || world_actor_by_character(g->characterId) < 0;
        if (gone) close_gump(i);
    }
}

/* Paperdoll > Turn into: the object whose paperdoll this is becomes another, where it is (on the map or carried). */
int gumps_turn_into(const void *state, int objectId)
{
    int uid;
    Item *it = items_find_doll(state, &uid);
    if (!it || objectId < 0) return 0;
    char line[200];
    snprintf(line, sizeof line, "\"%s\" becomes \"%s\".", items_name(items_category(it), items_item_id(it)), items_name(CAT_OBJECT, objectId));
    if (uid > 0)
    {
        int c, i, q, x, y, n, fl = world_thing_floor(uid);
        world_thing_info(uid, &c, &i, &q, &x, &y, &n);
        Item *own = items_unpark(uid, c, i, q);
        world_thing_remove(uid);
        items_become(own, objectId);
        int newUid = world_thing_put(CAT_OBJECT, objectId, q, x, y, fl);
        if (newUid >= 0) items_park(newUid, own); else items_free(own);
    }
    else items_become(it, objectId);
    game_log(line);
    return 1;
}


/* Words over the windows for a moment (the Save/Load screen tells the player). */
void gumps_label(const char *text) { show_label(text, SCREEN_W / 2, SCREEN_H - 24); }

/* A new game: every window closed, nothing in hand. */
void gumps_reset(void) { gumpCount = 0; memset(&drag, 0, sizeof drag); pressing = dragging = 0; movingGump = movingDoll = -1; lastClick.kind = pendingIdentify.kind = T_NONE; identifyIn = -1; memset(labels, 0, sizeof labels); }

/* ---------------- Choosing a target (Get_click: "Who drinks it?", "Cast on whom?") ---------------- */


static int choosingNeedsReach; /* using a thing on another: the target within reach (issues.odt 2026-12-29 - b1085) */
void gumps_choose_target(const char *prompt, void (*chosen)(void *context, const GumpsPick *pick), void *context)
{
    identifyIn = -1;
    choosingNeedsReach = !strncmp(prompt, "Use \"", 5) || !strncmp(prompt, "Who eats", 8) || !strncmp(prompt, "Who drinks", 10) || !strncmp(prompt, "Pick which lock", 15);
    choosing = chosen; choosingContext = context;
    char line[200];
    snprintf(line, sizeof line, "%s (Escape to cancel)", prompt);
    game_log(line); /* the Windows engine says it in its status bar, which a built game doesn't show */
    u6_choosing(prompt); /* Ultima 6: asked in the text area, the cross on the map (b862) */
}

int gumps_choosing(void) { return choosing != NULL; }
static int pick_target(int x, int y);
int gumps_pick_at(int x, int y) { return pick_target(x, y); } /* Ultima 6's cross: Enter picks under it */
int gumps_dragging_now(void) { return dragging; } /* something on the mouse (Ultima 8: no walking till it's put down) */
int gumps_choosing_for(const void *context) { return choosing && choosingContext == context; } /* still asking for this one */
void gumps_cancel_choosing(void) { choosing = NULL; }

/* The next press while choosing picks: someone, something (on the map or carried), or the spot. */
static int pick_target(int x, int y)
{
    if (!choosing) return 0;
    void (*chosen)(void *, const GumpsPick *) = choosing;
    choosing = NULL;
    Target t = hit(x, y);
    GumpsPick p;
    memset(&p, 0, sizeof p);
    p.actor = -1;
    world_screen_cell(x, y, &p.cellX, &p.cellY, &p.floor);
    if (t.kind == T_NONE) /* no solid pixel there: what's under the pointer all the same (a fire's flames have gaps) */
    {
        int boxActor, boxUid;
        world_hit_box(x, y, &boxActor, &boxUid);
        if (boxActor >= 0) { t.kind = T_ACTOR; t.actor = boxActor; }
        else if (boxUid) { t.kind = T_THING; t.uid = boxUid; }
    }
    if (t.kind == T_ACTOR) p.actor = t.actor;
    else if (t.kind == T_THING) p.uid = t.uid;
    else if ((t.kind == T_SLOT || t.kind == T_ROW) && t.gump >= 0 && t.gump < gumpCount)
    {
        if (t.item) p.item = t.item; else p.actor = world_actor_by_character(gumps[t.gump].characterId); /* a paperdoll's body: its character */
        if (!t.item && p.actor < 0) p.actor = -1;
    }
    else if (t.kind == T_GUMP && t.gump >= 0 && t.gump < gumpCount && gumps[t.gump].kind == G_DOLL) p.actor = world_actor_by_character(gumps[t.gump].characterId);
    else if (t.kind == T_BOX_ITEM || t.kind == T_DOLL_ITEM) p.item = t.item;
    if (p.actor < 0 && !p.uid && !p.item && t.kind == T_NONE) p.ground = 1;
    if (choosingNeedsReach && (t.kind == T_ACTOR || t.kind == T_THING))
    {
        int px, py, pf; world_player_cell(&px, &py, &pf);
        int ddx = abs(p.cellX - px), ddy = abs(p.cellY - py);
        if ((ddx > ddy ? ddx : ddy) > 1) { u6_say("Out of range!"); game_log("Out of range!"); return 1; }
    }
    chosen(choosingContext, &p);
    return 1;
}

/* Locked with a key: its windows close, and those of every container inside it. */
void gumps_close_container(const Item *box)
{
    for (int i = gumpCount - 1; i >= 0; i--)
        if (gumps[i].box && (gumps[i].box == box || items_holds(box, gumps[i].box))) close_gump(i);
}

/* ---------------- The paperdoll's buttons and the stats paperdoll (GameTestWindow.PaperdollButtons, misc_buttons.cc, Stats_gump.cc) ---------------- */

static const char *BUTTONS[5] = { "CombatButton", "CombatModeButton", "StatsButton", "DiskButton", "HaloButton" };

static cJSON *character_of(int characterId)
{
    cJSON *c;
    cJSON_ArrayForEach(c, get(get(project(), "Characters"), "Characters")) if (num(c, "Id", -2) == characterId) return c;
    return NULL;
}

/* Its picture now (the frame for its state) and where it is; NULL when it isn't on this paperdoll. */
static const Picture *button_look(const Gump *g, int b, int *x, int *y, int *w, int *h)
{
    if (g->kind != G_DOLL) return NULL;
    int player = world_actor_character(0) == g->characterId;
    if ((b == 0 || b == 3) && !player) return NULL; /* combat and disk: the main character's only */
    cJSON *button = get(paperdoll_of(g->characterId), BUTTONS[b]), *c = character_of(g->characterId);
    if (!flag(button, "Enabled")) return NULL;
    const Sprite *sprite = sprite_find(str(get(button, "Sprite"), "SpriteGroup"), str(get(button, "Sprite"), "SpriteName"));
    if (!sprite || !sprite->frameCount) return NULL;
    int frame = b == 0 ? combat_mode() != 0 : b == 1 ? num(c, "AttackMode", 0) : b == 4 ? flag(c, "CombatProtected") : 0;
    if ((b == 2 || b == 3) && dragging == 0 && pressing && pressedButton == b && &gumps[pressedButtonGump] == g) frame = 1; /* heart and disk: pressed while held */
    if (frame >= sprite->frameCount) frame = sprite->frameCount - 1;
    const Picture *p = frame_picture(&sprite->frames[frame < 0 ? 0 : frame]);
    if (!p) return NULL;
    double s = scale_of(g);
    *x = g->x + (int)(dbl(button, "X", 0) * s); *y = g->y + (int)(dbl(button, "Y", 0) * s);
    *w = (int)(p->width * DOLL_COUNTER * s + 0.5); *h = (int)(p->height * DOLL_COUNTER * s + 0.5);
    return p;
}

static void open_stats(int characterId);

static void press_button(int gi, int b)
{
    if (gi < 0 || gi >= gumpCount) return;
    int id = gumps[gi].characterId, player = world_actor_character(0) == id;
    cJSON *button = get(paperdoll_of(id), BUTTONS[b]), *c = character_of(id);
    char line[160];
    sound_play(num(button, "ClickSoundResourceId", -1));
    switch (b)
    {
        case 0: combat_toggle_mode(); break;
        case 1:
        {
            /* Combat_mode_button::activate: the next mode; only the player gets the last one (Manual) */
            static const char *NAMES[] = { "Nearest", "Weakest", "Strongest", "Berserk", "Protect", "Defend", "Flank", "Flee", "Random", "Manual" };
            int mode = (num(c, "AttackMode", 0) + 1) % (player ? 10 : 9);
            if (get(c, "AttackMode")) cJSON_ReplaceItemInObject(c, "AttackMode", cJSON_CreateNumber(mode)); else cJSON_AddNumberToObject(c, "AttackMode", mode);
            snprintf(line, sizeof line, "%s now fights: %s.", cJSON_GetStringValue(get(c, "Name")) ? cJSON_GetStringValue(get(c, "Name")) : "", NAMES[mode]);
            game_log(line);
            break;
        }
        case 2: open_stats(id); break;
        case 3: saveScreenWanted = 1; break; /* the save/load screen (the view now is its picture) */
        case 4:
        {
            /* Halo_button::activate: toggled; on, nobody else in the party is protected */
            int on = !flag(c, "CombatProtected");
            if (get(c, "CombatProtected")) cJSON_ReplaceItemInObject(c, "CombatProtected", cJSON_CreateBool(on)); else cJSON_AddBoolToObject(c, "CombatProtected", on);
            if (on)
                for (int a = 0; a < world_actor_count(); a++)
                {
                    int other = world_actor_character(a);
                    cJSON *oc = character_of(other);
                    if (other == id || !oc || (a != 0 && !items_in_party(other))) continue;
                    if (get(oc, "CombatProtected")) cJSON_ReplaceItemInObject(oc, "CombatProtected", cJSON_CreateFalse());
                }
            snprintf(line, sizeof line, on ? "The party protects %s." : "%s is no longer protected.", cJSON_GetStringValue(get(c, "Name")) ? cJSON_GetStringValue(get(c, "Name")) : "");
            game_log(line);
            break;
        }
    }
}

int gumps_save_screen_wanted(void) { int w = saveScreenWanted; saveScreenWanted = 0; return w; }

static cJSON *stats_doll(int characterId) { return get(paperdoll_of(characterId), "StatsDoll"); }

static const Picture *link_picture(cJSON *link, int frame)
{
    const Sprite *s = sprite_find(str(link, "SpriteGroup"), str(link, "SpriteName"));
    if (!s || !s->frameCount) return NULL;
    return frame_picture(&s->frames[frame < s->frameCount ? frame : s->frameCount - 1]);
}

static void stats_size(const Gump *g, int *w, int *h)
{
    const Picture *bg = link_picture(get(stats_doll(g->characterId), "Background"), 0);
    *w = bg ? bg->width : 160; *h = bg ? bg->height : 120;
}

static const Picture *stats_close(const Gump *g, int *x, int *y, int *w, int *h)
{
    cJSON *doll = stats_doll(g->characterId);
    int held = pressing && pressed.kind == T_EXIT && &gumps[pressed.gump] == g;
    const Picture *p = link_picture(get(doll, "CloseButton"), held ? 1 : 0);
    if (!p) return NULL;
    *x = g->x + (int)dbl(doll, "CloseX", 140); *y = g->y + (int)dbl(doll, "CloseY", 4); *w = p->width; *h = p->height;
    return p;
}

/* Z (the player's) or the heart (anyone's): opens it - or closes it when it's open. */
static void open_stats(int characterId)
{
    if (u6_on()) { u6_show_character(characterId); return; } /* Ultima 6: no paperdolls */
    int i = find_gump(G_STATS, characterId, NULL, 0);
    if (i >= 0) { close_gump(i); return; }
    cJSON *doll = stats_doll(characterId), *c = character_of(characterId);
    char line[200];
    if (!link_picture(get(doll, "Background"), 0) && !cJSON_GetArraySize(get(doll, "Elements")))
    {
        snprintf(line, sizeof line, "%s has no stats paperdoll yet.", cJSON_GetStringValue(get(c, "Name")) ? cJSON_GetStringValue(get(c, "Name")) : "They");
        game_log(line);
        return;
    }
    cJSON *sounds = get(get(project(), "Settings"), "Sounds");
    int own = num(doll, "OpenSoundResourceId", -1) >= 0 ? num(doll, "OpenSoundResourceId", -1) : num(paperdoll_of(characterId), "OpenSoundResourceId", -1);
    sound_play(!cJSON_IsFalse(get(sounds, "PaperdollOpenSoundEnabled")) && num(sounds, "PaperdollOpenSoundId", -1) >= 0 ? num(sounds, "PaperdollOpenSoundId", -1) : own);
    int open = 0;
    for (int k = 0; k < gumpCount; k++) open += gumps[k].kind == G_STATS;
    add_gump((Gump){ G_STATS, 60 + open * 24, 40 + open * 20, characterId, 0, NULL, NULL });
    dolls_attach_to_stats(num(doll, "ControlsDesignId", -1), characterId, 60 + open * 24, 40 + open * 20); /* its controls, laid over it */
}

static double stat_number(cJSON *c, int statId)
{
    char key[16];
    snprintf(key, sizeof key, "%d", statId);
    const char *v = cJSON_GetStringValue(get(get(c, "StatValues"), key));
    return v && *v ? atof_safe(v) : 0;
}

static uint32_t hex_colour(const char *hex, uint32_t fallback)
{
    if (!hex || hex[0] != '#') return fallback;
    size_t n = strlen(hex);
    if (n == 9) return (uint32_t)strtoul(hex + 1, NULL, 16);           /* #AARRGGBB */
    if (n == 7) return 0xFF000000u | (uint32_t)strtoul(hex + 1, NULL, 16);
    return fallback;
}

/* PaperdollReadouts.Gauge: a bar, a pie filled clockwise from the top, or a sprite's frame (first empty .. last full). */
static void draw_gauge(uint32_t *pixels, int x, int y, cJSON *g, int kind, double fraction)
{
    if (fraction < 0) fraction = 0;
    if (fraction > 1) fraction = 1;
    if (kind == 3)
    {
        /* icons: one per IconValue of the range, IconsPerRow to a row; the sprite's frames from full to empty */
        int per = num(g, "IconValue", 2), perRow = num(g, "IconsPerRow", 10), gap = num(g, "IconGap", 1);
        per = per > 0 ? per : 1; perRow = perRow > 0 ? perRow : 1; gap = gap > 0 ? gap : 0;
        int count = gaugeRange <= 0 ? 0 : (int)ceil(gaugeRange / per), frames = 0;
        const Sprite *icon = sprite_find(str(get(g, "Sprite"), "SpriteGroup"), str(get(g, "Sprite"), "SpriteName"));
        if (icon) frames = icon->frameCount;
        const Picture *first = frames ? frame_picture(&icon->frames[0]) : NULL;
        int iw = first ? first->width : 8, ih = first ? first->height : 8;
        for (int i = 0; i < count && i < 200; i++)
        {
            double inIt = (gaugeValue - i * per) / per;
            inIt = inIt < 0 ? 0 : inIt > 1 ? 1 : inIt;
            int px = x + i % perRow * (iw + gap), py = y + i / perRow * (ih + gap);
            if (frames > 0)
            {
                if (frames == 1 && inIt <= 0) continue;
                world_blit(pixels, frame_picture(&icon->frames[frames == 1 ? 0 : (int)floor((1 - inIt) * (frames - 1) + 0.5)]), px, py, iw, ih);
            }
            else
            {
                fill(pixels, px, py, iw, ih, hex_colour(str(g, "BackColor"), 0xFF402818u));
                if (inIt > 0) fill(pixels, px, py, (int)(iw * inIt), ih, hex_colour(str(g, "FillColor"), 0xFFC8A040u));
            }
        }
        return;
    }
    int w = (int)dbl(g, "Width", 80), h = (int)dbl(g, "Height", 10);
    uint32_t back = hex_colour(str(g, "BackColor"), 0xFF402818u), fillc = hex_colour(str(g, "FillColor"), 0xFFC8A040u);
    if (kind == 2)
    {
        const Sprite *s = sprite_find(str(get(g, "Sprite"), "SpriteGroup"), str(get(g, "Sprite"), "SpriteName"));
        if (!s || !s->frameCount) return;
        int frame = (int)(fraction * s->frameCount);
        if (frame >= s->frameCount) frame = s->frameCount - 1;
        const Picture *p = frame_picture(&s->frames[frame]);
        if (p) world_blit(pixels, p, x, y, p->width, p->height);
        return;
    }
    if (kind == 1)
    {
        int size = w < h ? w : h;
        if (size < 4) size = 4;
        double r = size / 2.0;
        for (int j = 0; j < size; j++)
            for (int i = 0; i < size; i++)
            {
                double dx = i + 0.5 - r, dy = j + 0.5 - r;
                if (dx * dx + dy * dy > r * r) continue;
                double angle = atan2(dx, -dy); /* clockwise from the top */
                if (angle < 0) angle += 2 * 3.14159265358979;
                int px = x + i, py = y + j;
                uint32_t c = angle <= fraction * 2 * 3.14159265358979 ? fillc : back;
                if (c >> 24) frame_dot(pixels, px, py, c | 0xFF000000u);
            }
        return;
    }
    if (w < 2) w = 2;
    if (h < 2) h = 2;
    if (back >> 24) fill(pixels, x, y, w, h, back | 0xFF000000u);
    fill(pixels, x, y, (int)(w * fraction), h, fillc | 0xFF000000u);
}

/* Stats_gump::paint: the background, then every element with the character's values now. */
static void draw_stats(uint32_t *pixels, const Gump *g)
{
    cJSON *doll = stats_doll(g->characterId), *c = character_of(g->characterId), *e;
    int w, h;
    stats_size(g, &w, &h);
    const Picture *bg = link_picture(get(doll, "Background"), 0);
    if (bg) world_blit(pixels, bg, g->x, g->y, w, h); else fill(pixels, g->x, g->y, w, h, 0xE6281A10u);
    cJSON *survival = get(c, "Survival");
    int food = vitals_food(g->characterId), hungry = !cJSON_IsFalse(get(survival, "CanGetHungry")) && food <= num(survival, "HungryAtOrBelow", 9);
    Gump at = *g;
    at.kind = G_STATS; /* its elements at its own pixels (scale 1) */
    cJSON_ArrayForEach(e, get(doll, "Elements"))
    {
        int kind = num(e, "Kind", 0), showAs = num(e, "ShowAs", 0);
        cJSON *style = get(e, "Style"), *gauge = get(e, "Gauge");
        int ex = g->x + (int)dbl(style, "X", 0), ey = g->y + (int)dbl(style, "Y", 0);
        char text[64];
        switch (kind)
        {
            case 0: draw_readout(pixels, &at, style, str(e, "Text")); break;
            case 1: draw_readout(pixels, &at, style, cJSON_GetStringValue(get(c, "Name")) ? cJSON_GetStringValue(get(c, "Name")) : ""); break;
            case 2:
            {
                char key[16];
                snprintf(key, sizeof key, "%d", num(e, "StatId", -1));
                const char *v = cJSON_GetStringValue(get(get(c, "StatValues"), key));
                if (showAs == 0) { snprintf(text, sizeof text, "%s", v && *v ? v : "0"); draw_readout(pixels, &at, style, text); break; }
                double value = stat_number(c, num(e, "StatId", -1)), max = num(e, "MaxStatId", -1) >= 0 ? stat_number(c, num(e, "MaxStatId", -1)) : num(e, "Max", 30), min = num(e, "Min", 0);
                gaugeValue = value - min; gaugeRange = max - min;
                draw_gauge(pixels, ex, ey, gauge, showAs == 4 ? 3 : showAs == 3 ? 2 : showAs == 2 ? 1 : 0, max - min <= 0 ? 0 : (value - min) / (max - min));
                break;
            }
            case 3: if (vitals_has(g->characterId, num(e, "Ailment", 1))) draw_gauge(pixels, ex, ey, gauge, 2, 0); break;
            default:
                if (cJSON_IsFalse(get(e, "OnlyWhenHungry"))) draw_gauge(pixels, ex, ey, gauge, showAs == 3 ? 2 : showAs == 2 ? 1 : 0, food / 31.0);
                else if (hungry) draw_gauge(pixels, ex, ey, gauge, 2, 0);
                break;
        }
    }
    int cx, cy, cw, ch;
    const Picture *close = stats_close(g, &cx, &cy, &cw, &ch);
    if (close) world_blit(pixels, close, cx, cy, cw, ch);
}

/* Exult's Z (ActionStats): the first in the party (the main character first) with a stats paperdoll whose isn't open yet opens; all open: the next to the front. */
void gumps_next_stats(void)
{
    int party[64], n = 0;
    for (int a = 0; a < world_actor_count() && n < 64; a++)
    {
        int id = world_actor_character(a);
        cJSON *doll = stats_doll(id);
        if ((a == 0 || items_in_party(id)) && !vitals_dead(id) && (link_picture(get(doll, "Background"), 0) || cJSON_GetArraySize(get(doll, "Elements")))) party[n++] = id;
    }
    if (!n) { open_stats(world_actor_character(0)); return; } /* says there's none yet */
    for (int i = 0; i < n; i++) if (find_gump(G_STATS, party[i], NULL, 0) < 0) { open_stats(party[i]); return; }
    static int next;
    next = (next + 1) % n;
    to_front(find_gump(G_STATS, party[next], NULL, 0));
}

/* Exult's I (ActionInventory): the same for the party's inventories. */
void gumps_next_inventory(void)
{
    int party[64], n = 0;
    for (int a = 0; a < world_actor_count() && n < 64; a++)
    {
        int id = world_actor_character(a);
        if ((a == 0 || items_in_party(id)) && !vitals_dead(id) && !cJSON_IsFalse(get(character_json(id), "IsHuman"))) party[n++] = id; /* not human: no inventory to show */
    }
    for (int i = 0; i < n; i++) if (find_gump(G_DOLL, party[i], NULL, 0) < 0) { gumps_open_paperdoll(party[i]); return; }
    static int next;
    if (n) { next = (next + 1) % n; gumps_open_paperdoll(party[next]); }
}

/* Exult's gump mode (gumps pause the game): an inventory, a container, a stats paperdoll, a paperdoll of the PaperDoll Editor,
   the spellbook, a map being looked at, a target being chosen - the world waits. (Dialog boxes, books, videos and the rest pause it on their own.) */
int gumps_pausing(void) { return gumpCount > 0 || dolls_pausing() || choosing != NULL || magic_book_open() || mechanisms_map_open(); }

/* ---------------- The engine's own mouse pointer (GameTestWindow.Pointer; Exult mouse.cc) ----------------
   The system's pointer is off; a sprite pointer is drawn over everything, its hot spot at the sprite's Origin.
   Resting: the hand (green select while choosing a target, the attack pointer in combat mode); a refusal
   flashes another pointer for 600 ms (Mouse::flash_shape), with its first frame's sound. No sprite: a black square. */

static const char *POINTER_NAMES[] = { "Hand", "RedX", "GreenSelect", "TooHeavy", "OutOfRange", "OutOfAmmo", "WontFit", "GreenSquare", "Blocked", "Attack" };
static int flashKind = -1; static uint32_t flashUntil, pointerNow;

static const Sprite *pointer_sprite(int kind)
{
    cJSON *link = get(get(get(get(project(), "Settings"), "MousePointers"), "Sprites"), POINTER_NAMES[kind]);
    const char *name = str(link, "SpriteName");
    return name[0] ? sprite_find(str(link, "SpriteGroup"), name) : NULL;
}

void gumps_flash_pointer(int kind)
{
    if (kind < 0 || kind > P_ATTACK) return;
    flashKind = kind; flashUntil = pointerNow + 600;
    const Sprite *s = pointer_sprite(kind);
    if (s && s->frameCount > 0 && s->frames[0].sound >= 0) sound_play(s->frames[0].sound);
}

/* A refusal the player should see and feel: the message, and the matching Exult pointer flashed. Ultima 6: no refusal
   pointers - the text area tells it (U6GameWindow.Pointer FlashPointer). */
void gumps_refuse(int kind, const char *message)
{
    game_log(message);
    if (u6_on()) { u6_note(message); return; }
    gumps_flash_pointer(kind);
}

/* ---------------- Ultima 6's verbs (u6.c): a drag's own rules, without a drag ---------------- */

static void u6_drag_done(void) { memset(&drag, 0, sizeof drag); ghost = NULL; }

/* Get: U6GameWindow.Actions PickUp - a thing on the map into whoever's hands (too heavy to move or lift, someone on it, weight). */
int gumps_u6_get(int characterId, int uid)
{
    if (!world_thing_there(uid)) { u6_note("It isn't there any more."); return 0; }
    if (world_thing_kit_body(uid)) /* a piece of an Object Kit: the whole body, as one thing (world_kit_lift) */
    {
        int body = world_thing_kit_body(uid);
        if (!items_can_lift(4, world_kit_object(body))) { u6_note("That's too heavy to lift."); return 0; }
        uid = world_kit_lift(body);
        if (uid < 0) return 0;
    }
    memset(&drag, 0, sizeof drag);
    int x, y, instance;
    world_thing_info(uid, &drag.category, &drag.itemId, &drag.quantity, &x, &y, &instance);
    if (!items_can_lift(drag.category, drag.itemId)) { u6_note("That's too heavy to lift."); u6_drag_done(); return 0; }
    if (world_thing_occupied(uid)) { u6_note("Someone is on it."); u6_drag_done(); return 0; }
    drag.fromMap = 1; drag.uid = uid;
    int category = drag.category, itemId = drag.itemId;
    int ok = drop_on_character(characterId);
    u6_drag_done();
    world_kit_settle(); /* an Object Kit that couldn't be taken: its body built again at once */
    if (ok) events_fire_item(category, itemId, TR_PICKUP); /* By Pickup Item */
    return ok;
}

/* Move to another member (DropOnCharacter), or back into the carried things. */
int gumps_u6_give(Item *it, int characterId)
{
    memset(&drag, 0, sizeof drag);
    drag.item = it; drag.category = items_category(it); drag.itemId = items_item_id(it); drag.quantity = items_quantity(it);
    int ok = drop_on_character(characterId);
    u6_drag_done();
    return ok;
}

/* Move into a body slot (TryEquipInSlot): readied if it fits there and the slot is free. */
int gumps_u6_ready(Item *it, int characterId, int slotKey)
{
    if (!items_fits_slot(characterId, it, slotKey) || !items_slot_free(characterId, slotKey)) { u6_note("It doesn't go there."); return 0; }
    /* Ultima 6: what is worn and held at most their Strength - "Too heavy!" (U6GameWindow.Weight.cs CheckEquippedWeight, b847) */
    if (items_weighed(characterId) && items_equipped_weight(characterId, it) + items_weight_of(it) > items_strength(characterId) + 0.001) { u6_say(u6_word("TooHeavy")); return 0; }
    ItemPlace from;
    int category = items_category(it), itemId = items_item_id(it);
    if (!items_detach(it, &from)) return 0;
    if (!items_equip_at(characterId, it, slotKey)) { items_restore(&from, it); return 0; }
    items_detach_done(&from, category, itemId);
    return 1;
}

/* Use on something carried: as a double click on it in an inventory. */
void gumps_u6_use_item(Item *it)
{
    /* Ultima 6 (Nuvie's U6UseCode::torch; issues.odt 2026-12-08): a light is lit in a hand - one carried elsewhere (the pack, a bag)
       is readied into a free hand first (right, then left); both full: "No free hand to hold it." */
    cJSON *ld = NULL, *o;
    if (items_category(it) == CAT_OBJECT) cJSON_ArrayForEach(o, get(get(project(), "Objects"), "Objects")) if (num(o, "Id", -2) == items_item_id(it)) { ld = o; break; }
    if (ld && num(ld, "Type", 0) == 4)
    {
        int lit = 0, spent = 0, who = -1, slot = -1;
        Item *holder = NULL;
        items_light(it, &lit, &spent);
        items_where(it, &who, &holder, &slot);
        if (!lit && !spent && who >= 0 && slot != 9 && slot != 10) /* EquipmentSlot.RightHand 9, LeftHand 10 */
        {
            int hand = !items_in_slot(who, 9) ? 9 : !items_in_slot(who, 10) ? 10 : -1;
            if (hand < 0 || !gumps_u6_ready(it, who, hand)) { u6_say(u6_word("NoFreeHand")); return; }
        }
    }
    use_carried(it);
}

/* A thing on the map's name, as a click names it ("Body of Iolo"). */
const char *gumps_thing_name(int uid, char *buf, size_t size) { return thing_name(uid, buf, size); }

void gumps_draw_pointer(uint32_t *pixels, uint32_t ms)
{
    pointerNow = ms;
    if (video_playing() || mouseX < 0 || mouseY < 0 || mouseX >= SCREEN_W || mouseY >= SCREEN_H) return;
    if (!choosing && u6_pointer(pixels, mouseX, mouseY, ms)) return; /* Ultima 6's own pointers, by where the mouse is (u6.c) */
    int kind = flashKind >= 0 && ms < flashUntil ? flashKind : choosing ? P_GREEN_SELECT : combat_mode() ? P_ATTACK : P_HAND;
    if (ms >= flashUntil) flashKind = -1;
    cJSON *settings = get(get(project(), "Settings"), "MousePointers");
    int w = num(settings, "Width", 0), h = num(settings, "Height", 0);
    if (w <= 0 || h <= 0) { w = 16; h = 16; }
    const Sprite *s = pointer_sprite(kind);
    if (u8_on())
    {
        /* Ultima 8: a refusal without a sprite of its own shows the X (Mouse::flashCrossCursor); walking with the right button or in
           combat, the arrows (UpdateU8Pointer); each pointer at its own sprite's size */
        int flashing = flashKind >= 0 && ms < flashUntil;
        if (!s && flashing && (kind == P_TOO_HEAVY || kind == P_OUT_OF_RANGE || kind == P_OUT_OF_AMMO || kind == P_WONT_FIT || kind == P_BLOCKED)) s = pointer_sprite(P_RED_X);
        const char *set; int dir;
        if (!flashing && !choosing && !dragging && !vitals_game_over() && u8_pointer_arrow(&set, &dir))
        {
            static const char *DIRS[8] = { "North", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest" };
            cJSON *arrows = get(get(get(project(), "Settings"), "MousePointers"), "U8Arrows");
            char key[40]; snprintf(key, sizeof key, "%s.%s", set, DIRS[dir]);
            cJSON *link = get(arrows, key);
            if (!str(link, "SpriteName")[0] && strcmp(set, "Walk")) { snprintf(key, sizeof key, "Walk.%s", DIRS[dir]); link = get(arrows, key); }
            const Sprite *arrow = str(link, "SpriteName")[0] ? sprite_find(str(link, "SpriteGroup"), str(link, "SpriteName")) : NULL;
            if (arrow && arrow->frameCount) s = arrow;
        }
        const Picture *own = s && s->frameCount ? frame_picture(&s->frames[0]) : NULL;
        if (own) { w = own->width; h = own->height; }
    }
    const Picture *pic = s ? sprite_picture_at(s, ms) : NULL;
    if (pic) { sprite_frame_sound(s, ms); world_blit(pixels, pic, mouseX - s->originX, mouseY - s->originY, w, h); return; }
    frame_fill(pixels, mouseX, mouseY, w, h, 0xFF000000u);
}
