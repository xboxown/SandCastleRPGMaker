/*
 * The world, as the Windows engine has it (GameTestWindow), in C:
 *  - Units: map cells are tiles (32 x 32 pixels); things stand on 8-pixel
 *    units (Exult's tiles) and lifts (4 pixels each; a floor is 5 lifts).
 *  - Drawing: the ground's tiles, then everything else ordered by floor,
 *    then by how far toward the viewer (x + y) and its lift; a thing is drawn
 *    up and to the left by 4 pixels a lift (Exult's lift shift); pictures sit
 *    on their cell's bottom, centred, fitted into a box rounded up to 8 pixels.
 *  - Walking: Exult's step (Chunk_cache::is_blocked): each unit under the new
 *    footprint free at the lift or one above, or a floor at most one below;
 *    headroom for the whole walker; the ground itself walkable at lift 0.
 *  - Inside: with something solid over your head, everything from its
 *    height up isn't drawn (Exult's roofs).
 *  - The camera: a dead zone in the middle, following where the player is
 *    drawn, held inside the map.
 */
#include "jsonarena.h"
#include "jsonstream.h"
#include "blend.h"
#include "gumps.h"
#include "lighting.h"
#include "world.h"
#include "events.h"
#include "vitals.h"
#include "magic.h"
#include "combat.h"
#include "u6.h"
#include "mechanisms.h"
#include "pictures.h"
#include "font.h"
#include "pack.h"
#include "sound.h"
#include "items.h"
#include "schedules.h"
#include "u8.h"
#include "vehicles.h"
#include "dialog.h"
#include "platform.h"
#include "../third_party/cJSON.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

char *read_whole_file(const char *path, long *length);
void game_log(const char *line);

#define UNIT 8
#define COPY_STEP 1000000
#define LIFT_SHIFT 4
#define LIFTS_PER_FLOOR 5
#define MAX_FLOORS 9
#define FLY_LIFT (MAX_FLOORS * LIFTS_PER_FLOOR) /* "floor 10": above every floor, out of reach of any blow */
#define SKY_LIFT (FLY_LIFT + 20)
#define TILES_PER_SECOND 4.5
#define DEAD_HALF_W 60
#define DEAD_HALF_H 40

enum { T_JUNK, T_TILE, T_WALL, T_DOOR, T_LIGHT, T_AMMO, T_MONEY, T_CHAIR, T_BED, T_TRAP, T_KEY, T_LOCKPICK, T_WINDOW, T_PLANT, T_KEYCHAIN,
       T_SEXTANT, T_MAP, T_FOOD, T_POTION, T_GLASS, T_SPELLBOOK, T_USEABLE, T_LEVER, T_STAIRS, T_ROOF, T_CLOCK, T_TOOL, T_STATION,
       T_INSTRUMENT, T_EXPLOSIVE, T_BEDROLL, T_REAGENT, T_TABLE, T_LIQUID };
enum { T_KITE = 37, T_VEHICLE = 38, T_CUSTOM = 39 }; /* ObjectType.Kite, ObjectType.Vehicle (Ultima 6: one object - U6GameWindow.Ride.cs) */
static int rideUid; /* Ultima 6: the vehicle boarded (its thing), 0 none */
enum { DIR_N, DIR_NE, DIR_E, DIR_SE, DIR_S, DIR_SW, DIR_W, DIR_NW };
static const char *DIR_NAMES[8] = { "North", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest" };

typedef struct Link { const Sprite *sprite; } Link;

typedef struct ObjectDef
{
    int id, type, sizeX, sizeY, sizeZ, solid, solidOffX, solidOffY, stackable, elevates, floorTile, portable;
    const Sprite *own, *open, *lit, *spent, *musicOpen;
    const Sprite *facing[8], *turned[8], *back[8]; /* back: a chair's back per facing, drawn over its sitter (FurnitureFacing.BackSprite) */
    const Sprite *slept[8];           /* Ultima 6: a bed's look per facing with someone asleep in it (FurnitureFacing.SleptInSprite) */
    int doorStartsOpen, lightStartsLit, occludes;
    int doorStartsLocked, openOffX, openOffY;
    /* How a door opens (DoorOpening: 0 swing, 1 animation, 2 slide, 3 fade), by itself, with its double, by hand or not. */
    int doorOpening, slideX, slideY, slideHidden, motionMs, notByHand, withNeighbours, opensByItself, opensWithin, staysOpenMs, doorOpenSound, doorCloseSound;
    const Sprite *openingSprite, *closingSprite;
    int brightness, gives;            /* a light: how bright, what it gives (Exult levels, the dusk look, daylight) */
    int burnMinutes, spentSound;      /* how long it burns (0: for ever), and the sound when it's spent */
    int spotCount[8]; double spotX[8][8], spotY[8][8]; /* a chair's seats / a bed's sleeping places, per facing (picture pixels) */
    int coverId;                      /* a bed's cover object (-1: none) */
    const Sprite *locked, *bundle[8]; /* a door's locked look; ammo / money / lockpicks by how many (ObjectTypes.BundleLevel) */
    const Sprite *winOpen, *winBroken; int soundPasses; /* Sound can pass through (combat.c hears) */ int winShutters, winStartsOpen, winBlocks; /* a window: shutters open, glass broken; closed shutters block sight */
    const Sprite *stages[16]; int stageCount;                                    /* a plant's stages */
    const Sprite *leverOn; int leverKind, leverStartsOn;                          /* a lever (0), switch (1), button (2) */
    const Sprite *working, *laidOut, *usedUp;                                     /* a crafting station at work; a bedroll laid out; a useable object used up */
    int liquidFood[8]; const Sprite *liquidLook[8]; int liquidCount, liquidStart; /* a liquid container: its look per liquid; what it starts full of */
    int stairsKind, risesToward; cJSON *design;                                   /* stairs (0) or a ladder (1); a designed staircase (Staircase Designer) */
    int trapHidden;                                                               /* a hidden trap: unseen till sprung */
} ObjectDef;

typedef struct Thing
{
    const ObjectDef *def;            /* an object; NULL for a placed book or container */
    const Sprite *sprite;            /* a book's or container's picture */
    int x, y, z, offX, offY, facing, open, lit;
    int sizeX, sizeY, sizeZ, solid, solidOffX, solidOffY, hangs;
    int uid, category, itemId, quantity, instanceId; /* what it is (ReferencedItemCategory: Book 3, Object 4, Container 5) */
    int body, gone;                                  /* its solid box (-1: none); picked up / taken away */
    int locked;                                      /* a door: locked (IsLockedRuntime) */
    int flying;                                      /* a kite up in the air: it stays at its height (mechanisms.c) */
    int fixedFrame;                                  /* a frame shown instead of the animation (frame + 1; 0 = animate) - a bed's cover */
    int spent; double burnLeft;                      /* a light burnt out; the game minutes it has left (-1: not started) */
    cJSON *placed;                                   /* its Map Editor entry (a container's own contents) */
    const Sprite *lookOverride;                      /* Change Object Look: another sprite (NULL: its own) */
    int sleptIn;                                     /* Ultima 6: a bed drawn with someone asleep in it (set_cover) */
    int seq;                                         /* when last put down (0: when made, its uid) - ties in drawing order go to the later */
    int elevates, liesUnder, wallSetPiece, vehicle, homeFloor, staysPut; /* gravity: rests on top / holds things up; put underneath; fixed pieces; the floor it's on */
    int hp, hpSet;                                   /* hit points left in play (Attack Object) */
    int spawned;                                     /* made at the start (a bed's cover): not saved, made again */
    int bodyN;                                       /* how many boxes it has from body on (stairs: a box a step) */
    int owner;                                       /* who it belongs to now, set in play (+1; 0: as placed) */
    int sprung;                                      /* a trap that has gone off (TrapSprungRuntime): a hidden one shows from then on */
    int keptInLiquid;                                /* Ultima 8: in water or lava as the map was made (a bridge's posts) - it stays */
    int stage; double grow;                          /* a plant: its stage, the game minutes grown towards the next */
    int liquid;                                      /* a liquid container: what it holds (a liquid Food's id, -1: empty) */
    cJSON *steps;                                    /* a designed staircase: its steps for its facing */
    int kitBody, kitIndex, fineX, fineY;             /* a piece of an Object Kit's body (its InstanceId; 0 none), its place in it, its pixels past offX / offY (b889) */
    int kitOf;                                       /* a Custom object lifted off its body: that body (built again where it is put down) */
} Thing;

/* Object Kits in play (b889 - Engine/ObjectKitBuilder.cs): each Custom object on the map is kept apart (its "anchor": never drawn,
   in nobody's way) and its pieces are things marked with its InstanceId (Thing.kitBody); its floor tiles are drawn over the ground. */
typedef struct KitTile { int body, tile, x, y, floor, gone; } KitTile;
static KitTile *kitTiles; static int kitTileCount;
typedef struct KitAnchor { cJSON *json; int instanceId, objectId, gone, hp, hpSet; } KitAnchor;
static KitAnchor *kitAnchors; static int kitAnchorCount;
static int kitNextBody; /* the next number for a body built anew in play */

typedef struct Body { int left, top, width, depth, z, height, table; } Body; /* table: Ultima 6's table - never climbed onto (b846) */

#define MAX_POSES 48

typedef struct Pose { char name[48]; const Sprite *dirs[8]; } Pose;

typedef struct Actor
{
    double px, py; int lift, facing;
    int sizeX, sizeY, sizeZ;
    const Sprite *idle[8], *walking[8];
    int walkingNow;
    int characterId, body;          /* body: its solid box in bodies[] (-1 for the player) */
    int human;                      /* Exult: only the sentient open doors */
    const Sprite *joinedSprite; int joinedFrame; /* a monster joining up: this frame instead of its poses (vitals.c) */
    const Sprite *trail; int trailKnown, trailHurts, trailUx, trailUy, trailLift, trailSeen; double trailHurtWait; /* the puddles it leaves (Character Editor > Health > Joining) */
    int movement;                   /* Character Editor > Moves on: 0 land, 1 sea (water only), 2 air (flies), 3 stationary */
    int flyPrefer;                  /* a flier's height on its way: floor 10 in the open, or the floor it's headed for */
    double levitateMs; int levitateLift, groundMovement; /* Levitate (a spell): how long still, at what height, how it moved before */
    double climbMs;                 /* a flier climbing or dropping a lift at a time */
    double bashMs;                  /* breaking a door down: till its next blow */
    const Sprite *face;
    Pose poses[MAX_POSES]; int poseCount;
    int shownPose;                  /* Change Pose: the pose kept (index into poses, -1 = idle / walking) */
    int gone;                       /* off the map (Place Character: removed, or not placed yet) */
    uint32_t poseSince;             /* when it began (its animation from the start) */
} Actor;

static char error_text[512], title[256], mapName[128];
static int mapW, mapH, tileW = 32, tileH = 32;
static int wraps; /* Maps tab: "Wraps around the edges" (Ultima V / VI): off the east edge and back on the west */
static int *floors[MAX_FLOORS + 1]; /* floors[1] = the ground; NULL = none painted */
/* Ultima 6 / 5's tile system (b809-b812, Editor: MapData): the overlay - a second tile layer of the ground, drawn over it, whose tile
   gives the square its rules where it has one (MapData.RulesTile); the ground's heights (0-3: a cliff between squares of other
   heights, unless one apart with a ramp); each square's rules from its rules tile - sight (0 as it is, 1 blocks, 2 never),
   missiles stopped, slow ground, ramp. */
static int *overlay;
static unsigned char *groundSound; /* Tile Properties > Sound can pass through (Ultima 6 / 5) */
static unsigned char *heights, *sightRule, *noMissiles, *slowGround, *rampTile;
static int cliffPlayer; /* the step checked is the player's (a key-locked dungeon wall lets the party by) */
static int cliffFromX = -1, cliffFromY = -1; /* a step's square it comes from (try_step's cliff check), -1: none */
static char sheetNames[8][128]; static int sheetCount;
static unsigned char *walkable; /* per ground cell */
static int *underTile;          /* per ground cell: the tile drawn under its tile (Tile Properties "UnderTileIndex"), -1 none */
static unsigned char *water;    /* per ground cell: Is Water (ships sail on it) */
static unsigned char *liquid;   /* per ground cell: Ultima 8's real water (1) or lava (2) (Tile Properties > Ultima 8) */
static ObjectDef *defs; static int defCount;
static Thing *things; static int thingCount;
static Body *bodies; static int bodyCount;
static Actor player;
static Actor *npcs; static int npcCount;
int world_creature_at(int x, int y); /* (a Character Kit creature's body square: its leader - b1174) */
static double cameraX, cameraY;
static int unitsX = 4, unitsY = 4;

/* ---------------- A map that wraps around (GameTestWindow.Wrap) ---------------- */

static double short_way(double d, double size)
{
    if (size <= 0) return d;
    d = fmod(d, size);
    if (d > size / 2) d -= size; else if (d < -size / 2) d += size;
    return d;
}
double world_wrap_dx(double dx) { return wraps ? short_way(dx, mapW * tileW) : dx; }
double world_wrap_dy(double dy) { return wraps ? short_way(dy, mapH * tileH) : dy; }
int world_wrap_cells_x(int d) { return wraps ? (int)short_way(d, mapW) : d; }
int world_wrap_cells_y(int d) { return wraps ? (int)short_way(d, mapH) : d; }
int world_wraps(void) { return wraps; }

static void foot_at(const struct Actor *a, double px, double py, int *l, int *t);

/* Someone over the seam: back onto the map on the other side (the player takes the camera with them). */
static void wrap_actor(struct Actor *a, int isPlayer)
{
    if (!wraps) return;
    double w = mapW * tileW, h = mapH * tileH, dx = 0, dy = 0;
    if (a->px < 0) dx = w; else if (a->px >= w) dx = -w;
    if (a->py < 0) dy = h; else if (a->py >= h) dy = -h;
    if (dx == 0 && dy == 0) return;
    a->px += dx; a->py += dy;
    if (isPlayer) { cameraX += dx; cameraY += dy; }
    if (a->body >= 0) { int l, t; foot_at(a, a->px, a->py, &l, &t); bodies[a->body].left = l; bodies[a->body].top = t; }
}

static void camera_update(void);
static int fly_room(int l, int t, int sx, int sy, int lift, int h);
static cJSON *gameJson;
void *world_json(void) { return gameJson; }
const char *world_error(void) { return error_text; }
const char *world_title(void) { return title; }

/* ---------------- Reading ---------------- */

static cJSON *get(cJSON *o, const char *k) { return cJSON_GetObjectItem(o, k); }
static int num(cJSON *o, const char *k, int fallback) { cJSON *v = get(o, k); return cJSON_IsNumber(v) ? v->valueint : fallback; }
static int flag(cJSON *o, const char *k) { return cJSON_IsTrue(get(o, k)); }
static const char *str(cJSON *o, const char *k) { const char *s = cJSON_GetStringValue(get(o, k)); return s ? s : ""; }
static const Sprite *link_of(cJSON *o) { return o ? sprite_find(str(o, "SpriteGroup"), str(o, "SpriteName")) : NULL; }

/* An Ultima 6 project (its manifest's Style): the U6 engine's own rules here (u6.c has its HUD). */
/* The game's style, looked up once per game: thing_box asks for every thing, for every character, every frame - the names
   searched for in the tree each time were half of a PS2 frame (b854). */
static int style_now(void)
{
    static const cJSON *of; static int style;
    if (of != gameJson || !gameJson)
    {
        const char *st = str(get(get(gameJson, "Project"), "Manifest"), "Style");
        style = !strcmp(st, "Ultima5") ? 5 : !strcmp(st, "Ultima6") ? 6 : !strcmp(st, "Ultima8") ? 8 : 7;
        of = gameJson;
    }
    return style;
}
static int is_u6(void) { int s = style_now(); return s == 6 || s == 5; } /* (Ultima 5: on this engine) */
static int is_u5(void) { return style_now() == 5; }

/* A square stops missiles (Tile Properties > Stops arrows, bolts and spells - T5). */
int world_blocks_missiles(int x, int y)
{
    if (!noMissiles || x < 0 || y < 0 || x >= mapW || y >= mapH) return 0;
    return noMissiles[y * mapW + x];
}

/* A tile's Tile Properties (NULL: none). */
static cJSON *tile_props(cJSON *byKey, int tile)
{
    if (tile < 0) return NULL;
    char key[200];
    int slot = tile / 100000;
    snprintf(key, sizeof key, "%s:%d", slot < sheetCount ? sheetNames[slot] : "", tile % 100000);
    return get(byKey, key);
}

/* Square i's rules: from the overlay's tile where it has one, else the ground's (MapData.RulesTile); the tile under the ground's. */
static void cell_rules(cJSON *byKey, int i)
{
    int ground = floors[1] ? floors[1][i] : -1;
    int rules = overlay && overlay[i] >= 0 ? overlay[i] : ground;
    walkable[i] = 1; water[i] = 0; liquid[i] = 0; if (underTile) underTile[i] = -1;
    if (groundSound) groundSound[i] = 0;
    if (sightRule) { sightRule[i] = 0; noMissiles[i] = 0; slowGround[i] = 0; rampTile[i] = 0; }
    cJSON *g = tile_props(byKey, ground);
    if (g && num(g, "UnderTileIndex", -1) >= 0 && !underTile && (underTile = (int *)malloc(sizeof(int) * (size_t)(mapW * mapH))) != NULL)
        for (int k = 0; k < mapW * mapH; k++) underTile[k] = -1; /* (made for the first that has one: most maps have none) */
    if (g && num(g, "UnderTileIndex", -1) >= 0 && underTile) underTile[i] = (ground / 100000) * 100000 + num(g, "UnderTileIndex", -1);
    cJSON *props = tile_props(byKey, rules);
    if (rules < 0 || !props) return;
    if (!flag(props, "Walkable")) walkable[i] = 0;
    if (flag(props, "IsWater")) water[i] = 1;
    if (num(props, "U8Liquid", 0) > 0) liquid[i] = (unsigned char)num(props, "U8Liquid", 0);
    if (sightRule)
    {
        sightRule[i] = (unsigned char)num(props, "Sight", 0);
        noMissiles[i] = flag(props, "BlocksMissiles");
        if (groundSound) groundSound[i] = flag(props, "SoundPasses");
        slowGround[i] = num(props, "SlowMinutes", 0) > 0;
        rampTile[i] = flag(props, "Ramp");
    }
}

/* A cliff between two squares next to each other (U6GameWindow.Dungeon3D.cs CliffStops): their heights differ - by more than one,
   or by one with no ramp on either. */
static int edge_stops(int fx, int fy, int tx, int ty, int player);
static void dungeon_forget(void);
static int cliff_between(int fx, int fy, int tx, int ty)
{
    if (!heights || (fx == tx && fy == ty)) return 0;
    if (wraps) { fx = (fx + mapW) % mapW; fy = (fy + mapH) % mapH; tx = (tx + mapW) % mapW; ty = (ty + mapH) % mapH; }
    if (fx < 0 || fy < 0 || tx < 0 || ty < 0 || fx >= mapW || fy >= mapH || tx >= mapW || ty >= mapH) return 0;
    int hf = heights[fy * mapW + fx], ht = heights[ty * mapW + tx];
    if (hf == ht) return 0;
    if (abs(hf - ht) == 1 && (rampTile[fy * mapW + fx] || rampTile[ty * mapW + tx])) return 0;
    return 1;
}
/* An Ultima 8 project: the map's cells are square here (the copied Ultima 7 engine's own coordinates) and drawn as diamonds
   (U8ProjectionCanvas, Pentagram's ItemSorter): map point (x, y) goes to (x - y + originX, (x + y) / 2) on the screen. */
static int u8View;                  /* the Ultima 8 view is on (an Ultima 8 project) */
static int sheetTileW, sheetTileH;  /* a tile on its sheet: the diamond drawn (a map cell is sheetTileH x sheetTileH) */
static double u8OriginX;            /* the map's height in map pixels: its west corner at 0 */
static int is_u8(void) { return style_now() == 8; }
static inline double u8_sx(double mx, double my) { return mx - my + u8OriginX; }
static inline double u8_sy(double mx, double my) { return (mx + my) / 2; }
int world_u8(void) { return u8View; }
/* Ultima 8 (U8GameWindow.U8Movement ScreenSlot): a pose's direction slots are the screen's - the world's north is up-right on the
   screen, so a character facing the world's way f shows the slot one round clockwise. Everything else: the way it faces. */
static int slot_of(int facing) { return u8View ? (facing + 1) & 7 : facing; }
/* Ultima 6 draws four directions: a diagonal shows the side it leans to, east or west (U6GameWindow.Characters Cardinal). */
static void four_directions(const Sprite **dirs)
{
    dirs[1] = dirs[3] = dirs[2]; /* NE, SE: east */
    dirs[7] = dirs[5] = dirs[6]; /* NW, SW: west */
}
/* Ultima 7 draws four directions too (Exult's get_dir_framenum: the direction / 2): NE north, SE east, SW south, NW west. */
static void four_directions_u7(const Sprite **dirs)
{
    dirs[1] = dirs[0]; dirs[3] = dirs[2]; dirs[5] = dirs[4]; dirs[7] = dirs[6];
}
static int is_u8_style(void) { return style_now() == 8; }
static int dir_of(const char *name) { for (int i = 0; i < 8; i++) if (strcmp(DIR_NAMES[i], name) == 0) return i; return DIR_S; }

static const ObjectDef *def_of(int id) { for (int i = 0; i < defCount; i++) if (defs[i].id == id) return &defs[i]; return NULL; }

static void read_objects(cJSON *project)
{
    cJSON *list = get(get(project, "Objects"), "Objects"), *o;
    defs = (ObjectDef *)calloc((size_t)cJSON_GetArraySize(list) + 1, sizeof(ObjectDef));
    cJSON_ArrayForEach(o, list)
    {
        ObjectDef *d = &defs[defCount++];
        d->id = num(o, "Id", -1);
        d->type = num(o, "Type", 0);
        d->sizeX = num(o, "SizeX", 1); d->sizeY = num(o, "SizeY", 1); d->sizeZ = num(o, "SizeZ", 1);
        d->solid = flag(o, "IsSolid");
        d->solidOffX = num(o, "SolidOffsetX", 0); d->solidOffY = num(o, "SolidOffsetY", 0);
        d->stackable = flag(o, "IsCellStackable"); d->elevates = flag(o, "AllowCellElevation");
        d->floorTile = flag(o, "IsFloorTile");
        d->portable = flag(o, "IsPortable"); /* Reach: something portable doesn't block an arm's line (IsMovable) */
        d->occludes = flag(o, "Occludes");
        d->own = sprite_find(str(o, "SpriteGroup"), str(o, "SpriteName"));
        if (flag(get(o, "Instrument"), "MusicBox")) d->musicOpen = link_of(get(get(o, "Instrument"), "OpenSprite")); /* a music box, open */
        cJSON *door = get(o, "Door"), *light = get(o, "Light"), *furniture = get(get(o, "Furniture"), "Facings"), *turn = get(o, "TurnLooks"), *f;
        d->open = link_of(get(door, "OpenSprite")); d->doorStartsOpen = flag(door, "StartsOpen");
        d->doorStartsLocked = flag(door, "StartsLocked"); d->openOffX = num(door, "OpenOffsetX", 0); d->openOffY = num(door, "OpenOffsetY", 0);
        d->doorOpening = num(door, "Opening", 0); d->slideX = num(door, "SlideX", 0); d->slideY = num(door, "SlideY", 0);
        d->slideHidden = !cJSON_IsFalse(get(door, "SlideHidden")); d->motionMs = num(door, "MotionMs", 600); d->notByHand = flag(door, "NotByHand");
        d->withNeighbours = flag(door, "OpensWithNeighbours"); d->opensByItself = flag(door, "OpensByItself");
        d->opensWithin = num(door, "OpensWithinCells", 1); d->staysOpenMs = num(door, "StaysOpenMs", 1500);
        d->doorOpenSound = num(door, "OpenSoundResourceId", -1); d->doorCloseSound = num(door, "CloseSoundResourceId", -1);
        d->openingSprite = link_of(get(door, "OpeningSprite")); d->closingSprite = link_of(get(door, "ClosingSprite"));
        d->lit = link_of(get(light, "LitSprite")); d->lightStartsLit = flag(light, "StartsLit");
        d->brightness = num(light, "Brightness", 0); d->gives = num(light, "Gives", 0);
        d->spent = link_of(get(light, "SpentSprite")); d->burnMinutes = num(light, "BurnMinutes", 0); d->spentSound = num(light, "SpentSoundResourceId", -1);
        cJSON_ArrayForEach(f, furniture)
        {
            int dir = dir_of(f->string);
            d->facing[dir] = link_of(get(f, "Sprite"));
            d->back[dir] = get(get(f, "BackSprite"), "SpriteName") && str(get(f, "BackSprite"), "SpriteName")[0] ? link_of(get(f, "BackSprite")) : NULL;
            d->slept[dir] = get(get(f, "SleptInSprite"), "SpriteName") && str(get(f, "SleptInSprite"), "SpriteName")[0] ? link_of(get(f, "SleptInSprite")) : NULL;
            cJSON *spot;
            cJSON_ArrayForEach(spot, get(f, "Spots"))
                if (d->spotCount[dir] < 8) { d->spotX[dir][d->spotCount[dir]] = get(spot, "X") ? get(spot, "X")->valuedouble : 0; d->spotY[dir][d->spotCount[dir]++] = get(spot, "Y") ? get(spot, "Y")->valuedouble : 0; }
        }
        d->coverId = num(get(o, "Furniture"), "CoverObjectId", -1);
        d->locked = link_of(get(door, "LockedSprite"));
        cJSON *lv;
        int li = 0;
        cJSON_ArrayForEach(lv, get(get(o, "Bundle"), "Levels")) if (li < 8) d->bundle[li++] = link_of(lv);
        cJSON *win = get(o, "Window"), *lever = get(o, "Lever"), *liquid = get(o, "Liquid"), *stairs = get(o, "Stairs");
        d->winOpen = link_of(get(win, "OpenSprite")); d->winBroken = link_of(get(win, "BrokenSprite"));
        d->soundPasses = flag(o, "SoundPasses");
        d->winShutters = flag(win, "HasShutters"); d->winStartsOpen = flag(win, "StartsOpen"); d->winBlocks = !cJSON_IsFalse(get(win, "ClosedBlocksSight"));
        cJSON_ArrayForEach(lv, get(get(o, "Plant"), "Stages")) if (d->stageCount < 16) d->stages[d->stageCount++] = link_of(lv);
        d->leverOn = link_of(get(lever, "OnSprite")); d->leverKind = num(lever, "Kind", 0); d->leverStartsOn = flag(lever, "StartsOn");
        d->working = link_of(get(get(o, "Crafting"), "WorkingSprite")); d->laidOut = link_of(get(get(o, "Bedroll"), "LaidOutSprite")); d->usedUp = link_of(get(get(o, "Useable"), "UsedUpSprite"));
        cJSON_ArrayForEach(lv, get(liquid, "Liquids")) if (d->liquidCount < 8) { d->liquidFood[d->liquidCount] = num(lv, "FoodId", -1); d->liquidLook[d->liquidCount++] = link_of(get(lv, "Sprite")); }
        d->liquidStart = num(liquid, "StartsFullOfId", -1);
        d->stairsKind = num(stairs, "Kind", 0); d->risesToward = num(stairs, "RisesToward", 0);
        d->trapHidden = flag(get(o, "Trap"), "Hidden");
        if (d->type == T_STAIRS && d->stairsKind == 0 && num(stairs, "DesignId", -1) >= 0)
        {
            cJSON *design;
            cJSON_ArrayForEach(design, get(get(project, "Objects"), "StairDesigns")) if (num(design, "Id", -2) == num(stairs, "DesignId", -1)) d->design = design;
        }
        cJSON_ArrayForEach(f, turn) d->turned[dir_of(f->string)] = link_of(f);
    }
}

/* ObjectLooks.SpriteFor: its look for its state and facing. */
static const Sprite *look_of(const Thing *t)
{
    if (t->lookOverride) return t->lookOverride;
    const ObjectDef *d = t->def;
    if (!d && t->category == 5 && t->itemId >= 0 && is_u6()) /* Ultima 6: a box on the map by its state - locked, magically locked, open */
    {
        const Item *box = items_parked_peek(t->uid);
        cJSON *data = NULL, *o;
        cJSON_ArrayForEach(o, get(get(get(gameJson, "Project"), "Containers"), "Containers")) if (num(o, "Id", -2) == t->itemId) { data = o; break; }
        int magic = box ? items_is_magic_locked(box) : cJSON_IsTrue(get(data, "IsMagicallyLocked"));
        int bits = (box ? items_is_locked(box) : cJSON_IsTrue(get(data, "IsLocked"))) | (magic ? 2 : 0) | (box && items_is_open(box) ? 4 : 0);
        if (bits) { const Sprite *s = world_item_look(5, t->itemId, 0, 0, bits, 1, -1); if (s) return s; }
    }
    if (!d) return t->sprite;
    const Sprite *own = d->turned[t->facing] ? d->turned[t->facing] : d->own;
    switch (d->type)
    {
        case T_DOOR:
            if (t->open && d->doorOpening == 2) return own; /* slid away: the door itself, moved */
            return t->open ? (d->open ? d->open : own) : t->locked && d->locked ? d->locked : own;
        case T_LIGHT: return t->spent ? (d->spent ? d->spent : own) : t->lit && d->lit ? d->lit : own;
        case T_INSTRUMENT: return t->lit && d->musicOpen ? d->musicOpen : own; /* a music box, open */
        case T_AMMO: case T_MONEY: case T_LOCKPICK:
        {
            if (is_u6()) return own; /* Ultima 6 / 5: its own look, the number under it (b814) */
            int q = t->quantity > 1 ? t->quantity : 1, level = q > 12 ? 7 : q > 6 ? 6 : q - 1;
            for (; level >= 0; level--) if (d->bundle[level]) return d->bundle[level];
            return own;
        }
        case T_WINDOW: return t->spent ? (d->winBroken ? d->winBroken : own) : t->open && d->winShutters && d->winOpen ? d->winOpen : own;
        case T_PLANT: return d->stageCount && d->stages[t->stage < 0 ? 0 : t->stage >= d->stageCount ? d->stageCount - 1 : t->stage] ? d->stages[t->stage < 0 ? 0 : t->stage >= d->stageCount ? d->stageCount - 1 : t->stage] : own;
        case T_LEVER: return t->open && d->leverOn ? d->leverOn : own;
        case T_STATION: return t->lit && d->working ? d->working : own;
        case T_BEDROLL:
            if (!t->open) return own;
            if (d->facing[t->facing]) return d->facing[t->facing];
            return d->laidOut ? d->laidOut : own;
        case T_USEABLE: return t->spent && d->usedUp ? d->usedUp : own;
        case T_LIQUID:
            for (int i = 0; i < d->liquidCount; i++) if (d->liquidFood[i] == t->liquid && t->liquid >= 0) return d->liquidLook[i] ? d->liquidLook[i] : own;
            return own;
        case T_CHAIR: case T_BED:
            if (t->sleptIn) { int sf = d->facing[t->facing] ? t->facing : d->facing[DIR_S] ? DIR_S : -1; if (sf < 0) for (int i = 0; i < 8 && sf < 0; i++) if (d->facing[i]) sf = i; if (sf >= 0 && d->slept[sf]) return d->slept[sf]; }
            if (d->facing[t->facing]) return d->facing[t->facing];
            if (d->facing[DIR_S]) return d->facing[DIR_S];
            for (int i = 0; i < 8; i++) if (d->facing[i]) return d->facing[i];
            return own;
        default: return own;
    }
}

static void thing_box(const Thing *t, Body *b)
{
    b->table = is_u6() && (!t->def || (t->def->type != T_STAIRS && t->def->type != T_TILE && t->def->type != T_ROOF)); /* Ultima 6: nobody climbs onto a solid thing, however low - as the Apple IIgs (main.s TryMove; b846 tables, b862 everything: a cannon stepped onto) */
    b->left = t->x * unitsX + ((unitsX - t->sizeX) >> 1) + t->offX + t->solidOffX; /* FootprintAt: half, rounded down (whole numbers: doubles are slow on a PS2) */
    b->top = (t->y + 1) * unitsY - t->sizeY + t->offY + t->solidOffY;
    b->width = t->sizeX; b->depth = t->sizeY;
    b->z = t->z; b->height = t->sizeZ;
    if (t->def && t->def->type == T_TILE && t->def->solid && t->def->floorTile && t->z >= LIFTS_PER_FLOOR && t->z % LIFTS_PER_FLOOR == 0) { b->z = t->z - 1; b->height = 1; } /* an upper floor's floor tile: a slab */
}

static int nextUid = 1, thingCap, bodyCap, slabStart, slabEnd;
static void settle_all(void);
static void doors_update(double ms);
static void door_set_open(Thing *t, int open);
static void spawn_bed_covers(void);
static cJSON *containersJson, *booksJson;

static void stair_bodies(Thing *t, Body *out, int max, int *n);

static void ensure_bodies(int more)
{
    if (bodyCount + more < bodyCap) return;
    while (bodyCount + more >= bodyCap) bodyCap = bodyCap * 2 + 16;
    bodies = (Body *)realloc(bodies, sizeof(Body) * (size_t)bodyCap);
}

static void add_thing_body(Thing *t)
{
    t->body = -1;
    t->bodyN = 1;
    if (t->def && t->def->type == T_STAIRS && t->solid && !t->hangs && !t->staysPut)
    {
        Body steps[64];
        int n = 0;
        stair_bodies(t, steps, 64, &n);
        if (n > 0)
        {
            ensure_bodies(n);
            t->body = bodyCount; t->bodyN = n;
            for (int i = 0; i < n; i++) { steps[i].table = 0; bodies[bodyCount++] = steps[i]; }
            return;
        }
    }
    int door = t->def && t->def->type == T_DOOR && t->def->solid;
    if ((!t->solid && !door) || t->hangs || t->staysPut) return; /* hung on the wall, or staying where it's put (the same): in nobody's way */
    if (t->def && t->def->type == T_CHAIR && is_u6() && !is_u5()) return; /* Ultima 6: a chair is walked onto and sat on (Nuvie's sit_on_chair) */
    t->body = bodyCount;
    if (door && !t->solid) { Body *b = &bodies[bodyCount++]; memset(b, 0, sizeof *b); b->z = -100000; return; } /* open: no box till it closes */
    thing_box(t, &bodies[bodyCount++]);
}

static void read_actor_poses(cJSON *character, cJSON *poses, Actor *a)
{
    int idleId = -1, walkingId = -1;
    cJSON *p;
    a->characterId = num(character, "Id", -1);
    a->human = !cJSON_IsFalse(get(character, "IsHuman"));
    a->movement = num(character, "Movement", 0);
    a->flyPrefer = FLY_LIFT;
    a->face = sprite_find(str(character, "FaceSpriteGroup"), str(character, "FaceSpriteName"));
    if (!str(character, "FaceSpriteName")[0]) a->face = NULL;
    a->shownPose = -1;
    a->body = -1;
    /* Every pose it has a sprite for, by the pose's name (Change Pose, Play Pose). */
    cJSON *assigned;
    cJSON_ArrayForEach(assigned, get(character, "PoseSprites"))
    {
        if (a->poseCount >= MAX_POSES) break;
        const char *poseName = NULL;
        cJSON_ArrayForEach(p, get(poses, "Poses")) if (num(p, "Id", -2) == atoi(assigned->string)) poseName = str(p, "Name");
        if (!poseName) continue;
        Pose *pose = &a->poses[a->poseCount++];
        snprintf(pose->name, sizeof pose->name, "%s", poseName);
        const Sprite *south = NULL, *any = NULL;
        cJSON *d;
        cJSON_ArrayForEach(d, get(assigned, "Directions"))
        {
            const Sprite *sp = link_of(d);
            pose->dirs[dir_of(d->string)] = sp;
            if (dir_of(d->string) == DIR_S) south = sp;
            if (!any) any = sp;
        }
        for (int i = 0; i < 8; i++) if (!pose->dirs[i]) pose->dirs[i] = south ? south : any;
        if (is_u6()) four_directions(pose->dirs);
        else if (!is_u8_style()) four_directions_u7(pose->dirs);
    }
    cJSON_ArrayForEach(p, get(poses, "Poses"))
    {
        if (strcmp(str(p, "Name"), "Idle") == 0) idleId = num(p, "Id", -1);
        if (strcmp(str(p, "Name"), "Walking") == 0) walkingId = num(p, "Id", -1);
    }
    char key[16];
    cJSON *sprites = get(character, "PoseSprites");
    for (int pass = 0; pass < 2; pass++)
    {
        snprintf(key, sizeof key, "%d", pass == 0 ? idleId : walkingId);
        cJSON *dirs = get(get(sprites, key), "Directions"), *d;
        const Sprite **into = pass == 0 ? a->idle : a->walking;
        const Sprite *south = NULL, *any = NULL;
        cJSON_ArrayForEach(d, dirs)
        {
            const Sprite *s = link_of(d);
            into[dir_of(d->string)] = s;
            if (dir_of(d->string) == DIR_S) south = s;
            if (!any) any = s;
        }
        for (int i = 0; i < 8; i++) if (!into[i]) into[i] = south ? south : any; /* PoseAssignment.Resolve */
        if (is_u6()) four_directions(into);
        else if (!is_u8_style()) four_directions_u7(into);
    }
    /* ActorSizing: its own size, else from its idle picture (footprint = width / 16, height = what's left / 4). */
    a->sizeX = num(character, "SizeX", 0); a->sizeY = num(character, "SizeY", 0); a->sizeZ = num(character, "SizeZ", 0);
    if (a->sizeX <= 0 || a->sizeY <= 0 || a->sizeZ <= 0)
    {
        int fx = 1, fz = 4;
        const Picture *pic = a->idle[DIR_S] ? sprite_picture_at(a->idle[DIR_S], 0) : NULL;
        if (pic)
        {
            int w = (pic->width + UNIT - 1) / UNIT * UNIT, h = (pic->height + UNIT - 1) / UNIT * UNIT;
            fx = (int)fmax(1, floor(w / (2.0 * UNIT) + 0.5));
            fz = (int)fmax(1, floor((h - fx * UNIT) / 4.0 + 0.5));
        }
        if (a->sizeX <= 0) a->sizeX = fx;
        if (a->sizeY <= 0) a->sizeY = fx;
        if (a->sizeZ <= 0) a->sizeZ = fz;
    }
}

static int floor_of(int lift) { int f = lift / LIFTS_PER_FLOOR + 1; return f < 1 ? 1 : f > MAX_FLOORS ? MAX_FLOORS : f; }
static int base_lift(int floor) { return (floor - 1) * LIFTS_PER_FLOOR; }

/* ---------------- Exult's walking ---------------- */

static int overlaps(const Body *b, int l, int t, int w, int d) { return b->left < l + w && l < b->left + b->width && b->top < t + d && t < b->top + b->depth; }

/* The boxes over a footprint, in their order in bodies[]. The upper floors' painted tiles are nearly all of them (14,000 on a
   30 x 50 map with its storeys) and lie in a grid - floor, row, column: only the ones under the footprint are looked at, found by
   their row (slabRow: where each floor's row starts), where every step of every path looked at all of them (b854). */
static int *slabRow; /* [(floor - 2) * mapH + row]: the first slab of it in bodies[]; one more at the end */
typedef struct BodyScan { int l, t, w, d, i, stage, f, y, y1, end; } BodyScan;
static BodyScan bodies_over(int l, int t, int w, int d) { return (BodyScan){ l, t, w, d, 0, slabRow ? 0 : 2, 0, 0, 0, 0 }; }
static int next_body(BodyScan *s) /* -1: no more */
{
    for (;;)
    {
        if (s->stage == 1)
        {
            while (s->i < s->end)
            {
                const Body *b = &bodies[s->i];
                if (b->left >= s->l + s->w) break;
                int k = s->i++;
                if (overlaps(b, s->l, s->t, s->w, s->d)) return k;
            }
            /* the next row under it, or the next floor */
            if (++s->y > s->y1)
            {
                if (++s->f > MAX_FLOORS) { s->stage = 2; s->i = slabEnd; continue; }
                s->y = s->t < 0 ? 0 : s->t / unitsY; s->y1 = (s->t + s->d - 1) / unitsY;
                if (s->y1 >= mapH) s->y1 = mapH - 1;
                if (s->y > s->y1 || s->t + s->d <= 0) { s->y = s->y1; s->i = s->end = 0; continue; }
            }
            int lo = slabRow[(s->f - 2) * mapH + s->y], hi = slabRow[(s->f - 2) * mapH + s->y + 1];
            s->end = hi;
            while (lo < hi) { int m = (lo + hi) / 2; if (bodies[m].left + unitsX <= s->l) lo = m + 1; else hi = m; } /* the first that reaches the footprint */
            s->i = lo;
            continue;
        }
        int stop = s->stage == 0 ? slabStart : bodyCount;
        while (s->i < stop) { int k = s->i++; if (overlaps(&bodies[k], s->l, s->t, s->w, s->d)) return k; }
        if (s->stage == 2) return -1;
        s->stage = 1; s->f = 1; s->y = s->y1 = 0; s->i = s->end = 0;
    }
}
#define BODIES_OVER(i, l, t, w, d) for (BodyScan scan_##i = bodies_over(l, t, w, d), *on_##i = &scan_##i; on_##i; on_##i = NULL) for (int i; (i = next_body(on_##i)) >= 0; )

/* The lift something standing on the footprint stands at: on the highest solid under it that starts below the next floor's slab. */
static int standing_lift(int l, int t, int w, int d, int floor)
{
    int ceilingFrom = base_lift(floor) + LIFTS_PER_FLOOR - 1, best = 0;
    BODIES_OVER(i, l, t, w, d)
        if (bodies[i].z < ceilingFrom && bodies[i].z + bodies[i].height > best) best = bodies[i].z + bodies[i].height;
    return best;
}

static int is_clear(const Body **here, int n, int lift, int height)
{
    for (int i = 0; i < n; i++) if (here[i]->z < lift + height && lift < here[i]->z + here[i]->height) return 0;
    return 1;
}

static int floor_below(const Body **here, int n, int lift)
{
    int best = 0;
    for (int i = 0; i < n; i++) if (here[i]->z < lift) { int top = here[i]->z + here[i]->height; if (top > lift) top = lift; if (top > best) best = top; }
    return best;
}

static int step_unit(const Body **here, int n, int lift, int height, int *newLift)
{
    int l;
    for (l = lift; l <= lift + 1; l++) if (is_clear(here, n, l, height)) break;
    if (l > lift + 1)
    {
        l = floor_below(here, n, lift);
        if (l >= lift || !is_clear(here, n, l, height)) return 0;
    }
    if (l <= lift)
    {
        l = floor_below(here, n, lift);
        if (!is_clear(here, n, l, height)) return 0;
    }
    *newLift = l;
    return 1;
}

/* LiquidUnder: real water (1) or lava (2) when every part of the footprint is over it (lava wins); else 0 - half on the shore is on the shore. */
static int liquid_under(int l, int t, int w, int d)
{
    if (!liquid) return 0;
    int found = 0;
    for (int y = t; y < t + d; y++)
        for (int x = l; x < l + w; x++)
        {
            int cx = x / unitsX, cy = y / unitsY;
            if (cx < 0 || cy < 0 || cx >= mapW || cy >= mapH) return 0;
            int q = liquid[cy * mapW + cx];
            if (!q) return 0;
            if (q == 2 || !found) found = q;
        }
    return found;
}
static int u8LiquidOk; /* the player's own step (not a planned walk): water and lava may be walked into */

static int ground_walkable(int l, int t, int w, int d)
{
    for (int y = t; y < t + d; y++)
        for (int x = l; x < l + w; x++)
        {
            int cx = x / unitsX, cy = y / unitsY;
            if (cx < 0 || cy < 0 || cx >= mapW || cy >= mapH) return 0;
            if (!walkable[cy * mapW + cx]) return 0;
        }
    return 1;
}

/* TryStepActor for the player: the lift they'd stand at, or -1 if they can't. */
/* Reach's walk (world_reachable): only the boxes round the player are looked at for each of its many steps. */
static int stepWindowOn, stepWindowL, stepWindowT, stepWindowR, stepWindowB, *stepWindow, stepWindowN, stepWindowCap;

/* Testing (SANDCASTLE_STEP_DEBUG set): why a step was refused, and what was in the way. */
static int step_debug(void) { static int on = -1; if (on < 0) on = getenv("SANDCASTLE_STEP_DEBUG") != NULL; return on; }
static void step_refused(const char *why, int l, int t, int w, int d, int lift, int height, const Body **solids, int ns)
{
    if (!step_debug()) return;
    fprintf(stderr, "STEP refused (%s): foot %d,%d %dx%d lift %d height %d;", why, l, t, w, d, lift, height);
    for (int i = 0; i < ns && i < 12; i++) fprintf(stderr, " [%d,%d %dx%d z%d h%d]", solids[i]->left, solids[i]->top, solids[i]->width, solids[i]->depth, solids[i]->z, solids[i]->height);
    fprintf(stderr, "\n");
}

static int stepMaxDrop = 1; /* how far down a step may go (ActorMaxDrop; the Ultima 8 Avatar walks off ledges: any) */
static int try_step(int l, int t, int w, int d, int lift, int height)
{
    int W = mapW * unitsX, H = mapH * unitsY;
    if (wraps && (l < 0 || t < 0 || l + w > W || t + d > H) && w <= W && d <= H)
    {
        /* TryStepAcrossSeam: over the seam of a map that wraps around, each piece on either side must take it; it stands at the highest */
        if (l < -W || t < -H || l > 2 * W || t > 2 * H) return -1;
        int xs[2][2], ys[2][2], nx = 0, ny = 0, highest = -1;
        if (l < 0) { xs[nx][0] = l + W; xs[nx++][1] = W; xs[nx][0] = 0; xs[nx++][1] = l + w; }
        else if (l + w > W) { xs[nx][0] = l; xs[nx++][1] = W; xs[nx][0] = 0; xs[nx++][1] = l + w - W; }
        else { xs[nx][0] = l; xs[nx++][1] = l + w; }
        if (t < 0) { ys[ny][0] = t + H; ys[ny++][1] = H; ys[ny][0] = 0; ys[ny++][1] = t + d; }
        else if (t + d > H) { ys[ny][0] = t; ys[ny++][1] = H; ys[ny][0] = 0; ys[ny++][1] = t + d - H; }
        else { ys[ny][0] = t; ys[ny++][1] = t + d; }
        for (int i = 0; i < nx; i++)
            for (int k = 0; k < ny; k++)
            {
                if (xs[i][1] <= xs[i][0] || ys[k][1] <= ys[k][0]) continue;
                int part = try_step(xs[i][0], ys[k][0], xs[i][1] - xs[i][0], ys[k][1] - ys[k][0], lift, height);
                if (part < 0) return -1;
                if (part > highest) highest = part;
            }
        return highest;
    }
    if (l < 0 || t < 0 || l + w > mapW * unitsX || t + d > mapH * unitsY) return -1;
    if (cliffFromX >= 0 && edge_stops(cliffFromX, cliffFromY, (l + w / 2) / unitsX, (t + d / 2) / unitsY, cliffPlayer)) { step_refused("a cliff", l, t, w, d, lift, height, NULL, 0); return -1; }
    static const Body *here[512], *solids[2048];
    int ns = 0;
    if (stepWindowOn && l >= stepWindowL && t >= stepWindowT && l + w <= stepWindowR && t + d <= stepWindowB)
    { for (int k = 0; k < stepWindowN && ns < 2048; k++) if (overlaps(&bodies[stepWindow[k]], l, t, w, d)) solids[ns++] = &bodies[stepWindow[k]]; }
    else { BODIES_OVER(i, l, t, w, d) { if (ns >= 2048) break; solids[ns++] = &bodies[i]; } }
    int highest = -1;
    for (int y = t; y < t + d; y++)
        for (int x = l; x < l + w; x++)
        {
            int n = 0;
            for (int i = 0; i < ns && n < 512; i++) if (overlaps(solids[i], x, y, 1, 1)) here[n++] = solids[i];
            for (int i = 0; i < n; i++) if (here[i]->table && here[i]->z <= lift + 1 && here[i]->z + here[i]->height > lift) { step_refused("a table", x, y, 1, 1, lift, height, here, n); return -1; } /* Ultima 6: never climbed onto */
            int unitLift;
            if (!step_unit(here, n, lift, height, &unitLift)) { step_refused("a unit", x, y, 1, 1, lift, height, here, n); return -1; }
            if (unitLift > highest) highest = unitLift;
        }
    if (lift - highest > stepMaxDrop) { step_refused("a drop", l, t, w, d, lift, height, solids, ns); return -1; }
    if (!is_clear(solids, ns, highest, height)) { step_refused("not clear", l, t, w, d, highest, height, solids, ns); return -1; }
    if (highest == 0 && u8View && liquid_under(l, t, w, d)) { if (!u8LiquidOk) { step_refused("deep water or lava", l, t, w, d, lift, height, solids, ns); return -1; } } /* Ultima 8: only the player walks in, as they choose */
    else if (highest == 0 && !ground_walkable(l, t, w, d)) { step_refused("ground", l, t, w, d, lift, height, solids, ns); return -1; }
    return highest;
}

static void player_foot(double px, double py, int *l, int *t)
{
    double feetY = py + tileH / 2.0;
    *l = (int)floor((px - player.sizeX * UNIT / 2.0) / UNIT + 0.5);
    *t = (int)floor((feetY - player.sizeY * UNIT) / UNIT + 0.5);
}


/* Ultima 6 / 5 stacks (Editor/U6QuantityDigits.cs): a stack of more than one shows how many under it, in tiny digits - the maker's
   (Sprite Editor > Fonts > "Quantity Digits": 10 frames, 0 to 9) or the built-in 3 x 5 ones, white and pulsing (white, light grey,
   grey, light grey - a quarter second each: PulseShades), on a dark outline; bottom-centre of the box (x, y, w, h). */
void world_draw_quantity(uint32_t *pixels, int quantity, int x, int y, int w, int h, uint32_t ms)
{
    static const unsigned char digits[10][5] = { {7,5,5,5,7}, {2,6,2,2,7}, {7,1,7,4,7}, {7,1,3,1,7}, {5,5,7,1,1},
                                                  {7,4,7,1,7}, {7,4,7,5,7}, {7,1,1,2,2}, {7,5,7,5,7}, {7,5,7,1,7} };
    static const uint32_t shades[4] = { 0xFFFFFFFFu, 0xFFCCCCCCu, 0xFF999999u, 0xFFCCCCCCu };
    if (quantity <= 1) return;
    if (quantity > 999) quantity = 999;
    char text[8]; snprintf(text, sizeof text, "%d", quantity);
    int n = (int)strlen(text), pw = n * 4 + 1, ph = 7;
    uint32_t px[13 * 7], out[13 * 7];
    memset(px, 0, sizeof px);
    const Sprite *own = sprite_find("Fonts", "Quantity Digits");
    if (own && own->frameCount < 10) own = NULL;
    uint32_t white = shades[(ms / 250) % 4];
    for (int k = 0; k < n; k++)
    {
        int d = text[k] - '0', ox = 1 + k * 4;
        const Picture *f = own ? frame_picture(&own->frames[d]) : NULL;
        for (int yy = 0; yy < 5; yy++)
            for (int xx = 0; xx < 3; xx++)
            {
                uint32_t c;
                if (f) { int fx = xx < f->width ? xx : f->width - 1, fy = yy < f->height ? yy : f->height - 1; c = f->pixels[fy * f->width + fx]; }
                else c = (digits[d][yy] >> (2 - xx) & 1) ? white : 0;
                if ((c >> 24) != 0) px[(yy + 1) * pw + ox + xx] = c | 0xFF000000u;
            }
    }
    for (int yy = 0; yy < ph; yy++)
        for (int xx = 0; xx < pw; xx++)
        {
            uint32_t c = px[yy * pw + xx];
            if (!(c >> 24))
                for (int dy = -1; dy <= 1 && !c; dy++)
                    for (int dx = -1; dx <= 1 && !c; dx++)
                    {
                        int nx = xx + dx, ny = yy + dy;
                        if (nx >= 0 && ny >= 0 && nx < pw && ny < ph && (px[ny * pw + nx] >> 24)) c = 0xFF000000u;
                    }
            out[yy * pw + xx] = c;
        }
    Picture p = { pw, ph, out };
    p.fleeting = 1;
    world_blit(pixels, &p, x + (w - pw) / 2, y + h - ph, pw, ph);
}

/* ---------------- Loading ---------------- */

int world_build(cJSON *root);
static void resume_ride(void);

int world_load(const char *folder)
{
    if (!sprites_load(folder)) { snprintf(error_text, sizeof error_text, "Couldn't read %s/sprites.sdbx (missing, damaged, or not this game's).", folder); return 0; }
    char path[1100];
    snprintf(path, sizeof path, "%s/game.sdbx", folder);
    game_log("World: sprites read.");
    /* read straight into its tree, a piece at a time (jsonstream.c): never the file and its text whole in memory */
    json_arena_begin();
    int damaged = 0;
    cJSON *root = json_stream_parse_file(path, &damaged);
    json_arena_end(root);
    if (!root && !damaged) { snprintf(error_text, sizeof error_text, "Couldn't read %s (missing, damaged, or not this game's).", path); return 0; }
    { extern long saveGuessBytes; if (!saveGuessBytes) saveGuessBytes = 5L << 20; } /* (save.c's progress: the first save's guess) */
    { char line[96]; snprintf(line, sizeof line, "World: game.sdbx read (%ld KB in blocks).", json_arena_bytes() / 1024); game_log(line); }
    if (!root) { snprintf(error_text, sizeof error_text, "game.sdbx is damaged."); return 0; }
    return world_build(root);
}

/* The world from a game's data (game.sdbx's, or a save's). */
/* ---------------- Spawn points (GameTestWindow.Spawns.cs) ---------------- */

enum { S_LOITER_TYPE = 11, S_WANDER_TYPE = 12 }; /* ScheduleType.Loiter / Wander */
static unsigned spawnRng = 2166136261u;
static int spawn_rnd(int n) { spawnRng = spawnRng * 1103515245u + 12345u; return n > 0 ? (int)((spawnRng >> 8) % (unsigned)n) : 0; }

/* As Ultima VII's monster eggs: the first time the map is built, each of a point's characters has its chance for each of how
   many - a copy of its own (id: the character's + 1000000 x (500 + n), clear of the copies of characters placed more than once)
   by the point, its timetable the point's all day: Loiter within its reach, or, free, Wander unbounded. */
static Actor *actor_of(int i);

/* Whether a cell is taken: by a placement on the map (while the map is built), or by someone on it (in play). */
static int spawn_cell_taken(cJSON *placed, int x, int y, int onFloor)
{
    if (placed)
    {
        cJSON *p;
        cJSON_ArrayForEach(p, placed) if (!flag(p, "Dead") && num(p, "X", -1) == x && num(p, "Y", -1) == y && num(p, "Floor", 1) == onFloor) return 1;
        return 0;
    }
    for (int a = 0; a <= npcCount; a++)
    {
        Actor *who = actor_of(a);
        if (!who || who->gone) continue;
        if ((int)floor(who->px / tileW) == x && (int)floor(who->py / tileH) == y && floor_of(who->lift < 0 ? 0 : who->lift) == onFloor) return 1;
    }
    return 0;
}

/* SpawnCopies: a monster egg's characters, each by its chance for each of how many, a copy of its own on a free cell by the egg
   (its own first, then the rings round it), its timetable the egg's all day. placed: the map's placements (as the map is built,
   a placement each); NULL: in play (each put on the map at once). */
static void spawn_copies(cJSON *spawn, cJSON *characters, cJSON *placed)
{
    int sx = num(spawn, "X", 0), sy = num(spawn, "Y", 0), sf = num(spawn, "Floor", 1), isFree = flag(spawn, "Free");
    int reach = num(spawn, "WanderTiles", 12);
    cJSON *entry;
    cJSON_ArrayForEach(entry, get(spawn, "Entries"))
    {
        cJSON *kind = NULL, *ch;
        cJSON_ArrayForEach(ch, characters) if (num(ch, "Id", -2) == num(entry, "CharacterId", -1)) { kind = ch; break; }
        if (!kind || flag(kind, "IsTestPlayer")) continue;
        int count = num(entry, "Count", 1);
        for (int k = 0; k < (count > 1 ? count : 1); k++)
        {
            if (spawn_rnd(100) >= num(entry, "Percent", 100)) continue;
            int at = -1, ax = 0, ay = 0;
            for (int ring = 0; ring <= 3 && at < 0; ring++)
                for (int dy = -ring; dy <= ring && at < 0; dy++)
                    for (int dx = -ring; dx <= ring && at < 0; dx++)
                    {
                        if ((abs(dx) > abs(dy) ? abs(dx) : abs(dy)) != ring) continue;
                        int x = sx + dx, y = sy + dy;
                        if (x < 0 || y < 0 || x >= mapW || y >= mapH) continue;
                        if (!spawn_cell_taken(placed, x, y, sf)) { at = 1; ax = x; ay = y; }
                    }
            if (at < 0) break;
            int base = num(kind, "Id", -1) % COPY_STEP, copies = 500;
            cJSON_ArrayForEach(ch, characters) if (num(ch, "Id", -1) % COPY_STEP == base && num(ch, "Id", -1) / COPY_STEP >= copies) copies = num(ch, "Id", -1) / COPY_STEP + 1;
            cJSON *copy = cJSON_Duplicate(kind, 1);
            cJSON_ReplaceItemInObject(copy, "Id", cJSON_CreateNumber(base + COPY_STEP * copies));
            if (get(copy, "IsInParty")) cJSON_ReplaceItemInObject(copy, "IsInParty", cJSON_CreateFalse());
            cJSON *schedule = cJSON_CreateArray();
            for (int period = 0; period < 8; period++)
            {
                cJSON *e = cJSON_CreateObject();
                cJSON_AddNumberToObject(e, "Period", period);
                cJSON_AddNumberToObject(e, "Type", isFree ? S_WANDER_TYPE : S_LOITER_TYPE); /* ScheduleType Wander / Loiter */
                cJSON_AddNumberToObject(e, "X", sx); cJSON_AddNumberToObject(e, "Y", sy);
                cJSON_AddNumberToObject(e, "WorkAreaTiles", isFree ? 0 : (reach > 1 ? reach : 1) * (tileW / 8 > 1 ? (int)floor(tileW / 8.0 + 0.5) : 1)); /* map squares as Exult tiles */
                cJSON_AddItemToArray(schedule, e);
            }
            cJSON_DeleteItemFromObject(copy, "Schedules");
            cJSON_AddItemToObject(copy, "Schedules", schedule);
            cJSON_AddItemToArray(characters, copy);
            if (!placed)
            {
                /* in play: on the map now, with its things, health and timetable (BringOntoMap) */
                items_add_carrier(copy);
                vitals_add(base + COPY_STEP * copies);
                int actor = world_add_actor(copy, ax, ay, sf);
                if (actor > 0) schedules_add(actor);
                continue;
            }
            int top = 0;
            cJSON *p;
            cJSON_ArrayForEach(p, placed) if (num(p, "Id", 0) > top) top = num(p, "Id", 0);
            cJSON *placement = cJSON_CreateObject();
            cJSON_AddNumberToObject(placement, "Id", top + 1);
            cJSON_AddNumberToObject(placement, "CharacterId", base + COPY_STEP * copies);
            cJSON_AddNumberToObject(placement, "X", ax); cJSON_AddNumberToObject(placement, "Y", ay);
            cJSON_AddNumberToObject(placement, "Floor", sf);
            cJSON_AddNumberToObject(placement, "Facing", DIR_S);
            cJSON_AddItemToArray(placed, placement);
        }
    }
}

static void set_flag(cJSON *o, const char *k, int v) { cJSON_DeleteItemFromObject(o, k); cJSON_AddItemToObject(o, k, cJSON_CreateBool(v)); }

/* HatchSpawnPoints: as the map is built, the monster eggs set off as it's entered (CachedIn) and not hatched - their characters among
   the placements. A nocturnal one waits for the eggs' first look (eggs.c), which knows the hour. */
static void hatch_spawn_points(cJSON *map, cJSON *characters)
{
    cJSON *spawn, *placed = get(map, "Characters");
    if (!cJSON_IsArray(placed)) { cJSON_DeleteItemFromObject(map, "Characters"); placed = cJSON_AddArrayToObject(map, "Characters"); }
    cJSON_ArrayForEach(spawn, get(map, "SpawnPoints"))
    {
        if (num(spawn, "Kind", 0) != 0 || num(spawn, "Criteria", 0) != 0 || flag(spawn, "Nocturnal") || flag(spawn, "HatchedRuntime") || flag(spawn, "GoneRuntime")) continue;
        set_flag(spawn, "HatchedRuntime", 1);
        if (flag(spawn, "Once")) set_flag(spawn, "GoneRuntime", 1);
        if (spawn_rnd(100) + 1 > num(spawn, "Probability", 100)) continue;
        spawn_copies(spawn, characters, placed);
    }
}

/* A monster egg hatching in play (eggs.c): its characters on the map at once. */
void world_spawn_now(void *spawn)
{
    spawn_copies((cJSON *)spawn, get(get(get(gameJson, "Project"), "Characters"), "Characters"), NULL);
}

int world_floor_of_lift(int lift) { return floor_of(lift < 0 ? 0 : lift); }

int world_build(cJSON *root)
{
    cJSON *project = get(root, "Project"), *map = get(project, "Map");
    snprintf(title, sizeof title, "%s", str(get(project, "Manifest"), "ProjectName"));
    snprintf(mapName, sizeof mapName, "%s", str(get(project, "Map"), "MapName"));
    if (!map) { snprintf(error_text, sizeof error_text, "The game has no map."); return 0; }
    read_objects(project);

    mapW = num(map, "Width", 1); mapH = num(map, "Height", 1);
    wraps = flag(map, "WrapsAround");
    cJSON *tileset = get(map, "Tileset"), *e;
    tileW = num(tileset, "TileWidth", 32); tileH = num(tileset, "TileHeight", 32);
    u8View = !strcmp(str(get(project, "Manifest"), "Style"), "Ultima8"); sheetTileW = tileW; sheetTileH = tileH; /* (gameJson isn't set yet) */
    if (u8View) tileW = tileH; /* Ultima 8: a tile on the sheet is a diamond W x H, on the map a square cell H x H */
    unitsX = tileW / UNIT > 0 ? tileW / UNIT : 1; unitsY = tileH / UNIT > 0 ? tileH / UNIT : 1;
    u8OriginX = (double)mapH * tileH;
    snprintf(sheetNames[0], sizeof sheetNames[0], "%s", str(tileset, "TilesetSpriteName"));
    sheetCount = 1;
    cJSON_ArrayForEach(e, get(tileset, "ExtraSheetNames")) if (sheetCount < 8) snprintf(sheetNames[sheetCount++], sizeof sheetNames[0], "%s", e->valuestring);
    int first = 1;
    cJSON *layer;
    free(overlay); overlay = NULL;
    cJSON_ArrayForEach(layer, get(map, "Layers"))
    {
        int floor = first ? 1 : num(layer, "Floor", 1);
        if (!first && floor <= 1 && !strcmp(str(layer, "Name"), "Overlay"))
        {
            /* the overlay (MapData.OverlayLayer): drawn over the ground, its rules the square's */
            overlay = (int *)malloc(sizeof(int) * (size_t)(mapW * mapH));
            int i = 0, packedCount = 0;
            const int *packed = cJSON_GetPackedInts(get(layer, "TileIndices"), &packedCount);
            for (; i < packedCount && i < mapW * mapH; i++) overlay[i] = packed[i];
            if (!packed) cJSON_ArrayForEach(e, get(layer, "TileIndices")) if (i < mapW * mapH) overlay[i++] = e->valueint;
            for (; i < mapW * mapH; i++) overlay[i] = -1;
            cJSON_ForgetPackedInts(get(layer, "TileIndices")); /* (as below) */
            continue;
        }
        first = 0;
        if (floor < 1 || floor > MAX_FLOORS || floors[floor]) continue;
        if (floor > 1 && is_u6()) continue; /* Ultima 6 has no upper floors: buildings are one floor (U6GameWindow.Floors NoUpperFloors) */
        floors[floor] = (int *)malloc(sizeof(int) * (size_t)(mapW * mapH));
        int i = 0, packedCount = 0;
        const int *packed = cJSON_GetPackedInts(get(layer, "TileIndices"), &packedCount); /* kept as one block (cJSON_PackedInts) */
        for (; i < packedCount && i < mapW * mapH; i++) floors[floor][i] = packed[i];
        if (!packed) cJSON_ArrayForEach(e, get(layer, "TileIndices")) if (i < mapW * mapH) floors[floor][i++] = e->valueint;
        for (; i < mapW * mapH; i++) floors[floor][i] = -1;
        cJSON_ForgetPackedInts(get(layer, "TileIndices")); /* the map plays from floors[]; world_save writes them back (1 MB for 512 x 512, held twice) */
    }
    /* The ground's walkable cells (Tile Properties). */
    walkable = (unsigned char *)malloc((size_t)(mapW * mapH));
    water = (unsigned char *)calloc((size_t)(mapW * mapH), 1);
    free(liquid); liquid = (unsigned char *)calloc((size_t)(mapW * mapH), 1);
    free(underTile); underTile = NULL; /* (cell_rules) */
    cJSON *byKey = get(get(project, "TileProperties"), "ByTileKey");
    free(groundSound); groundSound = (unsigned char *)calloc((size_t)(mapW * mapH), 1);
    free(sightRule); free(noMissiles); free(slowGround); free(rampTile); free(heights);
    sightRule = (unsigned char *)calloc((size_t)(mapW * mapH), 1);
    noMissiles = (unsigned char *)calloc((size_t)(mapW * mapH), 1);
    slowGround = (unsigned char *)calloc((size_t)(mapW * mapH), 1);
    rampTile = (unsigned char *)calloc((size_t)(mapW * mapH), 1);
    for (int i = 0; i < mapW * mapH; i++) cell_rules(byKey, i);
    /* the ground's heights (MapData.Heights; none: all 0 - no cliffs) */
    heights = NULL;
    {
        cJSON *hs = get(map, "Heights");
        int n = 0, any = 0;
        const int *packed = cJSON_GetPackedInts(hs, &n);
        if (!packed) n = cJSON_GetArraySize(hs);
        if (n >= mapW * mapH)
        {
            heights = (unsigned char *)calloc((size_t)(mapW * mapH), 1);
            int i = 0;
            if (packed) for (; i < mapW * mapH; i++) heights[i] = (unsigned char)packed[i];
            else cJSON_ArrayForEach(e, hs) if (i < mapW * mapH) heights[i++] = (unsigned char)e->valueint;
            for (i = 0; i < mapW * mapH; i++) if (heights[i]) any = 1;
            if (!any) { free(heights); heights = NULL; }
        }
    }

    /* Things: objects on the map, placed books and containers. */
    cJSON *objects = get(map, "Objects"), *items = get(map, "Items"), *o;
    int capacity = cJSON_GetArraySize(objects) + cJSON_GetArraySize(items) + 1;
    thingCap = capacity + 64;
    /* a box for each tile painted on an upper floor - counted, not room for all nine floors full (66 MB for a 512 x 512 map, b856) */
    int slabsPainted = 0, peopleMost = cJSON_GetArraySize(get(map, "Characters")) + cJSON_GetArraySize(get(get(project, "Characters"), "Characters")) + 64;
    for (int f = 2; f <= MAX_FLOORS; f++) if (floors[f]) for (int i = 0; i < mapW * mapH; i++) slabsPainted += floors[f][i] >= 0;
    bodyCap = capacity + 64 + slabsPainted + peopleMost;
    game_log("World: floors and tile properties built.");
    things = (Thing *)calloc((size_t)thingCap, sizeof(Thing));
    bodies = (Body *)calloc((size_t)bodyCap, sizeof(Body));
    { char line[160]; snprintf(line, sizeof line, "World: map %dx%d, %d things (%u bytes each), %d bodies (%u bytes each).", mapW, mapH, thingCap, (unsigned)sizeof(Thing), bodyCap, (unsigned)sizeof(Body)); game_log(line); }
    cJSON_ArrayForEach(o, objects)
    {
        if (num(o, "ContainerInstanceId", -1) >= 0) continue;
        const ObjectDef *d = def_of(num(o, "ObjectId", -1));
        if (!d) continue;
        if (is_u6() && (d->type == T_ROOF || num(o, "Z", 0) >= base_lift(2))) continue; /* Ultima 6: no roofs, no upper floors (U6GameWindow.Objects) */
        Thing *t = &things[thingCount++];
        t->def = d;
        t->placed = o; /* its Map Editor entry (a save writes it back) */
        t->uid = nextUid++; t->category = 4; t->itemId = d->id; t->instanceId = num(o, "InstanceId", 0);
        if (cJSON_IsNumber(get(o, "HitPointsRuntime")) && num(o, "HitPointsRuntime", -1) >= 0) { t->hp = num(o, "HitPointsRuntime", 0); t->hpSet = 1; }
        t->quantity = num(o, "Quantity", 1) > 0 ? num(o, "Quantity", 1) : 1;
        t->x = num(o, "X", 0); t->y = num(o, "Y", 0); t->z = num(o, "Z", 0);
        t->offX = num(o, "OffsetX", 0); t->offY = num(o, "OffsetY", 0); t->facing = num(o, "Facing", DIR_S) & 7;
        cJSON *so = get(o, "StartsOpen"), *sl = get(o, "StartsLit"), *sk = get(o, "StartsLocked"), *lr = get(o, "IsLockedRuntime");
        t->locked = d->type == T_DOOR && (cJSON_IsBool(lr) ? cJSON_IsTrue(lr) : cJSON_IsBool(sk) ? cJSON_IsTrue(sk) : d->doorStartsLocked);
        t->open = d->type == T_DOOR && (cJSON_IsBool(so) ? cJSON_IsTrue(so) : d->doorStartsOpen);
        cJSON *litNow = get(o, "IsLitRuntime");
        t->lit = d->type == T_LIGHT && (cJSON_IsBool(litNow) ? cJSON_IsTrue(litNow) : cJSON_IsBool(sl) ? cJSON_IsTrue(sl) : d->lightStartsLit);
        t->spent = flag(o, "IsSpentRuntime");
        t->sprung = flag(o, "TrapSprungRuntime");
        cJSON *openNow = get(o, "IsOpenRuntime");
        if (d->type == T_WINDOW) t->open = d->winShutters && (cJSON_IsBool(openNow) ? cJSON_IsTrue(openNow) : cJSON_IsBool(so) ? cJSON_IsTrue(so) : d->winStartsOpen);
        if (d->type == T_LEVER) t->open = d->leverKind != 2 && (cJSON_IsBool(openNow) ? cJSON_IsTrue(openNow) : cJSON_IsBool(so) ? cJSON_IsTrue(so) : d->leverStartsOn);
        if (d->type == T_BEDROLL) t->open = cJSON_IsTrue(openNow);
        if (d->type == T_VEHICLE) t->open = cJSON_IsTrue(openNow); /* boarded (a game saved while riding) */
        t->stage = num(o, "StartStage", 0);
        if (t->stage >= d->stageCount) t->stage = d->stageCount > 0 ? d->stageCount - 1 : 0;
        if (t->stage < 0) t->stage = 0;
        t->grow = cJSON_IsNumber(get(o, "GrowMinutesRuntime")) ? get(o, "GrowMinutesRuntime")->valuedouble : 0;
        cJSON *full = get(o, "LiquidIdRuntime");
        if (!cJSON_IsNumber(full)) full = get(o, "StartsFullOfId");
        t->liquid = d->type != T_LIQUID ? -1 : cJSON_IsNumber(full) ? full->valueint : d->liquidStart;
        if (d->type == T_PLANT) t->fixedFrame = 0;
        if (d->type == T_KEYCHAIN) t->fixedFrame = 1; /* its frames are its states: the first until it holds keys */
        if (d->type == T_KEYCHAIN && cJSON_IsNumber(get(o, "FrameRuntime"))) t->fixedFrame = num(o, "FrameRuntime", 0) + 1;
        if (d->design)
        {
            /* StairDesign.Resolve: its own pose for the way it faces, else the first with steps */
            cJSON *pose, *first = NULL;
            cJSON_ArrayForEach(pose, get(d->design, "Poses"))
                if (cJSON_GetArraySize(get(pose, "Steps")) > 0) { if (!first) first = pose; if (num(pose, "Facing", -1) == t->facing && !t->steps) t->steps = get(pose, "Steps"); }
            if (!t->steps && first) t->steps = get(first, "Steps");
        }
        t->burnLeft = get(o, "BurnLeftRuntime") && cJSON_IsNumber(get(o, "BurnLeftRuntime")) ? get(o, "BurnLeftRuntime")->valuedouble : -1;
        int turned = (d->turned[0] || d->turned[2] || d->turned[4] || d->turned[6]) && (t->facing == DIR_E || t->facing == DIR_W);
        t->sizeX = turned ? d->sizeY : d->sizeX; t->sizeY = turned ? d->sizeX : d->sizeY;
        int flat = d->type == T_TRAP || (d->type == T_TILE && !d->solid);
        t->sizeZ = flat ? 0 : d->sizeZ;
        t->solid = d->solid && !(d->type == T_DOOR && t->open);
        t->solidOffX = turned ? d->solidOffY : d->solidOffX; t->solidOffY = turned ? d->solidOffX : d->solidOffY;
        t->hangs = flag(o, "HangsOnWall"); t->staysPut = flag(o, "StaysPut");
        t->kitBody = num(o, "KitBodyId", 0); t->kitIndex = num(o, "KitIndex", 0); t->fineX = num(o, "FineX", 0); t->fineY = num(o, "FineY", 0);
        if (is_u6() && !t->hangs && !t->kitBody) t->offX = t->offY = 0; /* Ultima 6: things in the middle of their squares, as the Apple IIgs (U6OnWholeSquares, b862) - an Object Kit's pieces where they were glued */
        t->elevates = d->elevates; t->liesUnder = flag(o, "LiesUnder"); t->wallSetPiece = flag(o, "WallSetPiece"); t->vehicle = num(o, "VehicleStateId", 0) > 0 ? num(o, "VehicleStateId", 0) : 0;
        t->homeFloor = floor_of(t->z < 0 ? 0 : t->z);
        if (t->sizeX < 1) t->sizeX = 1;
        if (t->sizeY < 1) t->sizeY = 1;
        add_thing_body(t);
    }
    cJSON *containers = get(get(project, "Containers"), "Containers"), *books = get(get(root, "Books"), "Books");
    containersJson = containers; booksJson = books;
    cJSON_ArrayForEach(o, items)
    {
        int category = num(o, "Category", 0), id = num(o, "ItemId", -1);
        cJSON *data = NULL, *c;
        if (category != 5 && category != 3) continue; /* placed containers and books (ReferencedItemCategory) */
        cJSON *source = category == 5 ? containers : books;
        cJSON_ArrayForEach(c, source) if (num(c, "Id", -2) == id) data = c;
        if (!data) continue;
        Thing *t = &things[thingCount++];
        t->uid = nextUid++; t->category = category; t->itemId = id; t->quantity = 1; t->instanceId = num(o, "InstanceId", 0);
        t->placed = o;
        t->sprite = sprite_find(str(data, "SpriteGroup"), str(data, "SpriteName"));
        t->x = num(o, "X", 0); t->y = num(o, "Y", 0); t->z = num(o, "Z", 0); t->offX = num(o, "OffsetX", 0); t->offY = num(o, "OffsetY", 0);
        t->sizeX = num(data, "SizeX", 1); t->sizeY = num(data, "SizeY", 1); t->sizeZ = num(data, "SizeZ", 1);
        t->solid = flag(data, "IsSolid"); t->solidOffX = num(data, "SolidOffsetX", 0); t->solidOffY = num(data, "SolidOffsetY", 0);
        t->hangs = flag(o, "HangsOnWall"); t->staysPut = flag(o, "StaysPut");
        t->kitBody = num(o, "KitBodyId", 0); t->kitIndex = num(o, "KitIndex", 0); t->fineX = num(o, "FineX", 0); t->fineY = num(o, "FineY", 0);
        if (is_u6() && !t->hangs && !t->kitBody) t->offX = t->offY = 0; /* Ultima 6: things in the middle of their squares, as the Apple IIgs (U6OnWholeSquares, b862) - an Object Kit's pieces where they were glued */
        t->elevates = flag(data, "AllowElevation"); t->liesUnder = flag(o, "LiesUnder");
        t->homeFloor = floor_of(t->z < 0 ? 0 : t->z);
        add_thing_body(t);
    }
    /* Object Kits: their anchors and floor tiles (their pieces are among the things above, marked with their body) */
    {
        free(kitTiles); kitTiles = NULL; kitTileCount = 0; free(kitAnchors); kitAnchors = NULL; kitAnchorCount = 0;
        cJSON *kt = get(map, "KitTiles"), *ka = get(map, "KitAnchors"), *k;
        kitTiles = (KitTile *)calloc((size_t)cJSON_GetArraySize(kt) + 1, sizeof(KitTile));
        cJSON_ArrayForEach(k, kt) kitTiles[kitTileCount++] = (KitTile){ num(k, "BodyId", 0), num(k, "Tile", -1), num(k, "X", 0), num(k, "Y", 0), num(k, "Floor", 1), flag(k, "KitGone") };
        kitAnchors = (KitAnchor *)calloc((size_t)cJSON_GetArraySize(ka) + 1, sizeof(KitAnchor));
        cJSON_ArrayForEach(k, ka)
        {
            KitAnchor *a = &kitAnchors[kitAnchorCount++];
            a->json = k; a->instanceId = num(k, "InstanceId", 0); a->objectId = num(k, "ObjectId", -1); a->gone = flag(k, "KitGone"); /* (broken in a game since saved) */
            if (cJSON_IsNumber(get(k, "HitPointsRuntime")) && num(k, "HitPointsRuntime", -1) >= 0) { a->hp = num(k, "HitPointsRuntime", 0); a->hpSet = 1; }
        }
        int pieces = 0;
        for (int i = 0; i < thingCount; i++) { pieces += things[i].kitBody != 0; if (things[i].instanceId > kitNextBody) kitNextBody = things[i].instanceId; }
        for (int i = 0; i < kitAnchorCount; i++) if (kitAnchors[i].instanceId > kitNextBody) kitNextBody = kitAnchors[i].instanceId;
        kitNextBody += 100000; /* (a body built anew in play: a number no thing has) */
        if (kitAnchorCount) { char line[96]; snprintf(line, sizeof line, "World: %d Object Kits (%d pieces, %d floor tiles).", kitAnchorCount, pieces, kitTileCount); game_log(line); }
    }
    /* Upper floors' painted tiles: slabs one lift thick under their floor's height (BuildFloorSlabs). */
    ensure_bodies(slabsPainted + peopleMost); /* (stairs took a box a step) */
    slabStart = bodyCount;
    free(slabRow);
    slabRow = (int *)malloc(sizeof(int) * (size_t)((MAX_FLOORS - 1) * mapH + 1)); /* (no memory: every box looked at, as before) */
    for (int f = 2; f <= MAX_FLOORS; f++)
        for (int y = 0; y < mapH; y++)
        {
            if (slabRow) slabRow[(f - 2) * mapH + y] = bodyCount;
            if (floors[f])
                for (int x = 0; x < mapW; x++)
                    if (floors[f][y * mapW + x] >= 0)
                    {
                        Body *b = &bodies[bodyCount++];
                        b->left = x * unitsX; b->top = y * unitsY; b->width = unitsX; b->depth = unitsY;
                        b->z = base_lift(f) - 1; b->height = 1;
                    }
        }
    slabEnd = bodyCount;
    if (slabRow) slabRow[(MAX_FLOORS - 1) * mapH] = bodyCount;
    /* The main player (the character marked as the test player) at the Start Position; the others where they're placed. */
    cJSON *characters = get(get(project, "Characters"), "Characters"), *poses = get(project, "Poses"), *ch;
    cJSON_ArrayForEach(ch, characters)
        if (flag(ch, "IsTestPlayer")) read_actor_poses(ch, poses, &player);
    int sx = num(map, "StartX", -1), sy = num(map, "StartY", -1), sf = num(map, "StartFloor", 1);
    if (sx < 0 || sy < 0) { sx = mapW / 2; sy = mapH / 2; }
    player.px = sx * tileW + tileW / 2.0; player.py = sy * tileH + tileH / 2.0; player.facing = u8View ? DIR_SE : DIR_S; /* Ultima 8: the world's south-east - down the screen (its South slot) */
    int l, t;
    player_foot(player.px, player.py, &l, &t);
    player.lift = standing_lift(l, t, player.sizeX, player.sizeY, sf);
    hatch_spawn_points(map, characters); /* spawn points not hatched yet: their characters' chances */
    cJSON *placed = get(map, "Characters");
    npcs = (Actor *)calloc((size_t)(cJSON_GetArraySize(placed) + cJSON_GetArraySize(characters) + 1), sizeof(Actor));
    cJSON_ArrayForEach(o, placed)
    {
        if (cJSON_IsTrue(get(o, "Dead"))) continue;
        cJSON *who = NULL;
        cJSON_ArrayForEach(ch, characters) if (num(ch, "Id", -2) == num(o, "CharacterId", -1)) { who = ch; break; }
        if (!who || flag(who, "IsTestPlayer")) continue;
        /* The same character placed more than once: every copy after the first is its own instance (a prefab) - its own
           health, belongings and fights. Its runtime id: the character's + 1000000 x n, so lookups by id still find the first. */
        int copies = 0;
        for (int i = 0; i < npcCount; i++) if (npcs[i].characterId % COPY_STEP == num(who, "Id", -2)) copies++;
        if (copies && num(who, "Id", -2) < COPY_STEP)
        {
            cJSON *copy = cJSON_Duplicate(who, 1);
            cJSON_ReplaceItemInObject(copy, "Id", cJSON_CreateNumber(num(who, "Id", -2) + COPY_STEP * copies));
            cJSON_AddItemToArray(characters, copy);
            who = copy;
        }
        Actor *a = &npcs[npcCount++];
        read_actor_poses(who, poses, a);
        a->px = num(o, "X", 0) * tileW + tileW / 2.0; a->py = num(o, "Y", 0) * tileH + tileH / 2.0;
        int exact = cJSON_IsNumber(get(o, "PixelXRuntime")) && cJSON_IsNumber(get(o, "PixelYRuntime")); /* a save: exactly where it stood */
        if (exact) { a->px = get(o, "PixelXRuntime")->valuedouble; a->py = get(o, "PixelYRuntime")->valuedouble; }
        a->facing = num(o, "Facing", DIR_S) & 7;
        if (u8View) a->facing = (a->facing + 7) & 7; /* Ultima 8: picked as seen on the screen (WorldOfSlot) */
        double feetY = a->py + tileH / 2.0;
        int al = (int)floor((a->px - a->sizeX * UNIT / 2.0) / UNIT + 0.5), at = (int)floor((feetY - a->sizeY * UNIT) / UNIT + 0.5);
        a->lift = standing_lift(al, at, a->sizeX, a->sizeY, num(o, "Floor", 1));
        if (exact && cJSON_IsNumber(get(o, "LiftRuntime"))) a->lift = num(o, "LiftRuntime", a->lift); /* and as high */
        a->body = bodyCount;
        Body *b = &bodies[bodyCount++]; /* solid, like Exult's actors */
        b->table = 0;
        b->left = al; b->top = at; b->width = a->sizeX; b->depth = a->sizeY; b->z = a->lift; b->height = a->sizeZ;
    }
    /* Everyone else (never placed on this map): off it, till Place Character brings them in. */
    cJSON_ArrayForEach(ch, characters)
    {
        if (flag(ch, "IsTestPlayer")) continue;
        int placedAlready = 0;
        for (int i = 0; i < npcCount; i++) if (npcs[i].characterId == num(ch, "Id", -2)) placedAlready = 1;
        if (placedAlready) continue;
        Actor *a = &npcs[npcCount++];
        read_actor_poses(ch, poses, a);
        a->gone = 1;
        a->body = bodyCount;
        Body *b = &bodies[bodyCount++];
        memset(b, 0, sizeof *b); b->z = -100000;
    }
    gameJson = root; /* kept: the events run from it */
    world_u8_new_map(); /* Ultima 8: what is in water and lava now is noted afresh */
    world_hurled_reset(); /* nothing in the air */
    settle_all(); /* every authored thing comes to rest: stacks form in placement order */
    spawn_bed_covers();
    resume_ride(); /* Ultima 6: saved while riding - riding again (ResumeRide) */
    cameraX = cameraY = 0; camera_update(); /* from the map's corner, as the Windows engine's camera starts */
    return 1;
}

/* ---------------- Each frame ---------------- */

static int keysHeld;
static int cameraFollow, cameraHeld; static double holdX, holdY;
static void player_sit_update(double seconds);
int world_seated(int actor);
void world_stand_up(int actor);
void world_cancel_player_sit(void);
int world_keys_held(void) { return keysHeld; }
void world_keys_let_go(void) { keysHeld = 0; }
static int asleep_in_bed_look(int actor);
static Actor *actor_of(int i);
void world_walks_update(double seconds);
void world_walk_cancel(int actor);
int world_walking(int actor);

static int ask_aside(int walker, int l, int t, int dx, int dy);

/* ---------------- Ultima 8: the Avatar's movement (U8GameWindow.U8Movement, Pentagram's U8AvatarMoverProcess) ----------------
   Directions are the world's (north up-right on the screen); u8.c turns what the player presses (the screen's) into them. Walking
   off a ledge falls (drawn falling, hurt on landing); a jump goes through the air; a step (the pointer near) is one whole step
   animation; standing still a while the Avatar looks about. */

#define U8_RUN 2.0
#define U8_STEP 0.5
#define U8_UNITS_PER_LIFT 8
static double u8Speed = 1.0;        /* this frame's speed (u8.c): 2 a run, 1 a walk, 0.5 a step */
static int u8Running, u8WasMoving;
static double u8VisLift = -1, u8FallVel; /* the Avatar drawn at this lift (falling, jumping); -1: at its own */
static int u8FallFrom = -1;
typedef struct U8Jump { int on; double fromX, fromY, toX, toY, t, duration, arc; int fromLift, toLift, dodge, quiet; } U8Jump; /* dodge: a roll (no blow or shot lands); quiet: a roll or a side-step */
static U8Jump u8Jump;
typedef struct U8Step { int on, dx, dy, turnOnly; const Sprite *sprite; double elapsed, duration, distance; } U8Step;
static U8Step u8Step;
static double u8IdleTicks; static int u8Looking; static const char *u8LastLook = "Look Left";
static int u8Rand(int n) { return n > 0 ? rand() % n : 0; }
static uint32_t lastMs; /* (the last frame drawn; set below) */
static int ask_aside(int walker, int l, int t, int dx, int dy);
static void wrap_actor(Actor *a, int isPlayer);
int world_seated(int actor);
int world_walking(int actor);

void world_u8_set_speed(double factor) { u8Speed = factor; }
int world_u8_running(void) { return u8Running; }
int world_u8_jumping(void) { return u8Jump.on; }
int world_u8_stepping(void) { return u8Step.on; }
int world_u8_was_moving(void) { return u8WasMoving; }

/* The lift the Avatar is drawn at. */
static double player_drawn_lift(void) { return u8View && u8VisLift >= 0 ? u8VisLift : player.lift; }

/* The Avatar's feet on the screen (where they're drawn). */
void world_u8_player_screen(double *x, double *y)
{
    double l = player_drawn_lift(), mx = player.px - l * LIFT_SHIFT, my = player.py - l * LIFT_SHIFT;
    *x = u8_sx(mx, my) - cameraX; *y = u8_sy(mx, my) - cameraY;
}

static int facing_of(int dx, int dy)
{
    return dx == 0 && dy < 0 ? DIR_N : dx > 0 && dy < 0 ? DIR_NE : dx > 0 && dy == 0 ? DIR_E : dx > 0 && dy > 0 ? DIR_SE
         : dx == 0 && dy > 0 ? DIR_S : dx < 0 && dy > 0 ? DIR_SW : dx < 0 && dy == 0 ? DIR_W : DIR_NW;
}
static void vector_of(int facing, int *dx, int *dy)
{
    static const int X[8] = { 0, 1, 1, 1, 0, -1, -1, -1 }, Y[8] = { -1, -1, 0, 1, 1, 1, 0, -1 };
    *dx = X[facing & 7]; *dy = Y[facing & 7];
}
void world_u8_facing_vector(int *dx, int *dy) { vector_of(player.facing, dx, dy); }

/* ---- Ultima 5's whole-square steps (U6GameWindow.U6Combat.cs U5SquareFree) ---- */
void world_player_snap_center(void)
{
    int cx = (int)floor(player.px / tileW), cy = (int)floor(player.py / tileH);
    player.px = cx * tileW + tileW / 2.0; player.py = cy * tileH + tileH / 2.0;
}
int world_cliff_between(int fx, int fy, int tx, int ty) { return cliff_between(fx, fy, tx, ty); }
/* The square (tx, ty) for the player standing in its middle: 1 free, 2 a character in the way, 0 blocked. */
int world_player_square_free(int tx, int ty)
{
    double nx = tx * tileW + tileW / 2.0, ny = ty * tileH + tileH / 2.0;
    int l, t; player_foot(nx, ny, &l, &t);
    for (int i = 0; i < npcCount; i++)
        if (!npcs[i].gone && !vitals_dead(npcs[i].characterId) && (int)floor(npcs[i].px / tileW) == tx && (int)floor(npcs[i].py / tileH) == ty && !items_in_party(npcs[i].characterId)) return 2;
    if (world_creature_at(tx, ty) >= 0) return 2; /* a creature's body: in the way, as a character */
    int lift = player.levitateMs > 0 ? fly_room(l, t, player.sizeX, player.sizeY, player.lift, player.sizeZ) : try_step(l, t, player.sizeX, player.sizeY, player.lift, player.sizeZ);
    return lift >= 0 ? 1 : 0;
}
void world_player_ask_aside(int dx, int dy)
{
    int tx = (int)floor(player.px / tileW) + dx, ty = (int)floor(player.py / tileH) + dy;
    int l, t; player_foot(tx * tileW + tileW / 2.0, ty * tileH + tileH / 2.0, &l, &t);
    ask_aside(0, l, t, dx, dy);
}
/* Ultima 5's time a turn (U5TurnTime): the map's minutes (Maps tab), more on slow ground (Tile Properties). */
int world_u5_turn_minutes(void)
{
    cJSON *map = get(get(gameJson, "Project"), "Map");
    cJSON *m = get(map, "U5MinutesPerTurn");
    int minutes = cJSON_IsNumber(m) ? m->valueint : 1;
    if (minutes < 0) minutes = 0; if (minutes > 60) minutes = 60;
    int cx = (int)floor(player.px / tileW), cy = (int)floor(player.py / tileH);
    if (cx >= 0 && cy >= 0 && cx < mapW && cy < mapH)
    {
        int i = cy * mapW + cx, rules = overlay && overlay[i] >= 0 ? overlay[i] : floors[1] ? floors[1][i] : -1;
        int slow = num(tile_props(get(get(get(gameJson, "Project"), "TileProperties"), "ByTileKey"), rules), "SlowMinutes", 0);
        if (slow > 0) minutes += slow > 60 ? 60 : slow;
    }
    return minutes;
}

/* Ultima 6: a chair on square (cx, cy) at this lift's floor - the way it faces (its facing is the sitter's), else -1. */
static int chair_under(int cx, int cy, int lift)
{
    int f = floor_of(lift < 0 ? 0 : lift);
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || !t->def || t->def->type != T_CHAIR || t->x != cx || t->y != cy || floor_of(t->z) != f) continue;
        return t->facing;
    }
    return -1;
}

/* ---- Ultima 6's vehicles (U6GameWindow.Ride.cs): a ship, a skiff, a balloon, a horse - one object. Use it beside it: (with its deed, if it
   needs one) the party boards it - you stand where it stood, shown in its Boarded look for the way you face (its Moving look while you
   go), the party out of sight with you. Land goes where one can walk, Ocean over water only, Flight anywhere on the map. Use on yourself:
   off beside it (an Ocean one: onto land next to it); it stays there, facing the way it went. Its "open" state (kept in saves) is
   "boarded"; a game loaded while riding is riding again. ---- */
static cJSON *object_json_of(int objectId)
{
    cJSON *o;
    cJSON_ArrayForEach(o, get(get(get(gameJson, "Project"), "Objects"), "Objects")) if (num(o, "Id", -2) == objectId) return o;
    return NULL;
}
static Thing *thing_by_uid(int uid);
/* ---- Things on it (b1104 - U6GameWindow.ThingsOn.cs): spot i's thing now - this placed one's own (OnSpots), else its kind's
   Starts With; -1 nothing ---- */
static int spot_thing(const Thing *t, cJSON *kind, int i)
{
    cJSON *spots = get(kind, "ThingSpots"), *own = t->placed ? get(t->placed, "OnSpots") : NULL;
    if (own && cJSON_GetArraySize(own) == cJSON_GetArraySize(spots)) { cJSON *v = cJSON_GetArrayItem(own, i); return v ? v->valueint : -1; }
    return num(cJSON_GetArrayItem(spots, i), "StartsWith", -1);
}
static void set_spot_thing(Thing *t, cJSON *kind, int i, int objectId)
{
    cJSON *spots = get(kind, "ThingSpots");
    int n = cJSON_GetArraySize(spots);
    if (!t->placed) return;
    cJSON *own = get(t->placed, "OnSpots");
    if (!own || cJSON_GetArraySize(own) != n)
    {
        int now[64];
        for (int k = 0; k < n && k < 64; k++) now[k] = spot_thing(t, kind, k);
        cJSON_DeleteItemFromObject(t->placed, "OnSpots");
        own = cJSON_AddArrayToObject(t->placed, "OnSpots");
        for (int k = 0; k < n && k < 64; k++) cJSON_AddItemToArray(own, cJSON_CreateNumber(now[k]));
    }
    cJSON_ReplaceItemInArray(own, i, cJSON_CreateNumber(objectId));
}
static int spot_takes(cJSON *spot, int objectId)
{
    cJSON *acc = get(spot, "Accepts"), *a;
    if (objectId < 0) return 0;
    if (!acc || cJSON_GetArraySize(acc) == 0) return 1;
    cJSON_ArrayForEach(a, acc) if (a->valueint == objectId) return 1;
    return 0;
}
/* The top thing on a placed object (the last spot with something on it): its object's id, -1 none. */
int world_spot_top(int uid)
{
    Thing *t = thing_by_uid(uid);
    if (!t || t->category != 4) return -1;
    cJSON *kind = object_json_of(t->itemId);
    for (int i = cJSON_GetArraySize(get(kind, "ThingSpots")) - 1; i >= 0; i--) { int id = spot_thing(t, kind, i); if (id >= 0) return id; }
    return -1;
}
/* Has a thing (objectId; -1 any) on one of its spots: 1 (the It Has A Thing On It condition - b1116). */
int world_spot_has(int uid, int objectId)
{
    Thing *t = thing_by_uid(uid);
    if (!t || t->category != 4 || t->gone) return 0;
    cJSON *kind = object_json_of(t->itemId);
    for (int i = 0; i < cJSON_GetArraySize(get(kind, "ThingSpots")); i++) { int id = spot_thing(t, kind, i); if (id >= 0 && (objectId < 0 || id == objectId)) return 1; }
    return 0;
}
/* Any placed holder on this map with such a thing on it: 1. */
int world_spot_any(int objectId)
{
    for (int i = 0; i < thingCount; i++) if (!things[i].gone && world_spot_has(things[i].uid, objectId)) return 1;
    return 0;
}
/* Some placed holder on this map has a free spot that would take it: 1 (U6GameWindow.ThingsOn.cs SomeSpotTakes - b1122). */
int world_spot_free_for(int objectId)
{
    for (int i = 0; i < thingCount; i++)
    {
        Thing *t = &things[i];
        if (t->gone || t->category != 4) continue;
        cJSON *kind = object_json_of(t->itemId), *spots = get(kind, "ThingSpots");
        for (int k = 0; k < cJSON_GetArraySize(spots); k++)
            if (spot_thing(t, kind, k) < 0 && spot_takes(cJSON_GetArrayItem(spots, k), objectId)) return 1;
    }
    return 0;
}
/* Get: the top thing off (its id, -1 none). */
int world_spot_take(int uid)
{
    Thing *t = thing_by_uid(uid);
    if (!t || t->category != 4) return -1;
    cJSON *kind = object_json_of(t->itemId);
    for (int i = cJSON_GetArraySize(get(kind, "ThingSpots")) - 1; i >= 0; i--)
    {
        int id = spot_thing(t, kind, i);
        if (id >= 0) { set_spot_thing(t, kind, i, -1); return id; }
    }
    return -1;
}
/* A thing put on it: the first free spot that takes it. 1: put on. */
int world_spot_put(int uid, int objectId)
{
    Thing *t = thing_by_uid(uid);
    if (!t || t->category != 4) return 0;
    cJSON *kind = object_json_of(t->itemId), *spots = get(kind, "ThingSpots");
    for (int i = 0; i < cJSON_GetArraySize(spots); i++)
        if (spot_thing(t, kind, i) < 0 && spot_takes(cJSON_GetArrayItem(spots, i), objectId)) { set_spot_thing(t, kind, i, objectId); return 1; }
    return 0;
}
static cJSON *ride_of(void)
{
    Thing *t = rideUid ? thing_by_uid(rideUid) : NULL;
    return t && t->def ? get(object_json_of(t->def->id), "Ride") : NULL;
}
static int ride_index(int facing) { return facing == DIR_N || facing == DIR_NE || facing == DIR_NW ? 1 : facing == DIR_E ? 2 : facing == DIR_W ? 3 : 0; } /* RideSettings.Index */
static const Sprite *link_sprite(cJSON *link) { const char *n = str(link, "SpriteName"); return n[0] ? sprite_find(str(link, "SpriteGroup"), n) : NULL; }
static const Sprite *ride_sprite(int moving)
{
    cJSON *r = ride_of();
    if (!r) return NULL;
    int k = ride_index(player.facing);
    const Sprite *s = moving ? link_sprite(cJSON_GetArrayItem(get(r, "Moving"), k)) : NULL;
    if (!s) s = link_sprite(cJSON_GetArrayItem(get(r, "Mounted"), k));
    if (!s) s = link_sprite(cJSON_GetArrayItem(get(r, "Idle"), k));
    if (!s) { Thing *t = thing_by_uid(rideUid); s = t && t->def ? t->def->own : NULL; }
    return s;
}
static int is_water_cell(int x, int y) { return x >= 0 && y >= 0 && x < mapW && y < mapH && water[y * mapW + x]; }
static int ride_allows(int x, int y)
{
    cJSON *r = ride_of();
    if (!r) return -1;
    int kind = num(r, "Kind", 0); /* MovementKind: 0 Land, 1 Sea, 2 Air */
    if (kind == 2) return x >= 0 && y >= 0 && x < mapW && y < mapH;
    if (kind != 1) return -1;
    if (!is_water_cell(x, y)) return 0;
    for (int i = 0; i < npcCount; i++)
        if (!npcs[i].gone && !items_in_party(npcs[i].characterId) && !vitals_dead(npcs[i].characterId) && (int)floor(npcs[i].px / tileW) == x && (int)floor(npcs[i].py / tileH) == y) return 0;
    return 1;
}
int world_riding(void) { return rideUid != 0; }
static void start_ride(Thing *t)
{
    rideUid = t->uid;
    t->open = 1;
    if (t->body >= 0) bodies[t->body].z = -100000; /* you are it: not in your way */
}
/* Use on a vehicle (beside it): aboard. 1 if it was one. */
int world_u6_board(int uid)
{
    Thing *t = thing_by_uid(uid);
    if (!t || !t->def || t->def->type != T_VEHICLE || !is_u6()) return 0;
    if (rideUid) return 1;
    if (events_object_event(uid, 2, -1)) return 1; /* its own By Use event */
    cJSON *r = get(object_json_of(t->def->id), "Ride");
    int deed = num(r, "DeedObjectId", -1);
    if (deed >= 0 && !items_party_has(4, deed)) { u6_say(str(r, "NeedDeedText")[0] ? str(r, "NeedDeedText") : "Thou dost not have the deed."); return 1; }
    sound_play(num(r, "BoardSoundResourceId", -1));
    world_teleport(0, t->x, t->y);
    player.facing = t->facing;
    start_ride(t);
    return 1;
}
/* Use on yourself while riding: off, beside it. 1 if riding. */
int world_u6_leave(void)
{
    Thing *t = rideUid ? thing_by_uid(rideUid) : NULL;
    if (!t) { rideUid = 0; return 0; }
    cJSON *r = get(object_json_of(t->def ? t->def->id : -1), "Ride");
    int px = (int)floor(player.px / tileW), py = (int)floor(player.py / tileH), ox = -1, oy = -1;
    static const int D[8][2] = { {0,1}, {1,0}, {-1,0}, {0,-1}, {1,1}, {-1,1}, {1,-1}, {-1,-1} };
    for (int k = 0; k < 8 && ox < 0; k++)
    {
        int x = px + D[k][0], y = py + D[k][1];
        if (x < 0 || y < 0 || x >= mapW || y >= mapH || is_water_cell(x, y)) continue;
        int l = x * unitsX + (unitsX - player.sizeX) / 2, tp = (y + 1) * unitsY - player.sizeY;
        if (try_step(l, tp, player.sizeX, player.sizeY, player.lift, player.sizeZ) < 0) continue;
        ox = x; oy = y;
    }
    if (ox < 0) { u6_say(num(r, "Kind", 0) == 1 ? "No land nearby." : u6_word("NotPossible")); return 1; }
    /* it stays where you got off, facing the way it went */
    t->open = 0;
    world_thing_move(t->uid, px, py, floor_of(player.lift));
    t->facing = player.facing == DIR_N || player.facing == DIR_E || player.facing == DIR_W ? player.facing : DIR_S;
    rideUid = 0;
    sound_play(num(r, "LeaveSoundResourceId", -1));
    world_teleport(0, ox, oy);
    for (int i = 0; i < npcCount; i++) if (!npcs[i].gone && items_in_party(npcs[i].characterId)) world_teleport(i + 1, ox, oy);
    return 1;
}
/* After a map is built (a loaded game): a boarded vehicle - riding again, it brought to where you are. */
static void resume_ride(void)
{
    rideUid = 0;
    if (!is_u6()) return;
    for (int i = 0; i < thingCount; i++)
        if (!things[i].gone && things[i].def && things[i].def->type == T_VEHICLE && things[i].open)
        {
            things[i].x = (int)floor(player.px / tileW); things[i].y = (int)floor(player.py / tileH);
            start_ride(&things[i]);
            break;
        }
}

/* A pose the Avatar has art for, facing the way it faces (WithArt); -1: none. */
static int pose_index(const Actor *a, const char *name)
{
    for (int i = 0; i < a->poseCount; i++)
        if (!strcmp(a->poses[i].name, name)) { const Sprite *s = a->poses[i].dirs[slot_of(a->facing)]; return s && s->frameCount ? i : -1; }
    return -1;
}
/* ApplyPoseSprite: the pose (-1: walking or idle), from its first frame when it changes. */
static void show_pose(Actor *a, int index, int walking)
{
    if (a->shownPose != index) { a->shownPose = index; a->poseSince = lastMs; }
    a->walkingNow = walking;
}
static int with_art(const Actor *a, const char *name) { return name ? pose_index(a, name) : -1; }

/* U8RestPose: standing still - in combat the combat stance, else Idle. */
static void u8_rest_pose(void) { show_pose(&player, combat_mode() ? with_art(&player, "Combat Stand") : -1, 0); }

/* U8MovePose: walking, running, a step; in combat advancing or backing away. */
static void u8_move_pose(int retreating)
{
    int p = -1;
    if (u8Step.on) p = with_art(&player, "Step");
    else if (combat_mode() && u8Speed < U8_RUN) p = with_art(&player, retreating ? "Retreat" : "Advance");
    else if (u8Speed >= U8_RUN) p = with_art(&player, "Run");
    else if (u8Speed <= U8_STEP) p = with_art(&player, "Step");
    show_pose(&player, p, p < 0);
}

/* LandU8: from a height - 80 or more of Ultima 8's units hurts, (height - 72) / 4; 104 or more kills; the Land pose. */
static void u8_land(int fromLift)
{
    int height = (fromLift - player.lift) * U8_UNITS_PER_LIFT, id = player.characterId;
    if (height >= 80)
    {
        int damage = height < 104 ? (height - 72) / 4 : 100000;
        if (damage < 1) damage = 1;
        damage = vitals_after_response(id, damage, 12); /* its own rule for falling (Character Editor > Health) */
        vitals_hit_type(12);
        vitals_damage(id, damage, "a fall");
        vitals_hit_type(0);
        if (u8_knocked_down_by_fall(damage)) return; /* down, stunned (u8.c: U8Reactions) */
    }
    if (!vitals_dead(id) && !vitals_unconscious(id)) show_pose(&player, with_art(&player, "Land"), 0);
}

/* UpdatePlayerFallAnimation + UpdateFallU8: drawn falling down to where it stands; landed, the fall hurts. */
static void u8_fall_update(double seconds)
{
    if (u8_holding_ledge() || u8Jump.on) return; /* hanging: the fall waits */
    if (u8VisLift >= 0 && u8VisLift > player.lift)
    {
        u8FallVel = fmin(18.0, u8FallVel + 24.0 * seconds);
        u8VisLift = fmax(player.lift, u8VisLift - u8FallVel * seconds);
    }
    if (u8VisLift <= player.lift) { u8VisLift = -1; u8FallVel = 0; }
    if (u8FallFrom >= 0 && u8VisLift < 0)
    {
        int from = u8FallFrom;
        u8FallFrom = -1;
        u8_note_drop_landed();
        u8_land(from);
    }
}

/* StepPlayerContinuous for Ultima 8: eight ways, a diagonal as fast as a straight line, off a ledge is a fall. 1: it moved. */
static int u8_walk(int dx, int dy, double seconds)
{
    int newFacing = facing_of(dx, dy);
    int retreating = combat_mode() && u8Speed < U8_RUN && newFacing == ((player.facing + 4) & 7); /* backs away facing the foe */
    if (newFacing != player.facing && !retreating) { player.facing = newFacing; u8_rest_pose(); }
    u8_move_pose(retreating);
    double distance = TILES_PER_SECOND * u8Speed * tileW * seconds * (dx && dy ? sqrt(0.5) : 1.0);
    int pieces = (int)ceil(distance / (UNIT / 2.0)), moved = 0;
    if (pieces < 1) pieces = 1;
    double piece = distance / pieces;
    for (int k = 0; k < pieces; k++)
    {
        double nx = player.px + dx * piece, ny = player.py + dy * piece;
        int l0, t0, l1, t1;
        player_foot(player.px, player.py, &l0, &t0);
        player_foot(nx, ny, &l1, &t1);
        if (l1 == l0 && t1 == t0) { player.px = nx; player.py = ny; moved = 1; continue; }
        if (!u8_liquid_step_ok(l1, t1, player.sizeX, player.sizeY)) break; /* deep water or lava (u8.c: U8Liquids) */
        stepMaxDrop = player.levitateMs > 0 ? 1 : 1 << 20;
        u8LiquidOk = 1;
        int lift = player.levitateMs > 0 ? fly_room(l1, t1, player.sizeX, player.sizeY, player.lift, player.sizeZ) : try_step(l1, t1, player.sizeX, player.sizeY, player.lift, player.sizeZ);
        stepMaxDrop = 1;
        u8LiquidOk = 0;
        if (lift < 0) { ask_aside(0, l1, t1, dx, dy); break; }
        int from = player.lift;
        player.px = nx; player.py = ny; player.lift = lift; moved = 1;
        wrap_actor(&player, 1);
        if (from - lift > 1) /* off a ledge: drawn falling, hurt on landing */
        {
            if (u8FallFrom < from) u8FallFrom = from;
            if (u8VisLift < from) u8VisLift = from;
        }
    }
    return moved;
}

/* StartU8Step: one whole step animation, a short step (a quarter tile); a step another way turns first. */
static void u8_start_step(int dx, int dy)
{
    int facing = facing_of(dx, dy);
    memset(&u8Step, 0, sizeof u8Step);
    if (facing != player.facing)
    {
        player.facing = facing;
        u8_rest_pose();
        u8Step.on = 1; u8Step.dx = dx; u8Step.dy = dy; u8Step.turnOnly = 1; u8Step.duration = 180;
        return;
    }
    if (u8_balancing_at_edge(dx, dy)) return; /* the step ends off the land (u8.c: U8Reactions) */
    int p = with_art(&player, "Step");
    const Sprite *s = p >= 0 ? player.poses[p].dirs[slot_of(player.facing)] : player.walking[slot_of(player.facing)];
    double duration = s && s->frameCount ? s->totalMs : 600;
    u8Step.on = 1; u8Step.dx = dx; u8Step.dy = dy; u8Step.sprite = s;
    u8Step.duration = duration > 150 ? duration : 150;
    u8Step.distance = 32.0 * tileW / 128.0;
    player.shownPose = -2; /* from its first frame */
    u8_move_pose(0);
}

/* A frame of a step that doesn't move (Sprite Editor's Holds Still; none marked: the first). */
static int step_still(const Sprite *s, int frames, int anyTicked, int i) { return frames > 1 && (anyTicked ? s->frames[i].holdsStill : i == 0); }

/* ContinueU8Step: on (its distance over the frames that move), or done - then the pointer is read again. */
static void u8_continue_step(double seconds)
{
    U8Step *st = &u8Step;
    st->elapsed += seconds * 1000;
    if (!st->turnOnly)
    {
        const Sprite *s = st->sprite;
        int frames = s ? s->frameCount : 0, anyTicked = 0, moving = 0;
        for (int i = 0; i < frames; i++) if (s->frames[i].holdsStill) anyTicked = 1;
        for (int i = 0; i < frames; i++) if (!step_still(s, frames, anyTicked, i)) moving++;
        if (frames == 0) moving = 1;
        int shown = frames ? sprite_frame_at(s, lastMs - player.poseSince) : 0;
        if (shown < 0 || shown >= frames) shown = 0;
        if (moving > 0 && !(frames > 0 && step_still(s, frames, anyTicked, shown)))
        {
            double movingMs = frames == 0 ? st->duration : st->duration * moving / frames;
            double pace = st->distance / (movingMs / 1000.0) / (TILES_PER_SECOND * tileW);
            u8Speed = pace < U8_STEP ? pace : U8_STEP;
            u8_walk(st->dx, st->dy, seconds);
        }
    }
    if (st->elapsed >= st->duration) st->on = 0;
}

/* TryStartU8Jump: toward (dx, dy) (world; 0, 0: the way it faces), or up - onto a ledge in front 2 to 9 lifts higher, else a hop on the spot. */
void world_u8_jump(int dx, int dy, int up)
{
    if (!u8View || u8Jump.on || world_seated(0) || vitals_dead(player.characterId) || vitals_unconscious(player.characterId) || u8_stunned()) return;
    if (u8_hanging()) { u8_climb_from_hang(); return; }
    if (player.levitateMs > 0) /* walking in the air: its own jump on the spot */
    {
        int p = with_art(&player, "Airwalk Jump");
        if (p >= 0) show_pose(&player, p, 0);
        return;
    }
    if (dx == 0 && dy == 0) vector_of(player.facing, &dx, &dy);
    player.facing = facing_of(dx, dy);
    double len = sqrt((double)(dx * dx + dy * dy));
    int l, t, p;
    memset(&u8Jump, 0, sizeof u8Jump);
    u8Jump.fromX = player.px; u8Jump.fromY = player.py; u8Jump.fromLift = player.lift;
    if (up)
    {
        double x = player.px + dx / len * tileW, y = player.py + dy / len * tileH;
        player_foot(x, y, &l, &t);
        int top = standing_lift(l, t, player.sizeX, player.sizeY, floor_of(player.lift)), rise = top - player.lift;
        if (rise >= 2 && rise <= 9 && fly_room(l, t, player.sizeX, player.sizeY, top, player.sizeZ) >= 0)
        {
            u8_build_up_from_climb(rise); /* climbing gives Strength and Dexterity (u8.c) */
            u8Jump.on = 1; u8Jump.toX = x; u8Jump.toY = y; u8Jump.duration = 0.5 + rise * 0.05; u8Jump.toLift = top; u8Jump.arc = 1;
            p = with_art(&player, "Climb"); if (p < 0) p = with_art(&player, "Climb Up"); if (p < 0) p = with_art(&player, "Jump Up");
            show_pose(&player, p, p < 0);
            return;
        }
        u8Jump.on = 1; u8Jump.toX = player.px; u8Jump.toY = player.py; u8Jump.duration = 0.45; u8Jump.toLift = player.lift; u8Jump.arc = 2;
        p = with_art(&player, "Jump Up"); if (p < 0) p = with_art(&player, "Jump");
        show_pose(&player, p, 0);
        return;
    }
    int running = u8Running;
    double cells = running ? 3 : 2, arc = running ? 3 : 2;
    double toX = player.px + dx / len * cells * tileW, toY = player.py + dy / len * cells * tileH, lastX = player.px, lastY = player.py;
    for (int i = 1; i <= 12; i++) /* through the air: as far as there's room at the jump's height */
    {
        double s = i / 12.0, x = player.px + (toX - player.px) * s, y = player.py + (toY - player.py) * s;
        if (x < 0 || y < 0 || x >= mapW * tileW || y >= mapH * tileH) break;
        int liftHere = player.lift + (int)floor(arc * 4 * s * (1 - s) + 0.5);
        player_foot(x, y, &l, &t);
        if (fly_room(l, t, player.sizeX, player.sizeY, liftHere, player.sizeZ) < 0) break;
        lastX = x; lastY = y;
    }
    player_foot(lastX, lastY, &l, &t);
    int landLift = standing_lift(l, t, player.sizeX, player.sizeY, floor_of(player.lift));
    if (landLift > player.lift + 2) landLift = player.lift; /* can't land up there */
    u8Jump.on = 1; u8Jump.toX = lastX; u8Jump.toY = lastY; u8Jump.duration = running ? 0.75 : 0.6; u8Jump.toLift = landLift; u8Jump.arc = arc;
    p = with_art(&player, running ? "Running Jump" : "Jump"); if (p < 0) p = with_art(&player, "Jump");
    show_pose(&player, p, p < 0);
}

/* UpdateU8Jump: in the air this frame; 1 while it lasts (nothing else moves the Avatar). */
static int u8_jump_update(double seconds)
{
    u8_tick_stun(seconds);
    if (!u8Jump.on) return 0;
    U8Jump *j = &u8Jump;
    j->t = fmin(j->duration, j->t + seconds);
    double s = j->t / j->duration;
    player.px = j->fromX + (j->toX - j->fromX) * s; player.py = j->fromY + (j->toY - j->fromY) * s;
    u8VisLift = floor(j->fromLift + (j->toLift - j->fromLift) * s + j->arc * 4 * s * (1 - s) + 0.5); /* drawn up in the air; it stands at its old lift till it lands */
    if (j->t < j->duration) return 1;
    j->on = 0;
    int fellFrom = j->fromLift;
    player.lift = j->toLift;
    u8VisLift = -1;
    if (!j->quiet) u8_note_leap(j->fromX, j->fromY, j->fromLift, j->toX, j->toY, j->toLift); /* the party climbs after (U8Party) */
    if (fellFrom > player.lift + (j->quiet ? 1 : 0)) u8_land(fellFrom);
    else if (j->quiet) u8_rest_pose();
    else show_pose(&player, with_art(&player, "Land"), 0);
    return 1;
}

/* UpdateU8Idle: standing still a while, the Avatar looks left or right now and then (only with art: Look Left / Look Right). */
static void u8_idle_update(double seconds, int idle)
{
    if (!idle || combat_mode() || world_seated(0) || vitals_dead(player.characterId) || vitals_unconscious(player.characterId) || u8Jump.on)
    {
        u8IdleTicks = 0;
        if (u8Looking) { u8Looking = 0; if (idle) show_pose(&player, -1, 0); }
        return;
    }
    double before = u8IdleTicks;
    u8IdleTicks += seconds * 30;
    for (int tick = (int)before + 1; tick <= (int)u8IdleTicks; tick++)
    {
        if (u8Looking)
        {
            if (u8Rand(1500) + 30 >= tick) continue;
            u8Looking = 0;
            show_pose(&player, -1, 0);
        }
        else
        {
            if (u8Rand(3000) + 150 >= tick) continue;
            const char *look = u8Rand(4) == 0 ? u8LastLook : !strcmp(u8LastLook, "Look Left") ? "Look Right" : "Look Left";
            int p = pose_index(&player, look);
            if (p < 0) { u8IdleTicks = 1; return; } /* no art for it: just standing */
            u8LastLook = look;
            u8Looking = 1;
            show_pose(&player, p, 0);
        }
        u8IdleTicks = 1;
        return;
    }
}


/* ---------------- Ultima 8: the Avatar's reactions that move it (U8GameWindow.U8Reactions) ----------------
   Knocked down by a fall; hanging from a ledge (AvatarGravityProcess); keeping balance at an edge (U8AvatarMoverProcess::step). */

static double u8StunMs;
static int u8Hang, u8HangTop, u8Balanced; static double u8HangToX, u8HangToY;

static int pose_ms(const Actor *a, int index) { const Sprite *s = index >= 0 ? a->poses[index].dirs[slot_of(a->facing)] : NULL; return s && s->totalMs > 0 ? s->totalMs : 500; }

int u8_stunned(void) { return u8StunMs > 0; }

void u8_tick_stun(double seconds)
{
    if (u8StunMs <= 0) return;
    u8StunMs -= seconds * 1000;
    if (u8StunMs > 0 || vitals_dead(player.characterId) || vitals_unconscious(player.characterId)) return;
    u8_rest_pose();
}

/* KnockedDownByFall: a fall doing 6 or more - down, stunned while Fall Backwards plays. 1: knocked down. */
int u8_knocked_down_by_fall(int damage)
{
    int p = pose_index(&player, "Fall Backwards");
    if (damage < 6 || vitals_dead(player.characterId) || vitals_unconscious(player.characterId) || p < 0) return 0;
    player.shownPose = -2; show_pose(&player, p, 0); /* from its first frame */
    u8StunMs = pose_ms(&player, p) > 300 ? pose_ms(&player, p) : 300;
    u8_drop_arrows(); /* the keys held must be pressed again */
    return 1;
}

/* HoldingALedge: falling with a way held and a ledge in front within the climb's reach (5 lifts) - the fall stops; they hang. */
int u8_holding_ledge(void)
{
    int holding = u8FallFrom >= 0 && !vitals_dead(player.characterId) && !vitals_unconscious(player.characterId) && u8_direction_held();
    if (!holding) { u8Hang = 0; return 0; }
    if (u8Hang) return 1;
    int dx, dy, l, t;
    vector_of(player.facing, &dx, &dy);
    double len = sqrt((double)(dx * dx + dy * dy)), x = player.px + dx / len * tileW, y = player.py + dy / len * tileH;
    int p = pose_index(&player, "Hang");
    if (x < 0 || y < 0 || x >= mapW * tileW || y >= mapH * tileH || p < 0) return 0;
    player_foot(x, y, &l, &t);
    int top = standing_lift(l, t, player.sizeX, player.sizeY, floor_of(player.lift));
    double rise = top - player_drawn_lift();
    if (top <= player.lift || rise <= 0 || rise > 5 || fly_room(l, t, player.sizeX, player.sizeY, top, player.sizeZ) < 0) return 0;
    u8Hang = 1; u8HangToX = x; u8HangToY = y; u8HangTop = top;
    show_pose(&player, p, 0);
    u8FallVel = 0;
    return 1;
}

int u8_hanging(void) { return u8Hang; }

/* ClimbFromHang: the jump key while hanging - up onto the ledge. */
void u8_climb_from_hang(void)
{
    int from = (int)floor(player_drawn_lift() + 0.5);
    u8Hang = 0; u8FallFrom = -1;
    u8_build_up_from_climb(u8HangTop - from);
    memset(&u8Jump, 0, sizeof u8Jump);
    u8Jump.on = 1; u8Jump.fromX = player.px; u8Jump.fromY = player.py; u8Jump.toX = u8HangToX; u8Jump.toY = u8HangToY;
    u8Jump.duration = 0.5; u8Jump.fromLift = from; u8Jump.toLift = u8HangTop; u8Jump.arc = 1;
    int p = pose_index(&player, "Climb Up"); if (p < 0) p = pose_index(&player, "Climb");
    show_pose(&player, p, 0);
}

/* BalancingAtEdge: the step ends off the land - Keep Balance instead, once; the step after that goes over. 1: balancing. */
int u8_balancing_at_edge(int dx, int dy)
{
    if (u8Balanced) { u8Balanced = 0; return 0; }
    double len = sqrt((double)(dx * dx + dy * dy)), reach = 32.0 * tileW / 128.0, x = player.px + dx / len * reach, y = player.py + dy / len * reach;
    if (x < 0 || y < 0 || x >= mapW * tileW || y >= mapH * tileH) return 0;
    int l, t, p = pose_index(&player, "Keep Balance");
    player_foot(x, y, &l, &t);
    if (player.lift - standing_lift(l, t, player.sizeX, player.sizeY, floor_of(player.lift)) <= 1 || p < 0) return 0;
    u8Balanced = 1;
    player.shownPose = -2; show_pose(&player, p, 0);
    memset(&u8Step, 0, sizeof u8Step);
    u8Step.on = 1; u8Step.dx = dx; u8Step.dy = dy; u8Step.turnOnly = 1;
    u8Step.duration = pose_ms(&player, p) > 150 ? pose_ms(&player, p) : 150;
    return 1;
}

/* A pose's length for this character as it faces now (Stumble Backwards...). */
int world_pose_ms(int actor, const char *pose) { const Actor *a = actor_of(actor); return a ? pose_ms(a, pose_index(a, pose)) : 500; }
/* The Avatar's frame (U8GameWindow's game loop order): the fall, a jump, kneeling, a step under way, walking; stopped, the rest pose. */
static void u8_party_update(double seconds);
static void u8_player_update(int dx, int dy, double seconds)
{
    u8_fall_update(seconds);
    u8_party_update(seconds); /* the party climbing after (U8Party) */
    int moving = 0, down = vitals_dead(player.characterId) || vitals_unconscious(player.characterId);
    if (u8_jump_update(seconds)) moving = 0;
    else if (u8_kneeling() && !down) { if (dx || dy) u8_kneel(0); }
    else if (u8Step.on && !down) { u8_continue_step(seconds); moving = 1; }
    else if (!down && (dx || dy) && !world_walking(0))
    {
        if (u8Speed <= U8_STEP) u8_start_step(dx, dy);
        else u8_walk(dx, dy, seconds);
        moving = 1;
    }
    if (!moving && u8WasMoving && !u8Jump.on) u8_rest_pose(); /* genuinely stopped now */
    else if (!moving && !u8Jump.on) player.walkingNow = 0;
    u8WasMoving = moving;
    u8Running = moving && u8Speed >= U8_RUN;
    u8_idle_update(seconds, !moving && !world_walking(0) && !dialog_showing() && !u8_kneeling());
}

/* Ultima 6 walks a whole square a step, as the Apple IIgs (main.s TryMove; U6GameWindow.U6Steps.cs, b862): the square ahead asked first,
   the avatar in the middle of its own; free - the step goes on to its middle even if the key is let go; taken - it only turns. */
static double u6StepLeft; static int u6StepDx, u6StepDy;
static int u6_whole_squares(void) { return is_u6() && !is_u5() && !u8View; }
static void kit_build_loose(void);
void world_update(int dx, int dy, double seconds)
{
    kit_build_loose(); /* an Object Kit put down: its body built round it again */
    double wasX = player.px, wasY = player.py;
    int wholeStep = 0;
    if (u6_whole_squares() && !world_walking(0) && seconds > 0)
    {
        if (u6StepLeft <= 0 && (dx || dy))
        {
            world_player_snap_center();
            int cx = (int)floor(player.px / tileW), cy = (int)floor(player.py / tileH), tx = cx + dx, ty = cy + dy;
            int free = tx < 0 || ty < 0 || tx >= mapW || ty >= mapH || rideUid || player.levitateMs > 0 ? 1 : world_player_square_free(tx, ty);
            if (free != 1)
            {
                player.facing = dx < 0 ? DIR_W : dx > 0 ? DIR_E : dy < 0 ? DIR_N : DIR_S; /* it only turns */
                player.walkingNow = 0;
                if (free == 2) world_player_ask_aside(dx, dy);
                dx = dy = 0;
            }
            else { u6StepDx = dx; u6StepDy = dy; u6StepLeft = dx ? tileW : tileH; }
        }
        if (u6StepLeft > 0) { dx = u6StepDx; dy = u6StepDy; wholeStep = 1; }
    }
    if (seconds > 0) keysHeld = dx || dy;
    if (dx || dy) { if (world_seated(0)) world_stand_up(0); world_cancel_player_sit(); } /* moving gets up again */
    player_sit_update(seconds);
    if (seconds > 0 && !u8View) doors_update(seconds * 1000); /* (Ultima 8: no moving or self-opening doors - its engine is the Ultima 7 one from before them) */
    if (dx || dy) world_walk_cancel(0); /* a direction key takes over from a walk an event began */
    if (u8View && !world_walking(0)) u8_player_update(dx, dy, seconds); /* Ultima 8: its own movement */
    else if (world_walking(0)) { /* walked by the event (world_walks_update) */ }
    else if (dx == 0 && dy == 0) { player.walkingNow = 0; }
    else
    {
        player.facing = dx < 0 ? DIR_W : dx > 0 ? DIR_E : dy < 0 ? DIR_N : DIR_S;
        player.walkingNow = 1;
        player.shownPose = -1; /* walking on: the pose an event gave is over */
        double distance = TILES_PER_SECOND * tileW * seconds;
        { int pcx = (int)floor(player.px / tileW), pcy = (int)floor(player.py / tileH); /* slow ground (Tile Properties, T5): half speed */
          if (slowGround && pcx >= 0 && pcy >= 0 && pcx < mapW && pcy < mapH && slowGround[pcy * mapW + pcx]) distance /= 2; }
        /* As the Windows engine at its 60 frames a second: never more than half a unit at a time, each piece's footprint tried in
           turn. A slow frame (the PS2's 20-odd, a hitch) moved the whole way at once could cross two units - a stair's two lifts,
           refused as a drop or a climb too high, over and over: stuck halfway up or down the stairs. */
        int pieces = (int)ceil(distance / (UNIT / 2.0));
        if (pieces < 1) pieces = 1;
        double piece = distance / pieces;
        for (int k = 0; k < pieces; k++)
        {
            double nx = player.px + dx * piece, ny = player.py + dy * piece;
            int l0, t0, l1, t1;
            player_foot(player.px, player.py, &l0, &t0);
            player_foot(nx, ny, &l1, &t1);
            if (l1 == l0 && t1 == t0) { player.px = nx; player.py = ny; continue; }
            cliffFromX = (int)floor(player.px / tileW); cliffFromY = (int)floor(player.py / tileH); cliffPlayer = 1; /* a cliff's edge stops the step */
            int allows = ride_allows((int)floor(nx / tileW), (int)floor(ny / tileH)); /* riding (RideAllows): -1 walking's rules, 0 no, 1 yes */
            int lift = allows == 0 ? -1 : allows == 1 ? player.lift
                     : player.levitateMs > 0 ? fly_room(l1, t1, player.sizeX, player.sizeY, player.lift, player.sizeZ) /* floating: room at this height */
                                             : try_step(l1, t1, player.sizeX, player.sizeY, player.lift, player.sizeZ);
            cliffFromX = -1;
            if (lift >= 0) { player.px = nx; player.py = ny; player.lift = lift; wrap_actor(&player, 1); }
            else { if (step_debug()) fprintf(stderr, "PLAYER step refused: foot %d,%d -> %d,%d lift %d\n", l0, t0, l1, t1, player.lift); ask_aside(0, l1, t1, dx, dy); break; } /* Actor::is_really_blocked: a character in the way is asked to move aside */
        }
    }
    if (wholeStep)
    {
        double moved = fmax(fabs(player.px - wasX), fabs(player.py - wasY));
        if (moved <= 0.0001 || moved > tileW + tileH) u6StepLeft = 0; /* stopped on the way, or put elsewhere by an event */
        else if ((u6StepLeft -= moved) <= 0.01) { u6StepLeft = 0; world_player_snap_center(); }
    }
    world_walks_update(seconds);
    camera_update();
}

/* The camera (GameTestWindow.UpdateCamera): a dead zone round the middle, following where the player (or whoever it follows) is
   drawn (up and left by its lift); kept inside the map. It is never centred: a new game's starts at the map's corner. */
/* Ultima 6 (u6.c): the world is seen through the HUD's Game View - (viewX, viewY) on the screen, viewW x viewH - with the avatar
   always in its middle (U6GameWindow: no dead zone) and the view kept inside the map. The world is drawn where the view is, so
   the screen's pixels are the world's everywhere (clicks need no changing); the HUD's frame covers the rest. */
static int u6View, viewX, viewY, viewW = BASE_W, viewH = BASE_H;
static int viewClip; /* while the world is drawn for Ultima 6: blits only inside the Game View (blit_box) */
static void camera_update(void);
void world_set_view(int x, int y, int w, int h) { u6View = 1; viewX = x; viewY = y; viewW = w; viewH = h; camera_update(); } /* (the camera on the avatar in the new view - Ultima 5 waits for its first turn, frozen) */
/* The window open: the view the whole screen (Fill the screen may have widened it) - Ultima 6's Game View stays as its HUD has it. */
void world_screen_opened(void) { if (!u6View) { viewW = SCREEN_W; viewH = SCREEN_H; } }

static void camera_update(void)
{
    const Actor *followed = cameraFollow > 0 ? actor_of(cameraFollow) : NULL;
    if (!followed) followed = &player;
    double flift = followed == &player ? player_drawn_lift() : followed->lift; /* where they're drawn (a fall, a jump) */
    double fx = followed->px - flift * LIFT_SHIFT, fy = followed->py - flift * LIFT_SHIFT;
    if (u6View)
    {
        double vx = cameraHeld ? holdX - viewW / 2.0 : fx - viewW / 2.0, vy = cameraHeld ? holdY - viewH / 2.0 : fy - viewH / 2.0;
        double worldW = mapW * tileW, worldH = mapH * tileH;
        if (is_u6() && !u8View) /* Ultima 6: the view's squares line up with its frame, the avatar always in the same one (half of them to its left
                                   and above) - no stopping at the map's edge, black beyond it; as the Apple IIgs (main.s ViewCorner, b862) */
        {
            int across = viewW / tileW, down = viewH / tileH;
            double mx = cameraHeld ? holdX : fx, my = cameraHeld ? holdY : fy;
            cameraX = mx - tileW / 2.0 - (across / 2) * tileW - viewX; cameraY = my - tileH / 2.0 - (down / 2) * tileH - viewY;
            return;
        }
        if (!(wraps && worldW > viewW)) vx = worldW <= viewW ? (worldW - viewW) / 2 : fmin(fmax(vx, 0), worldW - viewW);
        if (!(wraps && worldH > viewH)) vy = worldH <= viewH ? (worldH - viewH) / 2 : fmin(fmax(vy, 0), worldH - viewH);
        cameraX = vx - viewX; cameraY = vy - viewY;
        return;
    }
    if (u8View)
    {
        /* Ultima 8 (U8GameWindow.UpdateCamera): the camera is on the screen - where they're drawn, the dead zone, kept inside
           the screen the whole map covers (W + H wide, half that tall) */
        double sx = u8_sx(fx, fy) - cameraX, sy = u8_sy(fx, fy) - cameraY;
        if (sx < SCREEN_W / 2.0 - DEAD_HALF_W) cameraX -= SCREEN_W / 2.0 - DEAD_HALF_W - sx;
        else if (sx > SCREEN_W / 2.0 + DEAD_HALF_W) cameraX += sx - (SCREEN_W / 2.0 + DEAD_HALF_W);
        if (sy < SCREEN_H / 2.0 - DEAD_HALF_H) cameraY -= SCREEN_H / 2.0 - DEAD_HALF_H - sy;
        else if (sy > SCREEN_H / 2.0 + DEAD_HALF_H) cameraY += sy - (SCREEN_H / 2.0 + DEAD_HALF_H);
        if (cameraHeld) { cameraX = holdX - SCREEN_W / 2.0; cameraY = holdY - SCREEN_H / 2.0; }
        double vw = (double)mapW * tileW + (double)mapH * tileH, vh = vw / 2;
        cameraX = vw <= SCREEN_W ? (vw - SCREEN_W) / 2 : fmin(fmax(cameraX, 0), vw - SCREEN_W);
        cameraY = vh <= SCREEN_H ? (vh - SCREEN_H) / 2 : fmin(fmax(cameraY, 0), vh - SCREEN_H);
        return;
    }
    double rx = fx - cameraX, ry = fy - cameraY;
    if (rx < SCREEN_W / 2.0 - DEAD_HALF_W) cameraX -= SCREEN_W / 2.0 - DEAD_HALF_W - rx;
    else if (rx > SCREEN_W / 2.0 + DEAD_HALF_W) cameraX += rx - (SCREEN_W / 2.0 + DEAD_HALF_W);
    if (ry < SCREEN_H / 2.0 - DEAD_HALF_H) cameraY -= SCREEN_H / 2.0 - DEAD_HALF_H - ry;
    else if (ry > SCREEN_H / 2.0 + DEAD_HALF_H) cameraY += ry - (SCREEN_H / 2.0 + DEAD_HALF_H);
    if (cameraHeld) { cameraX = holdX - SCREEN_W / 2.0; cameraY = holdY - SCREEN_H / 2.0; } /* Move Camera: centred on its spot */
    double worldW = mapW * tileW, worldH = mapH * tileH;
    if (!(wraps && worldW > SCREEN_W)) cameraX = worldW <= SCREEN_W ? (worldW - SCREEN_W) / 2 : fmin(fmax(cameraX, 0), worldW - SCREEN_W);
    if (!(wraps && worldH > SCREEN_H)) cameraY = worldH <= SCREEN_H ? (worldH - SCREEN_H) / 2 : fmin(fmax(cameraY, 0), worldH - SCREEN_H);
}

/* ---------------- Drawing ---------------- */

static uint32_t *screen;

typedef struct Puddle { int ux, uy, lift, frame, mirrored, hurts, madeBy; const Sprite *blood; int death; } Puddle; /* death: Ultima 6's blood under a body - gone out of view */ /* hurts, madeBy: a trail's HP on stepping in, and the kind it spares */
#define PUDDLE_MAX 512 /* every machine the same (b579: the Amiga 68k had 128); Windows keeps them all - 512 is more than a fight leaves */
static Puddle puddles[PUDDLE_MAX]; static int puddleCount, puddleOldest;
typedef struct Bleeding { int actor, lastHp; double left, next; } Bleeding;
static Bleeding bleeding[32]; static int bleedingCount;
static void draw_status_outlines(uint32_t *pixels);
static int blitClip, blitClipL, blitClipT, blitClipR, blitClipB; /* the next blit shows only this box, in the game's pixels (a sliding door, into its wall) */
static int blitOpacity = 255, blitMirror; /* the next blits: how see-through (invisible in the party), mirrored (blood) */

/* The sky's light (lighting_shade), drawn into the world as it's drawn: each picture's darkened copy, made again only when
   the light changes (shadeGen); the same as the Windows engine's overlay over the finished map, without a pass over it. */
static int shadeOn, blitShading;
static uint32_t shadeKeep, shadeRB, shadeG, shadeGen = 1;
static inline uint32_t shade_px(uint32_t c)
{
    return (c & 0xFF000000u) | ((((c & 0xFF00FFu) * shadeKeep + shadeRB) >> 8) & 0xFF00FFu) | ((((c & 0xFF00u) * shadeKeep + shadeG) >> 8) & 0xFF00u);
}
static void shade_update(void)
{
    uint32_t keep = 256, rb = 0, g = 0;
    int on = lighting_shade(&keep, &rb, &g);
    if (on != shadeOn || keep != shadeKeep || rb != shadeRB || g != shadeG) { if (++shadeGen == 0) shadeGen = 1; }
    shadeOn = on; shadeKeep = keep; shadeRB = rb; shadeG = g;
}
static const uint32_t *shaded_pixels(const Picture *p)
{
    Picture *q = (Picture *)p;
    if (q->shaded && q->shadeGen == shadeGen) return q->shaded;
    size_t n = (size_t)p->width * (size_t)p->height;
    if (!q->shaded) q->shaded = (uint32_t *)malloc(n * 4);
    if (!q->shaded) return p->pixels;
    for (size_t i = 0; i < n; i++) q->shaded[i] = shade_px(p->pixels[i]);
    q->shadeGen = shadeGen;
    return q->shaded;
}
uint32_t world_shade_colour(uint32_t c) { return shadeOn ? shade_px(c) : c; }

/* A picture's rows as runs of pixels that show (made once): drawing skips what's see-through instead of testing each pixel. */
static int picture_runs(const Picture *p)
{
    Picture *q = (Picture *)p;
    if (q->runAt) return 1;
    if (p->fleeting || p->width > 65535) return 0;
    int *at = (int *)malloc(sizeof(int) * (size_t)(p->height + 1));
    if (!at) return 0;
    size_t cap = 64, n = 0;
    uint16_t *runs = (uint16_t *)malloc(cap * 2 * sizeof(uint16_t));
    if (!runs) { free(at); return 0; }
    int partial = 0;
    for (int j = 0; j < p->height; j++)
    {
        at[j] = (int)n;
        const uint32_t *row = p->pixels + (size_t)j * (size_t)p->width;
        for (int i = 0; i < p->width; )
        {
            while (i < p->width && (row[i] >> 24) == 0) i++;
            if (i >= p->width) break;
            int start = i;
            while (i < p->width && (row[i] >> 24) != 0) { if ((row[i] >> 24) != 255) partial = 1; i++; }
            if (n == cap) { uint16_t *more = (uint16_t *)realloc(runs, cap * 4 * sizeof(uint16_t)); if (!more) { free(runs); free(at); return 0; } runs = more; cap *= 2; }
            runs[n * 2] = (uint16_t)start; runs[n * 2 + 1] = (uint16_t)i; n++;
        }
    }
    at[p->height] = (int)n;
    q->runs = runs; q->runAt = at; q->partial = partial;
    return 1;
}

/* A picture fitted (keeping its shape, centred, nearest pixel) into a box at (x, y). */
#ifdef GPU_WORLD
static int gpuWorld, gpuNever; /* the world being drawn goes to the graphics chip (gpuworld.h); not this time (a screenshot) */
void world_gpu_never(int on) { gpuNever = on; }
#endif
static void blit_box(const Picture *p, int x, int y, int bw, int bh)
{
    if (!p || p->width <= 0 || p->height <= 0) return;
    /* in the picture's own pixels from here: art finer than 320 x 200 keeps all of them on a HIRES machine */
    x *= frame_scale; y *= frame_scale; bw *= frame_scale; bh *= frame_scale;
    double s = fmin((double)bw / p->width, (double)bh / p->height);
    int dw = (int)(p->width * s + 0.5), dh = (int)(p->height * s + 0.5);
    int ox = x + (bw - dw) / 2, oy = y + (bh - dh) / 2;
    /* clipped to the screen once: the columns and rows of it that show - while the world is drawn for Ultima 6, only the Game View's
       (what's outside it the HUD covers: never drawn at all) */
    int L = 0, T = 0, R = FRAME_W, B = FRAME_H;
    if (viewClip) { L = viewX * frame_scale; T = viewY * frame_scale; R = (viewX + viewW) * frame_scale; B = (viewY + viewH) * frame_scale; }
    int i0 = ox < L ? L - ox : 0, i1 = ox + dw > R ? R - ox : dw;
    int j0 = oy < T ? T - oy : 0, j1 = oy + dh > B ? B - oy : dh;
    if (blitClip)
    {
        int cl = blitClipL * frame_scale - ox, cr = blitClipR * frame_scale - ox, ct = blitClipT * frame_scale - oy, cb = blitClipB * frame_scale - oy;
        if (i0 < cl) i0 = cl;
        if (i1 > cr) i1 = cr;
        if (j0 < ct) j0 = ct;
        if (j1 > cb) j1 = cb;
    }
    if (i0 >= i1 || j0 >= j1) return;
#ifdef GPU_WORLD
    if (gpuWorld) { platform_gpu_draw((Picture *)p, blitShading && shadeOn ? shadeGen : 0, shade_px, ox, oy, dw, dh, i0, i1, j0, j1, blitOpacity, blitMirror); return; }
#endif
    int same = dw == p->width && dh == p->height;
    const uint32_t *src = blitShading && shadeOn ? shaded_pixels(p) : p->pixels;
    if (same && p->opaque && !blitMirror && blitOpacity >= 255)
    {
        for (int j = j0; j < j1; j++) memcpy(&screen[(oy + j) * FRAME_W + ox + i0], src + (size_t)j * (size_t)p->width + i0, sizeof(uint32_t) * (size_t)(i1 - i0)); /* a whole tile: its rows as they are */
        return;
    }
    /* A whole-number size (the hi-res picture: each of its pixels k x k), not mirrored, not faded: only the runs that show are
       drawn - each pixel written k times, and a row that repeats the one above it copied run by run (none partly see-through:
       a blended pixel can't be copied). The same picture as the loop below, without testing every pixel (the PS3's U8 ground). */
    int k = dw / p->width;
    static int fastOff = -1; /* testing: SANDCASTLE_NO_FAST_BLIT=1 draws everything the old way, to compare */
    if (fastOff < 0) fastOff = getenv("SANDCASTLE_NO_FAST_BLIT") != NULL;
    if (!fastOff && k >= 1 && dw == p->width * k && dh == p->height * k && !blitMirror && blitOpacity >= 255 && picture_runs(p))
    {
        int lastRow = -1;
        for (int j = j0; j < j1; j++)
        {
            int sj = j / k;
            uint32_t *d = &screen[(oy + j) * FRAME_W + ox];
            const uint16_t *r = p->runs + (size_t)p->runAt[sj] * 2, *re = p->runs + (size_t)p->runAt[sj + 1] * 2;
            int copy = !p->partial && sj == lastRow;
            lastRow = sj;
            const uint32_t *row = src + (size_t)sj * (size_t)p->width;
            for (; r < re; r += 2)
            {
                int a = r[0] * k, b = r[1] * k;
                if (a < i0) a = i0;
                if (b > i1) b = i1;
                if (a >= b) continue;
                if (copy) { memcpy(d + a, d - FRAME_W + a, sizeof(uint32_t) * (size_t)(b - a)); continue; }
                if (!p->partial)
                    for (int i = a; i < b; )
                    {
                        int si = i / k, e = (si + 1) * k;
                        uint32_t c = row[si];
                        if (e > b) e = b;
                        for (; i < e; i++) d[i] = c;
                    }
                else
                    for (int i = a; i < b; i++) { uint32_t c = row[i / k], al = c >> 24; d[i] = al >= 255 ? c : blend_px(d[i], c, al); }
            }
        }
        return;
    }
    /* The same whole-number size for a picture with no runs (a window's canvas, made each frame): each pixel written k times, and a
       row with nothing see-through in it drawn once and copied for its other k - 1 rows. */
    static int fast2Off = -1; /* testing: SANDCASTLE_NO_FAST_BLIT2=1 - this one only */
    if (fast2Off < 0) fast2Off = getenv("SANDCASTLE_NO_FAST_BLIT2") != NULL;
    if (!fastOff && !fast2Off && k >= 2 && dw == p->width * k && dh == p->height * k && !blitMirror && blitOpacity >= 255)
    {
        int lastRow = -1, lastSolid = 0;
        for (int j = j0; j < j1; j++)
        {
            int sj = j / k;
            uint32_t *d = &screen[(oy + j) * FRAME_W + ox];
            if (sj == lastRow && lastSolid) { memcpy(d + i0, d - FRAME_W + i0, sizeof(uint32_t) * (size_t)(i1 - i0)); continue; }
            const uint32_t *row = src + (size_t)sj * (size_t)p->width;
            int solid = 1;
            for (int i = i0; i < i1; )
            {
                int si = i / k, e = (si + 1) * k;
                uint32_t c = row[si], al = c >> 24;
                if (e > i1) e = i1;
                if (al >= 255) for (; i < e; i++) d[i] = c;
                else { solid = 0; if (al) for (; i < e; i++) d[i] = blend_px(d[i], c, al); else i = e; }
            }
            lastRow = sj; lastSolid = solid;
        }
        return;
    }
    uint32_t stepX = ((uint32_t)p->width << 16) / (uint32_t)dw, stepY = ((uint32_t)p->height << 16) / (uint32_t)dh;
    uint32_t op = (uint32_t)blitOpacity, op1 = op + (op >> 7);
    const int wholeRows = p->opaque && op >= 255; /* nothing under it shows: a row repeated is the row before, copied */
    int lastRow = -1;
    for (int j = j0; j < j1; j++)
    {
        int sj = same ? j : (int)(((uint32_t)j * stepY) >> 16);
        if (sj >= p->height) sj = p->height - 1;
        const uint32_t *row = src + (size_t)sj * (size_t)p->width;
        uint32_t *d = &screen[(oy + j) * FRAME_W + ox];
        if (wholeRows && sj == lastRow) { memcpy(d + i0, d - FRAME_W + i0, sizeof(uint32_t) * (size_t)(i1 - i0)); continue; }
        lastRow = sj;
        for (int i = i0; i < i1; i++)
        {
            int ci = blitMirror ? dw - 1 - i : i;
            uint32_t c = row[same ? ci : (int)(((uint32_t)ci * stepX) >> 16)], a = c >> 24;
            if (op < 255) a = (a * op1) >> 8;
            if (a == 0) continue;
            d[i] = a >= 255 ? c : blend_px(d[i], c, a);
        }
    }
}

/* A tile's animation (Tile Properties > Animation: a TileAnimations sprite; U6GameWindow.TileAnimation.cs) - kept by tile. */
typedef struct TileAnim { int tile; const Sprite *sprite; int ownPace; } TileAnim;
static TileAnim tileAnims[512]; static int tileAnimCount = -1;
static const TileAnim *tile_anim(int tile)
{
    if (tileAnimCount < 0) tileAnimCount = 0;
    for (int i = 0; i < tileAnimCount; i++) if (tileAnims[i].tile == tile) return tileAnims[i].sprite ? &tileAnims[i] : NULL;
    TileAnim a = { tile, NULL, 0 };
    cJSON *props = tile_props(get(get(get(gameJson, "Project"), "TileProperties"), "ByTileKey"), tile);
    const char *name = str(props, "AnimationSpriteName");
    if (name[0])
    {
        const Sprite *sp = sprite_find("TileAnimations", name);
        if (!sp) sp = sprite_find("", name);
        if (sp && sp->frameCount > 1) { a.sprite = sp; a.ownPace = flag(props, "AnimationOwnPace"); }
    }
    if (tileAnimCount < 512) tileAnims[tileAnimCount++] = a;
    return a.sprite ? &tileAnims[tileAnimCount - 1] : NULL;
}

static const Picture *tile_picture(int tile, uint32_t ms);
/* The tile at a square now: an animated one's frame (all in step, or its own pace by its place - AnimatedFrame). */
static const Picture *tile_picture_at(int tile, int x, int y, uint32_t ms)
{
    const TileAnim *a = tile < 0 || !is_u6() ? NULL : tile_anim(tile);
    if (!a) return tile_picture(tile, ms);
    int total = 0;
    for (int i = 0; i < a->sprite->frameCount; i++) total += a->sprite->frames[i].ms > 20 ? a->sprite->frames[i].ms : 20;
    if (total <= 0) return tile_picture(tile, ms);
    uint32_t t = ms + (a->ownPace ? ((uint32_t)(x * 73856093) ^ (uint32_t)(y * 19349663)) % (uint32_t)total : 0);
    int into = (int)(t % (uint32_t)total);
    for (int i = 0; i < a->sprite->frameCount; i++)
    {
        int f = a->sprite->frames[i].ms > 20 ? a->sprite->frames[i].ms : 20;
        if (into < f) return frame_picture(&a->sprite->frames[i]);
        into -= f;
    }
    return frame_picture(&a->sprite->frames[a->sprite->frameCount - 1]);
}

static const Picture *tile_picture(int tile, uint32_t ms)
{
    if (tile < 0) return NULL;
    int slot = tile / 100000, local = tile % 100000;
    if (slot >= sheetCount) return NULL;
    const Sprite *sheet = sprite_find("", sheetNames[slot]);
    if (!sheet || local >= sheet->frameCount) return NULL;
    (void)ms;
    return frame_picture(&sheet->frames[local]);
}

/* What's drawn: its picture where it goes, and (for Exult's compare) its box - x and y in 8-pixel units, z in lifts. */
typedef struct Drawn
{
    double key; const Picture *picture; int x, y, w, h;
    int hasBox, wall, occludes, hangs, xl, xr, yf, yn, zb, zt, flat;
    int actor; /* the character drawn (world_actor_at), -1 for anything else */
    int clip, cl, ct, cr, cb; /* shown only in this box (a sliding door hidden past where it stands) */
    int opacity, mirror; /* 0: opaque, else 1..254 (an invisible party member: a shimmer); a mirrored picture */
    int thing; /* the thing drawn (its uid), 0 for anything else */
    int band;  /* its floor's band (floor - 1) */
    int slab, sl, sr, sf, sn; /* an upper floor's tiles (UpperFloorOrder): its tile box in 8px units */
    int order; /* at the same depth, the later drawn over (the Windows engine: the order its visuals were added) */
    /* Ultima 8 (U8ProjectionCanvas): how it is placed in the diamond view; its stand point in the box (hasHot); a weapon: the body it goes with */
    int place, hasHot, attachTo; double hotX, hotY;
} Drawn;

typedef struct DrawnBox { int xl, xr, yf, yn, zt, at; } DrawnBox; /* what the ordering compares, by itself (draw_world_once); at: whose, in drawn[] */
static int by_key(const void *a, const void *b)
{
    const Drawn *p = (const Drawn *)a, *q = (const Drawn *)b;
    if (p->key != q->key) return p->key < q->key ? -1 : 1;
    return p->order < q->order ? -1 : p->order > q->order ? 1 : 0; /* never left to chance: qsort isn't stable, and a tie flickered */
}

/* objs.cc Compare_ranges */
static void compare_ranges(int from1, int to1, int from2, int to2, int *cmp, int *overlap)
{
    if (to1 < from2) { *overlap = 0; *cmp = -1; }
    else if (to2 < from1) { *overlap = 0; *cmp = 1; }
    else { *overlap = 1; *cmp = from1 < from2 ? -1 : from1 > from2 ? 1 : to1 < to2 ? 1 : to1 > to2 ? -1 : 0; }
}

/* objs.cc Game_object::compare: -1 if a is drawn before b, 1 after, 0 either way. */
static int exult_compare(const Drawn *a, const Drawn *b)
{
    if (a->x >= b->x + b->w || b->x >= a->x + a->w || a->y >= b->y + b->h || b->y >= a->y + a->h) return 0;
    int xcmp, xover, ycmp, yover, zcmp, zover;
    compare_ranges(a->xl, a->xr, b->xl, b->xr, &xcmp, &xover);
    compare_ranges(a->yf, a->yn, b->yf, b->yn, &ycmp, &yover);
    compare_ranges(a->zb, a->zt, b->zb, b->zt, &zcmp, &zover);
    if (xcmp == 0 && ycmp == 0 && zcmp == 0) return a->w < b->w && a->h < b->h ? -1 : a->w > b->w && a->h > b->h ? 1 : 0;
    if (xover && yover && zover) { if (a->flat) return b->flat ? 0 : -1; if (b->flat) return 1; }
    if (xcmp >= 0 && ycmp >= 0 && zcmp >= 0) return 1;
    if (xcmp <= 0 && ycmp <= 0 && zcmp <= 0) return -1;
    if (yover)
    {
        if (xover) return zcmp;
        if (zover) return xcmp;
        if (zcmp == 0) return xcmp;
        if (xcmp == zcmp) return xcmp;
        if (a->zt / 5 < b->zb / 5 && b->occludes) return -1;
        if (b->zt / 5 < a->zb / 5 && a->occludes) return 1;
        return 0;
    }
    if (xover) { if (zover || zcmp == 0) return ycmp; return ycmp == zcmp ? ycmp : 0; }
    if (xcmp == -1) { if (ycmp == -1) return zover || zcmp <= 0 ? -1 : 0; }
    else if (ycmp == 1) { if (zover || zcmp >= 0) return 1; if (a->zt / 5 < b->zb / 5) return -1; return 0; }
    return 0;
}

/* Ultima 6 is seen from straight above (U6GameWindow.Walls TopDownCompare - Exult's compare is for Ultima 7's slanted view):
   -1 the thing under the wall, 1 over it, 0 their pictures don't meet. Wholly above / below: the higher over. Wholly south of
   the wall: in front, over it; wholly north: behind. Side by side: the wall over - unless the thing's feet are in the wall's
   picture's columns (a doorway, past a door frame's post): over it. */
static int u6Rules; /* an Ultima 6 project (is_u6, read once each draw) */
static double drawCameraX;
static int top_down_compare(const Drawn *a, const Drawn *w)
{
    if (a->x >= w->x + w->w || w->x >= a->x + a->w || a->y >= w->y + w->h || w->y >= a->y + a->h) return 0;
    if (a->zb > w->zt) return 1;
    if (a->zt < w->zb) return -1;
    if (a->yf > w->yn) return 1;
    if (a->yn < w->yf) return -1;
    double foot = (a->xl + a->xr + 1) / 2.0 * UNIT - drawCameraX;
    return foot >= w->x && foot < w->x + w->w ? 1 : -1;
}

static void set_box(Drawn *d, int left, int top, int width, int depth, int lift, int height)
{
    d->hasBox = 1;
    d->xl = left; d->xr = left + width - 1; d->yf = top; d->yn = top + depth - 1;
    d->zb = height == 0 ? lift - 1 : lift; d->zt = lift + (height > 1 ? height : 1) - 1; d->flat = height == 0;
}

static Drawn *drawn; static int drawnCap, drawnCount;

/* SpriteAnimator's frame sounds: a frame that has a sound plays it each time it comes round (key: a thing's uid, or -(actor + 2)). */
typedef struct FrameSeen { int key; const Sprite *sprite; int frame; } FrameSeen;
static FrameSeen seen[1024]; static int seenCount;

/* GameTestWindow.Hearing (Exult audio/Audio.cc get_2d_position_for_tile, AudioChannel::calculate2DVolume): heard from the
   middle of the view, the distance on the screen in 8px tiles (a lift up is half a tile up and left); past 24 tiles not at
   all; nearer, distance = tiles squared * 256 / 24^2 (+ 8 a lift the view is up), volume (256 - distance) / 256; balance
   (2 dx - lifts) * 32 / 5, the other side turned down. 0: too far. */
static Thing *thing_by_uid(int uid);
int world_hearing_at(double drawnX, double drawnY, double *volume, double *balance)
{
    double dx = world_wrap_dx(drawnX - (cameraX + viewX + viewW / 2.0)), dy = world_wrap_dy(drawnY - (cameraY + viewY + viewH / 2.0));
    double hx = dx / (UNIT / 2.0), hy = dy / (UNIT / 2.0);
    double squared = (hx * hx + hy * hy) / 4;
    if (squared > 24.0 * 24.0) return 0;
    double distance = squared * 256 / (24.0 * 24.0);
    const Actor *ear = cameraFollow > 0 ? actor_of(cameraFollow) : NULL;
    int lift = ear ? ear->lift : player.lift;
    if (lift > 0) { distance += lift * 8; if (distance > 256) distance = 256; }
    *volume = (256 - distance) / 256;
    double b = hx * 32 / 5 / 256;
    *balance = b < -1 ? -1 : b > 1 ? 1 : b;
    return 1;
}

/* A sound from a character (the main character's own: as it is) or a thing on the map, heard from where it's drawn. */
void world_sound_from_actor(int resourceId, int actor)
{
    if (resourceId < 0) return;
    const Actor *a = actor_of(actor);
    if (!a || actor == 0) { sound_play(resourceId); return; }
    double v, b;
    if (world_hearing_at(a->px - a->lift * LIFT_SHIFT, a->py - a->lift * LIFT_SHIFT, &v, &b)) sound_play_at(resourceId, v, b);
}

void world_sound_at_thing(int resourceId, int uid)
{
    if (resourceId < 0) return;
    Thing *t = thing_by_uid(uid);
    if (!t) { sound_play(resourceId); return; }
    double px = t->x * tileW + tileW / 2.0 + t->offX * UNIT - t->z * LIFT_SHIFT, py = t->y * tileH + tileH / 2.0 + t->offY * UNIT - t->z * LIFT_SHIFT, v, b;
    if (world_hearing_at(px, py, &v, &b)) sound_play_at(resourceId, v, b);
}

/* A sound from a point on the map (map pixels, at a lift): a shot in the air. */
void world_sound_at_point(int resourceId, double px, double py, int lift)
{
    double v, b;
    if (resourceId >= 0 && world_hearing_at(px - lift * LIFT_SHIFT, py - lift * LIFT_SHIFT, &v, &b)) sound_play_at(resourceId, v, b);
}

/* Heard from here at all (within 24 tiles)? */
int world_actor_heard(int actor)
{
    const Actor *a = actor_of(actor);
    double v, b;
    return a && (actor == 0 || world_hearing_at(a->px - a->lift * LIFT_SHIFT, a->py - a->lift * LIFT_SHIFT, &v, &b));
}

static void frame_sound(int key, const Sprite *s, uint32_t ms, double cx, double cy)
{
    if (!s || s->frameCount <= 1) return;
    int f = sprite_frame_at(s, ms), slot = -1;
    for (int i = 0; i < seenCount; i++) if (seen[i].key == key) { slot = i; break; }
    if (slot < 0) { if (seenCount >= 1024) return; slot = seenCount++; seen[slot] = (FrameSeen){ key, s, -1 }; }
    if (seen[slot].sprite == s && seen[slot].frame == f) return;
    int changed = seen[slot].sprite == s;
    seen[slot].sprite = s; seen[slot].frame = f;
    double v, b;
    if (changed && s->frames[f].sound >= 0 && world_hearing_at(cx, cy, &v, &b)) sound_play_at(s->frames[f].sound, v, b); /* from where it's drawn */
}
static int seated_draw_order(int count);
/* drawn[] in the order it's drawn: by_key's, but the keys sorted as whole numbers and each entry moved once, not carried through the
   whole sort (200 bytes each; the PS2 compares doubles in software) */
typedef struct DrawnKey { int64_t key; int order, at; } DrawnKey;
static int by_whole_key(const void *a, const void *b)
{
    const DrawnKey *p = (const DrawnKey *)a, *q = (const DrawnKey *)b;
    if (p->key != q->key) return p->key < q->key ? -1 : 1;
    return p->order < q->order ? -1 : p->order > q->order ? 1 : 0;
}
static void sort_drawn(int count)
{
    static DrawnKey *keys; static Drawn *other; static int cap;
    if (cap < drawnCap)
    {
        free(keys); free(other); cap = drawnCap;
        keys = (DrawnKey *)malloc(sizeof(DrawnKey) * (size_t)cap); other = (Drawn *)malloc(sizeof(Drawn) * (size_t)cap);
        if (!keys || !other) { free(keys); free(other); keys = NULL; other = NULL; cap = 0; }
    }
    if (!cap) { qsort(drawn, (size_t)count, sizeof(Drawn), by_key); return; }
    for (int i = 0; i < count; i++)
    {
        union { double d; int64_t n; } k; k.d = drawn[i].key + 0.0; /* (+ 0.0: never minus nought) */
        keys[i].key = k.n < 0 ? (int64_t)((uint64_t)k.n ^ 0x7FFFFFFFFFFFFFFFull) : k.n; /* a double's bits, as a whole number, sort as it does */
        keys[i].order = drawn[i].order; keys[i].at = i;
    }
    qsort(keys, (size_t)count, sizeof(DrawnKey), by_whole_key);
    for (int i = 0; i < count; i++) other[i] = drawn[keys[i].at];
    Drawn *was = drawn; drawn = other; other = was; /* (the same size: cap follows drawnCap) */
    cap = drawnCap;
}
static uint32_t lastMs;

static Drawn *add_drawn(int floorBand, double depth, const Picture *pic, int x, int y, int w, int h, int *count)
{
    if (!pic) return NULL;
    if (!u8View && (x + w < 0 || y + h < 0 || x > SCREEN_W || y > SCREEN_H)) return NULL; /* Ultima 8: kept in map space till it is placed (u8_place) */
    if (*count >= drawnCap) { drawnCap = drawnCap ? drawnCap * 2 : 1024; drawn = (Drawn *)realloc(drawn, sizeof(Drawn) * (size_t)drawnCap); }
    Drawn *d = &drawn[(*count)++];
    memset(d, 0, sizeof *d);
    d->key = floorBand * 10000000.0 + depth; /* the floor's band first, then nearer the viewer later (ComputeDepthZIndex) */
    d->picture = pic; d->x = x; d->y = y; d->w = w; d->h = h;
    d->actor = -1; d->band = floorBand; d->order = *count;
    return d;
}

/* An upper floor's tiles out of sight under a roof: not drawn, but what is under them on a lower floor still stays under them
   (GameTestWindow.UpperSlabs holds them all, shown or not). */
typedef struct HiddenSlab { int band, x, y, w, h, sl, sr, sf, sn; } HiddenSlab;
static HiddenSlab *hiddenSlabs; static int hiddenSlabCount, hiddenSlabCap;

static void add_hidden_slab(int floorBand, int x, int y, int w, int h, int left, int top, int width, int depth)
{
    if (!u8View && (x + w < 0 || y + h < 0 || x > SCREEN_W || y > SCREEN_H)) return;
    if (hiddenSlabCount >= hiddenSlabCap) { hiddenSlabCap = hiddenSlabCap ? hiddenSlabCap * 2 : 256; hiddenSlabs = (HiddenSlab *)realloc(hiddenSlabs, sizeof(HiddenSlab) * (size_t)hiddenSlabCap); }
    hiddenSlabs[hiddenSlabCount++] = (HiddenSlab){ floorBand, x, y, w, h, left, left + width - 1, top, top + depth - 1 };
}

/* Exult's roofs: something solid over the player's head - everything from its height up isn't drawn. */
static int ceilingIsFloor; /* the lowest ceiling over the player is the floor above (its slab), not a roof */

static int ceiling_over_player(void)
{
    int l, t, ceiling = 1 << 30;
    player_foot(player.px, player.py, &l, &t);
    BODIES_OVER(i, l, t, player.sizeX, player.sizeY)
        if (bodies[i].z >= player.lift + player.sizeZ && bodies[i].z < ceiling) ceiling = bodies[i].z;
    /* IsFloorSlabAt: a painted upper floor's slab, or a Floor tile up there (one lift thick, just under its floor's height) */
    ceilingIsFloor = 0;
    if (ceiling < (1 << 30)) BODIES_OVER(k, l, t, player.sizeX, player.sizeY)
        if (bodies[k].z == ceiling
            && ((k >= slabStart && k < slabEnd) || (bodies[k].height == 1 && (bodies[k].z + 1) % LIFTS_PER_FLOOR == 0 && bodies[k].z + 1 >= base_lift(2)))) ceilingIsFloor = 1;
    return ceiling;
}

/* skip_above (UpdateRoofs): under a roof, what is at its lift or above isn't drawn - at the roof's own lift only solid things (and Floor tiles) go.
   Under the floor above, its slab's own lift is still this floor (a book on a tall table): only from that floor's height up goes. */
static int hidden_above(int z, int solid, int ceiling)
{
    if (ceiling >= (1 << 30)) return 0;
    if (ceilingIsFloor) return z >= ceiling + 1;
    return z > ceiling || (z == ceiling && solid);
}

/* Under a roof: a thing (not an object) or blood lying on a floor above the player's goes with that floor (UpdateRoofs). */
static int above_players_floor(int z, int ceiling)
{
    return ceiling < (1 << 30) && floor_of(z) > floor_of(player.lift);
}

static void draw_world_once(uint32_t *pixels, uint32_t ms);

/* The world - and on a map that wraps around, the land beyond an edge drawn in the gap, one map-width (or height) along. */
static void world_draw_inner(uint32_t *pixels, uint32_t ms);
static void sight_draw(uint32_t *pixels, uint32_t ms);
static void u6_dark_draw(uint32_t *pixels);
static int sightOn;
static const Actor *light_eye(void);
/* The camera elsewhere (Move Camera, Camera Follows): a cutscene - full light, all seen (the user, 2026-11-25). */
/* ======================= Ultima 5's 3D dungeons (U6GameWindow.Dungeon3D.cs, Editor/DungeonRenderer.cs) =======================
   A map marked "3D dungeon" is played from the party's eyes: walls on the edges between squares (the project's wall slots), the floor
   the map's own tiles, the characters and things standing in the squares. Up walks ahead, Down steps back, Left and Right turn. */
static unsigned char *dEdges; static int dEdgesW, dEdgesH, dEdgesDirty = 1;
static int dungeonFacing; /* 0 north, 1 east, 2 south, 3 west */
typedef struct DSlotPic { int built, w, h; uint32_t *px; } DSlotPic;
static DSlotPic dSlotPics[49];
static uint32_t *dPx; static double *dDepth; static int dW, dH;

static cJSON *cur_map_json(void) { return get(get(gameJson, "Project"), "Map"); }
int world_in_dungeon(void) { return gameJson && is_u5() && cJSON_IsTrue(get(cur_map_json(), "IsDungeon3D")); }
int world_dungeon_facing(void) { return dungeonFacing; }
void world_dungeon_set_facing(int f) { dungeonFacing = ((f % 4) + 4) % 4; }

static void dungeon_forget(void)
{
    dEdgesDirty = 1;
    for (int i = 0; i < 49; i++) { free(dSlotPics[i].px); dSlotPics[i] = (DSlotPic){ 0 }; }
}

static void dungeon_edges(void)
{
    if (!dEdgesDirty && dEdges && dEdgesW == mapW + 2 && dEdgesH == mapH + 2) return;
    free(dEdges); dEdgesW = mapW + 2; dEdgesH = mapH + 2;
    dEdges = calloc((size_t)dEdgesW * dEdgesH * 2, 1);
    dEdgesDirty = 0;
    if (!dEdges) return;
    cJSON *e;
    cJSON_ArrayForEach(e, get(cur_map_json(), "DungeonWalls"))
    {
        int x = num(e, "X", -9), y = num(e, "Y", -9), slot = num(e, "Slot", 0);
        if (x < -1 || y < -1 || x > mapW || y > mapH || slot <= 0) continue;
        dEdges[((y + 1) * dEdgesW + x + 1) * 2 + (strcmp(str(e, "Side"), "W") == 0)] = (unsigned char)(slot > 48 ? 48 : slot);
    }
}
/* The slot on the north (west 0) or west (west 1) edge of square x, y. */
static int edge_slot(int x, int y, int west)
{
    dungeon_edges();
    if (!dEdges || x < -1 || y < -1 || x > mapW || y > mapH) return 0;
    return dEdges[((y + 1) * dEdgesW + x + 1) * 2 + west];
}
/* Dungeon Wall: a square's side (N, S, E, W) - its slot read (slot -1) or set (0: none). */
int world_dungeon_wall(int x, int y, const char *side, int slot)
{
    if (side[0] == 'S') { y++; side = "N"; } else if (side[0] == 'E') { x++; side = "W"; }
    cJSON *map = cur_map_json(), *walls = get(map, "DungeonWalls");
    int found = -1, now = 0;
    for (int i = 0; i < cJSON_GetArraySize(walls); i++)
    {
        cJSON *e = cJSON_GetArrayItem(walls, i);
        if (num(e, "X", -9) == x && num(e, "Y", -9) == y && !strcmp(str(e, "Side"), side)) { found = i; now = num(e, "Slot", 0); break; }
    }
    if (slot < 0) return now;
    if (!walls) { walls = cJSON_CreateArray(); cJSON_AddItemToObject(map, "DungeonWalls", walls); }
    if (found >= 0) cJSON_DeleteItemFromArray(walls, found);
    if (slot > 0)
    {
        cJSON *e = cJSON_CreateObject();
        cJSON_AddNumberToObject(e, "X", x); cJSON_AddNumberToObject(e, "Y", y); cJSON_AddStringToObject(e, "Side", side); cJSON_AddNumberToObject(e, "Slot", slot);
        cJSON_AddItemToArray(walls, e);
    }
    dEdgesDirty = 1; /* the view and the walking rules see it at once */
    return slot;
}

static cJSON *slot_json(int slot)
{
    cJSON *s;
    if (slot <= 0) return NULL;
    cJSON_ArrayForEach(s, get(get(get(get(gameJson, "Project"), "Settings"), "Ultima6"), "DungeonWallSlots")) if (num(s, "Slot", -1) == slot) return s;
    return NULL;
}
enum { DK_OPEN, DK_OPEN_SECRET, DK_BLOCKED, DK_FALSE_DOOR, DK_LOCKED, DK_LOCKED_SECRET, DK_LOCKED_KEY, DK_LOCKED_SPELL };
static int slot_kind(cJSON *s)
{
    static const char *K[] = { "Open", "OpenSecret", "Blocked", "FalseDoor", "Locked", "LockedSecret", "LockedKey", "LockedSpell" };
    cJSON *k = get(s, "Kind");
    if (cJSON_IsString(k)) { for (int i = 0; i < 8; i++) if (!strcmp(k->valuestring, K[i])) return i; return DK_BLOCKED; }
    return cJSON_IsNumber(k) ? k->valueint : DK_BLOCKED;
}
/* The party carries an object of this name (a key-locked wall's key). */
static int party_has_named(const char *name)
{
    cJSON *o;
    cJSON_ArrayForEach(o, get(get(gameJson, "Project"), "Objects"))
    {
        const char *n = str(o, "Name");
        while (*n == ' ') n++;
        size_t a = strlen(n), b = strlen(name);
        while (a && n[a - 1] == ' ') a--;
        while (b && name[b - 1] == ' ') b--;
        if (a == b && a && !strncasecmp(n, name, a) && items_party_has(4, num(o, "Id", -1))) return 1;
    }
    return 0;
}
/* A wall or a cliff between two squares next to each other: 0 nothing stops, 1 a cliff, 2 a wall (blocked), 3 locked. The party passes a
   key-locked wall while it carries the key (DungeonWallStops, CliffStops). */
static int edge_stops(int fx, int fy, int tx, int ty, int player)
{
    if (fx == tx && fy == ty) return 0;
    if (world_in_dungeon())
    {
        int ex = -9, ey = 0, west = 0;
        if (fy == ty && abs(fx - tx) == 1) { ex = fx > tx ? fx : tx; ey = fy; west = 1; }
        else if (fx == tx && abs(fy - ty) == 1) { ex = fx; ey = fy > ty ? fy : ty; }
        cJSON *s = ex == -9 ? NULL : slot_json(edge_slot(ex, ey, west));
        int k = s ? slot_kind(s) : DK_OPEN;
        if (k != DK_OPEN && k != DK_OPEN_SECRET)
        {
            const char *key = str(s, "KeyItem");
            while (*key == ' ') key++;
            if (!(k == DK_LOCKED_KEY && player && key[0] && party_has_named(key)))
                return k == DK_BLOCKED || k == DK_FALSE_DOOR || k == DK_LOCKED_SECRET ? 2 : 3;
        }
    }
    return cliff_between(fx, fy, tx, ty);
}
int world_edge_stops(int fx, int fy, int tx, int ty, int player) { return edge_stops(fx, fy, tx, ty, player); }

static uint32_t dcolour(const char *t, uint32_t fallback)
{
    if (!t || t[0] != '#') return fallback;
    unsigned v = 0; size_t n = strlen(t + 1);
    if ((n != 6 && n != 8) || sscanf(t + 1, "%x", &v) != 1) return fallback;
    return 0xFF000000u | (v & 0xFFFFFF);
}
static const Picture *link_first(cJSON *link)
{
    if (!link || !str(link, "SpriteName")[0]) return NULL;
    const Sprite *sp = sprite_find(str(link, "SpriteGroup"), str(link, "SpriteName"));
    return sp && sp->frameCount ? frame_picture(&sp->frames[0]) : NULL;
}
/* A slot's picture: its wall, the door over it, the overlay over both - one picture, the size of the first; none: a flat wall of its
   colour, its edges darker (Ultima 5's own look). */
static const DSlotPic *slot_picture(int slot)
{
    if (slot <= 0 || slot > 48) return NULL;
    DSlotPic *d = &dSlotPics[slot];
    if (d->built) return d->px ? d : NULL;
    d->built = 1;
    cJSON *s = slot_json(slot);
    if (!s) return NULL;
    const Picture *layers[3] = { link_first(get(s, "Wall")), link_first(get(s, "Door")), link_first(get(s, "Overlay")) };
    const Picture *first = NULL;
    for (int i = 0; i < 3; i++) if (layers[i] && layers[i]->width > 0 && layers[i]->height > 0 && !first) first = layers[i];
    if (first)
    {
        d->w = first->width; d->h = first->height;
        d->px = calloc((size_t)d->w * d->h, 4);
        if (!d->px) return NULL;
        for (int i = 0; i < 3; i++)
        {
            const Picture *l = layers[i];
            if (!l || l->width <= 0 || l->height <= 0) continue;
            for (int y = 0; y < d->h; y++)
                for (int x = 0; x < d->w; x++)
                {
                    uint32_t c = l->pixels[(y * l->height / d->h) * l->width + x * l->width / d->w];
                    if ((c >> 24) >= 128) d->px[y * d->w + x] = c | 0xFF000000u;
                }
        }
        return d;
    }
    if (slot_kind(s) == DK_OPEN) return NULL;
    uint32_t c = dcolour(str(s, "Colour"), 0xFF808080u);
    uint32_t dark = 0xFF000000u | ((((c >> 16) & 255) * 3 / 5) << 16) | ((((c >> 8) & 255) * 3 / 5) << 8) | ((c & 255) * 3 / 5);
    d->w = d->h = 16;
    d->px = malloc(16 * 16 * 4);
    if (!d->px) return NULL;
    for (int y = 0; y < 16; y++) for (int x = 0; x < 16; x++) d->px[y * 16 + x] = x == 0 || y == 0 || x == 15 || y == 15 ? dark : c;
    return d;
}

static inline uint32_t dshade(uint32_t c, double light)
{
    if (light >= 0.999) return c | 0xFF000000u;
    if (light < 0) light = 0;
    return 0xFF000000u | ((uint32_t)(((c >> 16) & 255) * light) << 16) | ((uint32_t)(((c >> 8) & 255) * light) << 8) | (uint32_t)((c & 255) * light);
}

typedef struct DStand { double x, y, d2, scale; const Picture *p; } DStand;
static int dstand_far_first(const void *a, const void *b) { double d = ((const DStand *)b)->d2 - ((const DStand *)a)->d2; return d > 0 ? 1 : d < 0 ? -1 : 0; }

/* DungeonRenderer.Render: the ceiling and the floor square by square, the walls by a ray a column to the first slot with a picture,
   then whatever stands in the squares, furthest first, each hidden behind nearer walls. */
static void dungeon_render(int w, int h, uint32_t ms)
{
    cJSON *look = get(cur_map_json(), "DungeonLook");
    uint32_t ceilingColour = dcolour(str(look, "CeilingColour"), 0xFF101018u), floorColour = dcolour(str(look, "FloorColour"), 0xFF383028u);
    double sight = num(look, "SightSquares", 8); if (sight < 1) sight = 1;
    cJSON *fadeJ = get(look, "Fade"), *tilesJ = get(look, "FloorFromTiles");
    int fade = !cJSON_IsBool(fadeJ) || cJSON_IsTrue(fadeJ), fromTiles = !cJSON_IsBool(tilesJ) || cJSON_IsTrue(tilesJ);
    #define DLIGHT(dist) (!fade ? 1.0 : fmax(0.0, fmin(1.0, 1.0 - (dist) / (sight + 0.5))))
    static const int FDX[4] = { 0, 1, 0, -1 }, FDY[4] = { -1, 0, 1, 0 };
    double posX = player.px / tileW, posY = player.py / tileH;
    double dirX = FDX[dungeonFacing], dirY = FDY[dungeonFacing];
    double planeX = -dirY * 0.66 * w / h, planeY = dirX * 0.66 * w / h;
    const Picture *ceiling = link_first(get(look, "Ceiling"));
    int half = h / 2;
    for (int y = 0; y < h; y++)
    {
        int isFloor = y >= half, p = isFloor ? y - half : half - y - 1;
        double rowDist = 0.5 * h / (p + 0.5);
        double stepX = rowDist * (2 * planeX) / w, stepY = rowDist * (2 * planeY) / w;
        double fx = posX + rowDist * (dirX - planeX), fy = posY + rowDist * (dirY - planeY);
        double light = DLIGHT(rowDist);
        uint32_t *row = dPx + y * w;
        for (int x = 0; x < w; x++, fx += stepX, fy += stepY)
        {
            int cx = (int)floor(fx), cy = (int)floor(fy);
            const Picture *t = NULL;
            if (!isFloor) t = ceiling;
            else if (fromTiles && floors[1] && cx >= 0 && cy >= 0 && cx < mapW && cy < mapH && floors[1][cy * mapW + cx] >= 0) t = tile_picture(floors[1][cy * mapW + cx], 0);
            uint32_t c;
            if (!t || t->width <= 0 || t->height <= 0) c = isFloor ? floorColour : ceilingColour;
            else
            {
                int ty = (int)((fy - cy) * t->height), tx = (int)((fx - cx) * t->width);
                if (ty < 0) ty = 0; if (ty >= t->height) ty = t->height - 1; if (tx < 0) tx = 0; if (tx >= t->width) tx = t->width - 1;
                c = t->pixels[ty * t->width + tx];
            }
            row[x] = dshade(c, light);
        }
    }
    for (int x = 0; x < w; x++)
    {
        double camX = 2.0 * x / w - 1, rayX = dirX + planeX * camX, rayY = dirY + planeY * camX;
        int mapX = (int)floor(posX), mapY = (int)floor(posY);
        double deltaX = rayX == 0 ? 1e30 : fabs(1 / rayX), deltaY = rayY == 0 ? 1e30 : fabs(1 / rayY);
        int stepX = rayX < 0 ? -1 : 1, stepY = rayY < 0 ? -1 : 1;
        double sideX = rayX < 0 ? (posX - mapX) * deltaX : (mapX + 1.0 - posX) * deltaX;
        double sideY = rayY < 0 ? (posY - mapY) * deltaY : (mapY + 1.0 - posY) * deltaY;
        double dist = sight + 1, wallU = 0;
        const DSlotPic *hit = NULL; int hitNs = 0;
        for (int guard = 0; guard < 512; guard++)
        {
            int slot, ns; double d;
            if (sideX < sideY) { slot = edge_slot(stepX > 0 ? mapX + 1 : mapX, mapY, 1); d = sideX; sideX += deltaX; mapX += stepX; ns = 0; }
            else { slot = edge_slot(mapX, stepY > 0 ? mapY + 1 : mapY, 0); d = sideY; sideY += deltaY; mapY += stepY; ns = 1; }
            if (d > sight + 1) break;
            const DSlotPic *tex = slot > 0 ? slot_picture(slot) : NULL;
            if (tex)
            {
                dist = d; hitNs = ns; hit = tex;
                double along = ns ? posX + d * rayX : posY + d * rayY;
                wallU = along - floor(along);
                if ((!ns && rayX < 0) || (ns && rayY > 0)) wallU = 1 - wallU; /* the picture reads the right way round from either side */
                break;
            }
            if (mapX < -1 || mapY < -1 || mapX > mapW || mapY > mapH) break;
        }
        dDepth[x] = dist;
        if (!hit) continue;
        int lineH = (int)(h / fmax(0.0001, dist)), top = half - lineH / 2, bottom = top + lineH;
        double light = DLIGHT(dist) * (hitNs ? 0.8 : 1.0);
        int tx = (int)(wallU * hit->w); if (tx < 0) tx = 0; if (tx >= hit->w) tx = hit->w - 1;
        for (int y = top < 0 ? 0 : top; y < (bottom < h ? bottom : h); y++)
        {
            int ty = (int)((y - top) * (double)hit->h / lineH); if (ty < 0) ty = 0; if (ty >= hit->h) ty = hit->h - 1;
            uint32_t c = hit->px[ty * hit->w + tx];
            if ((c >> 24) < 128) continue; /* see-through: the floor behind stays */
            dPx[y * w + x] = dshade(c, light);
        }
    }
    /* what stands in the squares: the characters (not the party - it is the eye) and the things */
    static DStand st[512]; int n = 0;
    for (int i = 0; i < npcCount && n < 512; i++)
    {
        const Actor *a = &npcs[i];
        if (a->gone || vitals_dead(a->characterId) || items_in_party(a->characterId)) continue;
        const Picture *p = sprite_picture_at(a->idle[slot_of(DIR_S)], ms);
        if (!p || p->height <= 0) continue;
        double sx = a->px / tileW, sy = a->py / tileH;
        st[n++] = (DStand){ sx, sy, (sx - posX) * (sx - posX) + (sy - posY) * (sy - posY), (double)p->height / tileH, p };
    }
    for (int i = 0; i < thingCount && n < 512; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || (t->def && (t->def->type == T_TILE || t->def->type == T_ROOF))) continue;
        const Picture *p = sprite_picture_at(look_of(t), ms);
        if (!p || p->height <= 0) continue;
        double sx = t->x + 0.5, sy = t->y + 0.5;
        st[n++] = (DStand){ sx, sy, (sx - posX) * (sx - posX) + (sy - posY) * (sy - posY), (double)p->height / tileH, p };
    }
    qsort(st, (size_t)n, sizeof st[0], dstand_far_first);
    double inv = 1.0 / (planeX * dirY - dirX * planeY);
    for (int k = 0; k < n; k++)
    {
        const Picture *tex = st[k].p;
        double relX = st[k].x - posX, relY = st[k].y - posY;
        double tX = inv * (dirY * relX - dirX * relY), dep = inv * (-planeY * relX + planeX * relY);
        if (dep <= 0.2 || dep > sight) continue;
        double scale = st[k].scale < 0.1 ? 0.1 : st[k].scale > 2 ? 2 : st[k].scale;
        int screenX = (int)(w / 2.0 * (1 + tX / dep));
        int spriteH = (int)(h / dep * scale), spriteW = (int)(spriteH * (double)tex->width / tex->height);
        int floorY = half + (int)(h / dep / 2), top = floorY - spriteH, left = screenX - spriteW / 2;
        double light = DLIGHT(dep);
        for (int x = left < 0 ? 0 : left; x < (left + spriteW < w ? left + spriteW : w); x++)
        {
            if (dep >= dDepth[x]) continue;
            int tx = (x - left) * tex->width / (spriteW > 0 ? spriteW : 1); if (tx < 0) tx = 0; if (tx >= tex->width) tx = tex->width - 1;
            for (int y = top < 0 ? 0 : top; y < (floorY < h ? floorY : h); y++)
            {
                int ty = (y - top) * tex->height / (spriteH > 0 ? spriteH : 1); if (ty < 0) ty = 0; if (ty >= tex->height) ty = tex->height - 1;
                uint32_t c = tex->pixels[ty * tex->width + tx];
                if ((c >> 24) < 128) continue;
                dPx[y * w + x] = dshade(c, light);
            }
        }
    }
    #undef DLIGHT
}

/* Each frame in a 3D dungeon: the view drawn over the Game View (its pixels each frame_scale x frame_scale on the screen). */
static void dungeon_draw(uint32_t *pixels, uint32_t ms)
{
    int w = viewW < 16 ? 16 : viewW, h = viewH < 16 ? 16 : viewH;
    if (w != dW || h != dH)
    {
        free(dPx); free(dDepth);
        dPx = malloc((size_t)w * h * 4); dDepth = malloc((size_t)w * sizeof(double));
        if (!dPx || !dDepth) { free(dPx); free(dDepth); dPx = NULL; dDepth = NULL; dW = dH = 0; return; }
        dW = w; dH = h;
    }
    dungeon_render(w, h, ms);
    for (int y = 0; y < h; y++)
        for (int x = 0; x < w; x++)
        {
            uint32_t c = dPx[y * w + x];
            for (int j = 0; j < frame_scale; j++)
            {
                int fy = (viewY + y) * frame_scale + j;
                if (fy < 0 || fy >= FRAME_H) continue;
                uint32_t *out = pixels + (size_t)fy * FRAME_W + (viewX + x) * frame_scale;
                for (int i = 0; i < frame_scale; i++) if ((viewX + x) * frame_scale + i >= 0 && (viewX + x) * frame_scale + i < FRAME_W) out[i] = c;
            }
        }
}

/* Show Map View (U6GameWindow.MapView.cs): the map the party is on, each square its tile shrunk to k x k pixels (as big as fits the
   Game View), the party marked with a red cross. */
static int mvX0, mvY0, mvW, mvH; /* Peer: the square round the party Show Map View shows (mvW 0: the whole map) */
void world_map_view_area(int x0, int y0, int w, int h) { mvX0 = x0; mvY0 = y0; mvW = w; mvH = h; }
void world_draw_map_view(uint32_t *pixels, int mark)
{
    if (mapW <= 0 || mapH <= 0) return;
    int ax = mvW > 0 ? mvX0 : 0, ay = mvW > 0 ? mvY0 : 0, aw = mvW > 0 ? mvW : mapW, ah = mvW > 0 ? mvH : mapH;
    int vw = u6View ? viewW : SCREEN_W, vh = u6View ? viewH : SCREEN_H, vx = u6View ? viewX : 0, vy = u6View ? viewY : 0;
    int k = (int)fmin((double)vw * frame_scale / aw, (double)vh * frame_scale / ah);
    if (k < 1) k = 1; if (k > 16 * frame_scale) k = 16 * frame_scale;
    int floorNo = floor_of(player.lift < 0 ? 0 : player.lift);
    const unsigned short *dummy = NULL; (void)dummy;
    int L = vx * frame_scale, T = vy * frame_scale, R = (vx + vw) * frame_scale, B = (vy + vh) * frame_scale;
    for (int y = T; y < B && y < FRAME_H; y++) for (int x = L; x < R && x < FRAME_W; x++) pixels[(size_t)y * FRAME_W + x] = 0xFF000000u;
    int ox = L + ((R - L) - aw * k) / 2, oy = T + ((B - T) - ah * k) / 2;
    for (int cy = 0; cy < ah; cy++)
        for (int cx = 0; cx < aw; cx++)
        {
            int at = (ay + cy) * mapW + ax + cx;
            int tile = floorNo >= 1 && floorNo <= MAX_FLOORS && floors[floorNo] ? floors[floorNo][at] : -1;
            if (tile < 0 && floors[1]) tile = floors[1][at];
            const Picture *t = tile >= 0 ? tile_picture(tile, 0) : NULL;
            for (int y = 0; y < k; y++)
            {
                int py = oy + cy * k + y;
                if (py < T || py >= B || py >= FRAME_H) continue;
                for (int x = 0; x < k; x++)
                {
                    int px = ox + cx * k + x;
                    if (px < L || px >= R || px >= FRAME_W) continue;
                    uint32_t c = !t || t->width <= 0 ? 0xFF000000u : t->pixels[(y * t->height / k < t->height ? y * t->height / k : t->height - 1) * t->width + (x * t->width / k < t->width ? x * t->width / k : t->width - 1)];
                    pixels[(size_t)py * FRAME_W + px] = c | 0xFF000000u;
                }
            }
        }
    if (mark)
    {
        int cx = ox + (int)((floor(player.px / tileW) - ax + 0.5) * k), cy = oy + (int)((floor(player.py / tileH) - ay + 0.5) * k), r = k / 2 > 2 ? k / 2 : 3;
        for (int d = -r; d <= r; d++)
        {
            if (cy + d >= T && cy + d < B && cx >= L && cx < R) pixels[(size_t)(cy + d) * FRAME_W + cx] = 0xFFFF0000u;
            if (cx + d >= L && cx + d < R && cy >= T && cy < B) pixels[(size_t)cy * FRAME_W + cx + d] = 0xFFFF0000u;
        }
    }
}

/* Riding a vehicle with sails (Object Editor > Vehicle: Sails - SailsRefuse). */
int world_riding_sails(void)
{
    Thing *t = rideUid ? thing_by_uid(rideUid) : NULL;
    return t && t->def && cJSON_IsTrue(get(get(object_json_of(t->def->id), "Ride"), "Sails"));
}

void world_draw(uint32_t *pixels, uint32_t ms)
{
    viewClip = u6View; world_draw_inner(pixels, ms); viewClip = 0;
    if (u6View && world_in_dungeon()) { dungeon_draw(pixels, ms); return; } /* Ultima 5: a 3D dungeon, from the party's eyes */
    if (!u6View) return;
    if (cameraHeld || cameraFollow > 0) { sightOn = 0; return; }
    u6_dark_draw(pixels); sight_draw(pixels, ms);
}

/* Ultima 6's darkness over the Game View (lighting.c, Engine/U6Lighting.cs - the Windows Ultima 6 engine's): the cells round
   the view, each 0-4 light from the globes added up, their pixels darkened by the 2 x 2 dither (world pixels, each
   frame_scale x frame_scale on the screen). */
#define U6DARK_MAX 48
static void u6_dark_draw(uint32_t *pixels)
{
    int level = lighting_u6_level();
    if (level <= 0 || tileW <= 0 || tileH <= 0) return;
    int c0 = (int)floor((cameraX + viewX) / tileW) - 1, r0 = (int)floor((cameraY + viewY) / tileH) - 1;
    int cols = (int)ceil(viewW / (double)tileW) + 3, rows = (int)ceil(viewH / (double)tileH) + 3;
    if (cols > U6DARK_MAX) cols = U6DARK_MAX;
    if (rows > U6DARK_MAX) rows = U6DARK_MAX;
    static unsigned char shade[U6DARK_MAX * U6DARK_MAX];
    memset(shade, 0, sizeof shade);
    int partyLight = lighting_u6_spell();
    for (int a = 0; a <= npcCount; a++)
    {
        Actor *who = a == 0 ? &player : actor_of(a);
        if (!who) continue;
        int brightness[3], gives[3];
        if (items_hand_lights(a == 0 ? player.characterId : who->characterId, brightness, gives) <= 0) continue;
        if (a == 0 || items_in_party(who->characterId)) { partyLight = 1; continue; }
        lighting_u6_globe(shade, cols, rows, (int)floor(who->px / tileW) - c0, (int)floor(who->py / tileH) - r0, 3); /* anyone else with a light */
    }
    if (partyLight && level < 8) level = 8;
    const Actor *eye = light_eye();
    lighting_u6_globe(shade, cols, rows, (int)floor(eye->px / tileW) - c0, (int)floor(eye->py / tileH) - r0, level);
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || !t->lit || !t->def || t->def->type != T_LIGHT) continue;
        if (t->x < c0 - 6 || t->y < r0 - 6 || t->x > c0 + cols + 6 || t->y > r0 + rows + 6) continue;
        lighting_u6_globe(shade, cols, rows, t->x - c0, t->y - r0, lighting_u6_object_level(t->def->brightness));
    }
    int x0 = viewX * frame_scale, y0 = viewY * frame_scale, x1 = (viewX + viewW) * frame_scale, y1 = (viewY + viewH) * frame_scale;
    int camX = (int)floor(cameraX), camY = (int)floor(cameraY);
    for (int j = y0; j < y1; j++)
    {
        int wy = camY + j / frame_scale, cy = (int)floor(wy / (double)tileH) - r0;
        if (cy < 0 || cy >= rows) continue;
        for (int i = x0; i < x1; i++)
        {
            int wx = camX + i / frame_scale, cx = (int)floor(wx / (double)tileW) - c0;
            if (cx < 0 || cx >= cols) continue;
            if (lighting_u6_dark(shade[cy * cols + cx], wx, wy)) pixels[j * FRAME_W + i] = 0xFF000000u;
        }
    }
}

/* ---------------- Ultima 6: what the avatar can't see is black (U6GameWindow.U6Sight; Nuvie's boundaryFill) ----------------
   From the avatar's square sight spreads to every square it can pass through; those, and the walls bordering them, are drawn -
   the rest of the view is black. Walls, closed doors and things marked Occludes stop it, and ground that can't be walked on and
   isn't water; windows, open doors and water let it through. Worked out only for the squares round the view, again when the
   avatar's square or the view moves (and four times a second, for doors) - a few hundred squares: nothing for a 68k. */
#define SIGHT_MAX 40
static unsigned char sightSeen[SIGHT_MAX][SIGHT_MAX], sightBlock[SIGHT_MAX][SIGHT_MAX], sightWall[SIGHT_MAX][SIGHT_MAX];
static int sightL, sightT, sightR, sightB, sightPx = -99999, sightPy;
static uint32_t sightAt;

static int sight_wanted(void)
{
    cJSON *los = get(get(get(get(gameJson, "Project"), "Settings"), "Ultima6"), "LineOfSight");
    return u6View && (!cJSON_IsBool(los) || cJSON_IsTrue(los));
}

static int in_sight_window(int x, int y) { return x >= sightL && y >= sightT && x <= sightR && y <= sightB; }

static int blocks_sight(int x, int y)
{
    if (x < 0 || y < 0 || x >= mapW || y >= mapH) return 1;
    if (in_sight_window(x, y) && sightBlock[y - sightT][x - sightL]) return 1;
    int i = y * mapW + x;
    if (sightRule && sightRule[i] == 1) return 1; /* Tile Properties > Sight: always blocks (a forest) */
    if (sightRule && sightRule[i] == 2) return 0; /* never blocks (bars, a fence) */
    int rules = overlay && overlay[i] >= 0 ? overlay[i] : floors[1] ? floors[1][i] : -1;
    return rules >= 0 && !walkable[i] && !water[i];
}

/* Bresenham's line from the eye: nothing that stops sight on the squares between (the ends not counted), no slipping between two
   blockers that meet at a corner (U6GameWindow.U6Sight.cs SightRayReaches) */
static int sight_ray_reaches(int x0, int y0, int x1, int y1)
{
    int dx = abs(x1 - x0), dy = -abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1, err = dx + dy, x = x0, y = y0;
    for (;;)
    {
        int e2 = 2 * err, qx = x, qy = y;
        if (e2 >= dy) { err += dy; x += sx; }
        if (e2 <= dx) { err += dx; y += sy; }
        if (x != qx && y != qy && blocks_sight(x, qy) && blocks_sight(qx, y)) return 0;
        if (x == x1 && y == y1) return 1;
        if (blocks_sight(x, y)) return 0;
    }
}

/* Whether a thing on the way stops it: its squares as sight_update's blockers (what Windows' SightBlockers has). */
static int thing_on_cell_stops(const Thing *const *list, int n, int x, int y)
{
    int upx = tileW / UNIT > 0 ? tileW / UNIT : 1, upy = tileH / UNIT > 0 ? tileH / UNIT : 1;
    for (int i = 0; i < n; i++)
    {
        const Thing *th = list[i];
        if (th->body < 0) { if (th->x == x && th->y == y) return 1; continue; }
        const Body *bd = &bodies[th->body];
        int r = bd->left + (bd->width > 0 ? bd->width : 1), b = bd->top + (bd->depth > 0 ? bd->depth : 1);
        if (bd->left < (x + 1) * upx && r > x * upx && bd->top < (y + 1) * upy && b > y * upy) return 1;
    }
    return 0;
}

/* Ultima 6: nothing between two squares that stops sight (sound 1: a sound) - forest, mountains, walls, closed doors, what Occludes;
   anywhere on the map (Windows' SightLineClear). */
int world_ground_clear(int x0, int y0, int x1, int y1, int sound)
{
    int dx = abs(x1 - x0), dy = -abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1, err = dx + dy, x = x0, y = y0, n = 0;
    static const Thing *stops[128];
    if (dx <= 1 && dy >= -1) return 1; /* side by side */
    for (int k = 0; k < thingCount && n < 128; k++)
    {
        const Thing *th = &things[k];
        if (th->gone || !th->def || th->z >= base_lift(2)) continue;
        if (th->x < (x0 < x1 ? x0 : x1) - 4 || th->x > (x0 > x1 ? x0 : x1) + 4 || th->y < (y0 < y1 ? y0 : y1) - 4 || th->y > (y0 > y1 ? y0 : y1) + 4) continue;
        if (th->def->type == T_WINDOW || !(th->def->occludes || th->def->type == T_WALL || (th->def->type == T_DOOR && !th->open))) continue;
        if (sound && th->def->soundPasses) continue;
        stops[n++] = th;
    }
    for (;;)
    {
        int e2 = 2 * err, i, rules;
        if (e2 >= dy) { err += dy; x += sx; }
        if (e2 <= dx) { err += dx; y += sy; }
        if (x == x1 && y == y1) return 1;
        if (x < 0 || y < 0 || x >= mapW || y >= mapH) return 0;
        if (n && thing_on_cell_stops(stops, n, x, y)) return 0;
        i = y * mapW + x;
        if (sightRule && sightRule[i] == 2) continue;
        rules = overlay && overlay[i] >= 0 ? overlay[i] : floors[1] ? floors[1][i] : -1;
        if (!(sightRule && sightRule[i] == 1) && !(rules >= 0 && !walkable[i] && !water[i])) continue;
        if (sound && groundSound && groundSound[i]) continue;
        return 0;
    }
}

/* Nothing that stops sight on the squares between two squares, the ends not counted - Drop and Move throw nothing through a
   wall (Nuvie MapWindow::can_drop_or_move_obj's lineTest; Windows U6GameWindow.U6Sight.cs SightLineClear, IIgs linetest.s). */
int world_sight_line_clear(int x0, int y0, int x1, int y1)
{
    int dx = abs(x1 - x0), dy = -abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1, err = dx + dy, x = x0, y = y0;
    if (x0 == x1 && y0 == y1) return 1;
    for (;;)
    {
        int e2 = 2 * err;
        if (e2 >= dy) { err += dy; x += sx; }
        if (e2 <= dx) { err += dx; y += sy; }
        if (x == x1 && y == y1) return 1;
        if (blocks_sight(x, y)) return 0;
    }
}

static void sight_update(uint32_t ms)
{
    int px, py, pf;
    world_player_cell(&px, &py, &pf);
    if (cameraFollow > 0 && actor_of(cameraFollow)) world_actor_cell(cameraFollow, &px, &py, &pf); /* Camera Follows: seen from them */
    int l = (int)floor((cameraX + viewX) / tileW) - 1, t = (int)floor((cameraY + viewY) / tileH) - 1;
    int r = (int)ceil((cameraX + viewX + viewW) / tileW) + 1, b = (int)ceil((cameraY + viewY + viewH) / tileH) + 1;
    if (r - l >= SIGHT_MAX) r = l + SIGHT_MAX - 1;
    if (b - t >= SIGHT_MAX) b = t + SIGHT_MAX - 1;
    if (px == sightPx && py == sightPy && l == sightL && t == sightT && r == sightR && b == sightB && ms - sightAt < 250) return;
    sightPx = px; sightPy = py; sightL = l; sightT = t; sightR = r; sightB = b; sightAt = ms;
    memset(sightBlock, 0, sizeof sightBlock); memset(sightWall, 0, sizeof sightWall); memset(sightSeen, 0, sizeof sightSeen);
    int upx = tileW / UNIT > 0 ? tileW / UNIT : 1, upy = tileH / UNIT > 0 ? tileH / UNIT : 1;
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *th = &things[i];
        if (th->gone || !th->def || th->z >= base_lift(2)) continue;
        int type = th->def->type, wall = type == T_WALL || type == T_DOOR || type == T_WINDOW;
        int blocks = th->def->occludes || type == T_WALL || (type == T_DOOR && !th->open);
        if (!wall && (!blocks || type == T_WINDOW)) continue;
        if (th->x < l - 4 || th->x > r + 4 || th->y < t - 4 || th->y > b + 4) continue;
        if (blocks && type != T_WINDOW)
        {
            if (th->body >= 0)
            {
                const Body *bd = &bodies[th->body];
                for (int ux = bd->left; ux < bd->left + (bd->width > 0 ? bd->width : 1); ux++)
                    for (int uy = bd->top; uy < bd->top + (bd->depth > 0 ? bd->depth : 1); uy++)
                    {
                        int cx = (int)floor(ux / (double)upx), cy = (int)floor(uy / (double)upy);
                        if (in_sight_window(cx, cy)) sightBlock[cy - t][cx - l] = 1;
                    }
            }
            else if (in_sight_window(th->x, th->y)) sightBlock[th->y - t][th->x - l] = 1;
        }
        if (wall && in_sight_window(th->x, th->y)) sightWall[th->y - t][th->x - l] = 1; /* the square its picture stands on: never black */
    }
    /* spread from the avatar's square, the four ways; a wall is seen, not seen through */
    static short queue[SIGHT_MAX * SIGHT_MAX][2];
    int head = 0, tail = 0;
    if (!in_sight_window(px, py)) return;
    sightSeen[py - t][px - l] = 1; queue[tail][0] = (short)px; queue[tail][1] = (short)py; tail++;
    static const int D4[4][2] = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } };
    while (head < tail)
    {
        int x = queue[head][0], y = queue[head][1]; head++;
        if ((x != px || y != py) && blocks_sight(x, y)) continue;
        for (int k = 0; k < 4; k++)
        {
            int nx = x + D4[k][0], ny = y + D4[k][1];
            if (!in_sight_window(nx, ny) || sightSeen[ny - t][nx - l]) continue;
            sightSeen[ny - t][nx - l] = 1;
            queue[tail][0] = (short)nx; queue[tail][1] = (short)ny; tail++;
        }
    }
    /* true line of sight (U6GameWindow.U6Sight.cs SightRayReaches - b1050): reached is not enough, a straight line from the eye
       must get there too - else a gap anywhere in the view showed everything behind it */
    for (int y = t; y <= b; y++)
        for (int x = l; x <= r; x++)
            if (sightSeen[y - t][x - l] && (x != px || y != py) && !sight_ray_reaches(px, py, x, y)) sightSeen[y - t][x - l] = 0;
    /* walls at a corner of what is seen show too (a room's corners) */
    static const int DD[4][2] = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } };
    for (int y = t; y <= b; y++)
        for (int x = l; x <= r; x++)
        {
            if (sightSeen[y - t][x - l] != 1 || ((x != px || y != py) && blocks_sight(x, y))) continue;
            for (int k = 0; k < 4; k++)
            {
                int nx = x + DD[k][0], ny = y + DD[k][1];
                if (in_sight_window(nx, ny) && !sightSeen[ny - t][nx - l] && blocks_sight(nx, ny)) sightSeen[ny - t][nx - l] = 2; /* 2: added here, not spread from */
            }
        }
}

/* A square black on the screen, inside the Game View. */
static void sight_black_square(uint32_t *pixels, int x, int y)
{
    int x0 = viewX * frame_scale, y0 = viewY * frame_scale, x1 = (viewX + viewW) * frame_scale, y1 = (viewY + viewH) * frame_scale;
    int sx = (int)floor(x * tileW - cameraX) * frame_scale, sy = (int)floor(y * tileH - cameraY) * frame_scale;
    int ex = sx + tileW * frame_scale, ey = sy + tileH * frame_scale;
    if (sx < x0) sx = x0;
    if (sy < y0) sy = y0;
    if (ex > x1) ex = x1;
    if (ey > y1) ey = y1;
#ifdef GPU_WORLD
    if (gpuWorld) { platform_gpu_fill(sx, sy, ex, ey, 0xFF000000u); return; } /* over the ground, under what stands on it */
#endif
    for (int j = sy; j < ey; j++) for (int i = sx; i < ex; i++) pixels[j * FRAME_W + i] = 0xFF000000u;
}

static void sight_draw(uint32_t *pixels, uint32_t ms)
{
    sightOn = sight_wanted();
    if (!sightOn) return;
    sight_update(ms);
    for (int y = sightT; y <= sightB; y++)
        for (int x = sightL; x <= sightR; x++)
            if (!sightSeen[y - sightT][x - sightL] && !sightWall[y - sightT][x - sightL]) sight_black_square(pixels, x, y);
}

/* After the ground, before what stands on it: the walls of what isn't seen keep their ground black - the wall is drawn over it,
   and nothing of the room behind shows through the wall picture's clear parts (issues.odt 2026-12-19; Windows _sightGroundShade,
   IIgs CoverTab bit 2). */
static void sight_wall_ground(uint32_t *pixels)
{
    if (!sightOn) return;
    for (int y = sightT; y <= sightB; y++)
        for (int x = sightL; x <= sightR; x++)
            if (sightWall[y - sightT][x - sightL] && !sightSeen[y - sightT][x - sightL]) sight_black_square(pixels, x, y);
}

/* Can the avatar see this square now (Look, a click: what's black is "nothing")? */
int world_square_seen(int x, int y)
{
    if (!sightOn || !in_sight_window(x, y)) return 1;
    return sightSeen[y - sightT][x - sightL] || sightWall[y - sightT][x - sightL];
}
static void world_draw_inner(uint32_t *pixels, uint32_t ms)
{
    shade_update();
    double w = mapW * tileW, h = mapH * tileH, cx = floor(cameraX), cy = floor(cameraY);
    int ax0 = 0, ax1 = 0, ay0 = 0, ay1 = 0; double shiftX = 0, shiftY = 0;
    if (wraps && w > SCREEN_W) { if (cx < 0) { ax1 = (int)-cx; shiftX = w; } else if (cx + SCREEN_W > w) { ax0 = (int)(w - cx); ax1 = SCREEN_W; shiftX = -w; } }
    if (wraps && h > SCREEN_H) { if (cy < 0) { ay1 = (int)-cy; shiftY = h; } else if (cy + SCREEN_H > h) { ay0 = (int)(h - cy); ay1 = SCREEN_H; shiftY = -h; } }
#ifdef GPU_WORLD
    int across0 = ax1 <= ax0 && ay1 <= ay0;
    overGpu = across0 && !gpuNever && !world_in_dungeon() && !u8_flipping() && platform_gpu_ok();
    if (overGpu) { gpuWorld = 1; draw_world_once(pixels, ms); return; }
    platform_gpu_off();
#endif
    if (ax1 <= ax0 && ay1 <= ay0) { draw_world_once(pixels, ms); return; }
    static uint32_t *across; /* the gaps, drawn first (the world's own drawing last: what's clicked and outlined is its) */
    if (!across) across = (uint32_t *)malloc(sizeof(uint32_t) * FRAME_PIXELS);
    static uint32_t *scratch;
    if (!scratch) scratch = (uint32_t *)malloc(sizeof(uint32_t) * FRAME_PIXELS);
    if (!across || !scratch) { draw_world_once(pixels, ms); return; }
    double keepX = cameraX, keepY = cameraY;
    struct { int x0, x1, y0, y1; double sx, sy; } gaps[3] = {
        { ax0, ax1, 0, SCREEN_H, shiftX, 0 },          /* across */
        { 0, SCREEN_W, ay0, ay1, 0, shiftY },          /* up or down */
        { ax0, ax1, ay0, ay1, shiftX, shiftY } };      /* the corner */
    for (int g = 0; g < 3; g++)
    {
        if (gaps[g].x1 <= gaps[g].x0 || gaps[g].y1 <= gaps[g].y0) continue;
        cameraX = keepX + gaps[g].sx; cameraY = keepY + gaps[g].sy;
        draw_world_once(scratch, ms);
        for (int y = gaps[g].y0 * frame_scale; y < gaps[g].y1 * frame_scale; y++) memcpy(across + y * FRAME_W + gaps[g].x0 * frame_scale, scratch + y * FRAME_W + gaps[g].x0 * frame_scale, sizeof(uint32_t) * (size_t)((gaps[g].x1 - gaps[g].x0) * frame_scale));
    }
    cameraX = keepX; cameraY = keepY;
    draw_world_once(pixels, ms);
    for (int g = 0; g < 3; g++)
        for (int y = gaps[g].y0 * frame_scale; y < gaps[g].y1 * frame_scale; y++)
            if (gaps[g].x1 > gaps[g].x0) memcpy(pixels + y * FRAME_W + gaps[g].x0 * frame_scale, across + y * FRAME_W + gaps[g].x0 * frame_scale, sizeof(uint32_t) * (size_t)((gaps[g].x1 - gaps[g].x0) * frame_scale));
    screen = pixels;
}

/* A picture with x and y swapped (Exult's reflected frames), kept once made. */
static const Picture *swapped_picture(const Picture *p)
{
    static struct { const Picture *from; Picture *to; } made[64];
    static int madeCount;
    for (int i = 0; i < madeCount; i++) if (made[i].from == p) return made[i].to;
    if (madeCount >= 64) return p;
    Picture *q = (Picture *)calloc(1, sizeof(Picture));
    q->width = p->height; q->height = p->width; q->opaque = p->opaque;
    q->pixels = (uint32_t *)malloc((size_t)q->width * (size_t)q->height * 4);
    for (int y = 0; y < p->height; y++)
        for (int x = 0; x < p->width; x++) q->pixels[(size_t)x * (size_t)q->width + y] = p->pixels[(size_t)y * (size_t)p->width + x];
    made[madeCount].from = p; made[madeCount].to = q; madeCount++;
    return q;
}

/* Exult's Actor::paint_weapon (GameTestWindow.WeaponInHand): the frame a character shows gives the hand and which weapon frame; the weapon frame is drawn with its grip on the hand, over the body or behind it. */
static void draw_weapon_in_hand(const Actor *a, const Sprite *body, uint32_t at, const Picture *bodyPic, int x, int y, int w, int h, int band, double depth, int *count)
{
    if (a->characterId < 0 || vitals_dead(a->characterId)) return;
    cJSON *weapon = items_weapon(a->characterId, NULL), *link = get(get(weapon, "Weapon"), "InHandSprite");
    const Sprite *held = weapon && link ? link_of(link) : NULL;
    if (!held || !held->frameCount || !body || !body->frameCount) return;
    int index = sprite_frame_at(body, at);
    if (index < 0 || index >= body->frameCount) return;
    const Frame *frame = &body->frames[index];
    if (frame->handX < 0 || frame->handY < 0) return; /* no weapon in this frame */
    cJSON *settings = get(get(get(gameJson, "Project"), "Settings"), "WeaponInHand"), *wset = get(weapon, "Weapon");
    const char *pose = a->shownPose >= 0 ? a->poses[a->shownPose].name : "";
    int attacking = pose[0] && (!strcmp(pose, str(wset, "AttackPose")) || !strcmp(pose, str(wset, "ShootPose")) || !strcmp(pose, "Attacking Melee") || !strcmp(pose, "Shooting") || !strcmp(pose, "Attack"));
    static const int WIN_DIR[8] = { 0, 1, 2, 3, 4, 5, 6, 7 }; /* SpriteDirection: north, clockwise */
    int weaponFrame, mirrored = 0;
    if (!flag(settings, "Smooth"))
    {
        mirrored = a->facing == DIR_E || a->facing == DIR_W;
        if (frame->weaponFrame >= 0) weaponFrame = frame->weaponFrame;
        else if (!attacking) weaponFrame = 0;
        else { int phase = index * 3 / (body->frameCount > 0 ? body->frameCount : 1); weaponFrame = 3 - (phase < 2 ? phase : 2); }
    }
    else
    {
        int swing = num(settings, "SwingFrames", 3);
        if (swing < 1) swing = 1; else if (swing > 8) swing = 8;
        int first = WIN_DIR[a->facing & 7] * (1 + swing);
        if (frame->weaponFrame >= 0) weaponFrame = frame->weaponFrame;
        else if (!attacking) weaponFrame = first;
        else { int k = index * swing / (body->frameCount > 0 ? body->frameCount : 1); weaponFrame = first + 1 + (k < swing - 1 ? k : swing - 1); }
    }
    if (weaponFrame < 0) weaponFrame = 0;
    if (weaponFrame >= held->frameCount) weaponFrame = held->frameCount - 1;
    const Frame *hf = &held->frames[weaponFrame];
    const Picture *wp = frame_picture(hf);
    if (!wp) return;
    double scale = fmin((double)w / bodyPic->width, (double)h / bodyPic->height);
    double handX = x + (w - bodyPic->width * scale) / 2 + frame->handX * scale, handY = y + (h - bodyPic->height * scale) / 2 + frame->handY * scale;
    double gripX = (hf->gripX >= 0 ? hf->gripX : wp->width / 2.0) * scale, gripY = (hf->gripY >= 0 ? hf->gripY : wp->height / 2.0) * scale;
    const Picture *shown = mirrored ? swapped_picture(wp) : wp;
    if (mirrored) { double t = gripX; gripX = gripY; gripY = t; }
    Drawn *d = add_drawn(band, depth + (frame->weaponBehind ? -0.25 : 0.25), shown, (int)floor(handX - gripX + 0.5), (int)floor(handY - gripY + 0.5), (int)(shown->width * scale + 0.5), (int)(shown->height * scale + 0.5), count);
    if (d) d->order = 1 << 30;
}

/* Doors moving (GameTestWindow.Doors): their look takes its time; whether they're open changes at once, as Exult's. */
typedef struct DoorMove { int uid, opening, backwards; const Sprite *sprite; double durationMs, elapsedMs; } DoorMove;
static DoorMove doorMoves[16];
static int doorMoveCount;

static const DoorMove *door_move_of(int uid)
{
    for (int i = 0; i < doorMoveCount; i++) if (doorMoves[i].uid == uid) return &doorMoves[i];
    return NULL;
}

static void door_move_start(const Thing *t, int opening)
{
    if (u8View) return; /* Ultima 8: no door motion - open or closed at once */
    const ObjectDef *d = t->def;
    for (int i = 0; i < doorMoveCount; i++) if (doorMoves[i].uid == t->uid) doorMoves[i--] = doorMoves[--doorMoveCount];
    if (d->doorOpening == 0 || doorMoveCount >= 16) return;
    const Sprite *sprite = NULL;
    int backwards = 0;
    if (d->doorOpening == 1)
    {
        if (!opening && d->closingSprite && d->closingSprite->frameCount) sprite = d->closingSprite;
        else if (d->openingSprite && d->openingSprite->frameCount) { sprite = d->openingSprite; backwards = !opening; }
    }
    else if (d->own && d->own->frameCount) sprite = d->own;
    if (!sprite) return;
    double ms = 0;
    if (d->doorOpening == 1) for (int f = 0; f < sprite->frameCount; f++) ms += sprite->frames[f].ms;
    else ms = d->motionMs > 50 ? d->motionMs : 50;
    doorMoves[doorMoveCount++] = (DoorMove){ t->uid, opening, backwards, sprite, ms > 1 ? ms : 1, 0 };
}

static double selfOpeningCheckMs;
static struct { int uid; double awayMs; } doorsAlone[64];
static int doorsAloneCount;

/* Each frame: moving doors a step on; those that open by themselves, four times a second. */
static void doors_update(double ms)
{
    for (int i = 0; i < doorMoveCount; i++) if ((doorMoves[i].elapsedMs += ms) >= doorMoves[i].durationMs) doorMoves[i--] = doorMoves[--doorMoveCount];
    if ((selfOpeningCheckMs += ms) < 250) return;
    double step = selfOpeningCheckMs;
    selfOpeningCheckMs = 0;
    for (int i = 0; i < thingCount; i++)
    {
        Thing *t = &things[i];
        if (t->gone || !t->def || t->def->type != T_DOOR || !t->def->opensByItself) continue;
        int near = 0, floor = floor_of(t->z), reach = t->def->opensWithin > 0 ? t->def->opensWithin : 0;
        for (int k = 0; k <= npcCount && !near; k++)
        {
            int ax, ay, af;
            if (world_actor_gone(k) || vitals_dead(world_actor_character(k))) continue;
            world_actor_cell(k, &ax, &ay, &af);
            near = af == floor && abs(ax - t->x) <= reach && abs(ay - t->y) <= reach;
        }
        int slot = -1;
        for (int k = 0; k < doorsAloneCount; k++) if (doorsAlone[k].uid == t->uid) slot = k;
        if (near)
        {
            if (slot >= 0) doorsAlone[slot] = doorsAlone[--doorsAloneCount];
            if (!t->open && !t->locked) { door_set_open(t, 1); world_sound_at_thing(t->def->doorOpenSound, t->uid); }
            continue;
        }
        if (!t->open) continue;
        if (slot < 0) { if (doorsAloneCount >= 64) continue; slot = doorsAloneCount++; doorsAlone[slot].uid = t->uid; doorsAlone[slot].awayMs = 0; }
        if ((doorsAlone[slot].awayMs += step) >= t->def->staysOpenMs && world_door_close(t->uid))
        {
            world_sound_at_thing(t->def->doorCloseSound, t->uid);
            doorsAlone[slot] = doorsAlone[--doorsAloneCount];
        }
    }
}

/* ---------------- The Ultima 8 view (U8ProjectionCanvas) ---------------- */

enum { P_THING, P_CHAR, P_CELL, P_CENTER, P_SCREEN, P_ATTACHED };

/* SetU8Anchor: a sprite's Origin (Sprite Editor) as the point of its box that stands on the map point - the picture fitted into
   the box (keeping its shape, centred) as it is drawn. No Origin: none (it stands on its bottom-middle). */
static void u8_sprite_hot(Drawn *d, const Sprite *s)
{
    if (!d || !s || (s->originX == 0 && s->originY == 0) || !s->frameCount || d->w <= 0 || d->h <= 0) return;
    const Picture *first = frame_picture(&s->frames[0]);
    if (!first || first->width <= 0 || first->height <= 0) return;
    double scale = fmin((double)d->w / first->width, (double)d->h / first->height);
    d->hasHot = 1;
    d->hotX = (d->w - first->width * scale) / 2 + s->originX * scale;
    d->hotY = (d->h - first->height * scale) / 2 + s->originY * scale;
}

/* FitToFrame: a character's frame stands on its own stand point (Sprite Editor), else on its sprite's Origin. */
static void u8_frame_hot(Drawn *d, const Sprite *s, uint32_t at)
{
    if (!d || !s || !s->frameCount) return;
    int f = sprite_frame_at(s, at);
    if (f < 0 || f >= s->frameCount) f = 0;
    if (s->frames[f].anchorX >= 0 && s->frames[f].anchorY >= 0) { d->hasHot = 1; d->hotX = s->frames[f].anchorX; d->hotY = s->frames[f].anchorY; return; }
    u8_sprite_hot(d, s);
}

/* Ultima 8: a box laid out on the map (as the Ultima 7 engine does) to where it is drawn on the screen - a character's (feet
   on its point) or by its middle. */
static void u8_box(int place, double x, double y, int w, int h, int *sx, int *sy)
{
    double px, py;
    if (place == P_CENTER) { double mx = x + w / 2.0, my = y + h / 2.0; px = u8_sx(mx, my) - w / 2.0; py = u8_sy(mx, my) - h / 2.0; }
    else { double ax = x + w / 2.0, ay = y + h - tileW / 2.0; px = u8_sx(ax, ay) - w / 2.0; py = u8_sy(ax, ay) - h; }
    *sx = (int)floor(px - cameraX); *sy = (int)floor(py - cameraY);
}

/* Where a character (actor >= 0) or a thing (uid) was drawn in the last frame, on the screen; 0: not drawn. */
static int drawn_rect_of(int actor, int uid, int *x, int *y, int *w, int *h)
{
    for (int i = 0; i < drawnCount; i++)
    {
        const Drawn *d = &drawn[i];
        if (actor >= 0 ? d->actor != actor : d->thing != uid) continue;
        *x = d->x; *y = d->y; *w = d->w; *h = d->h;
        return 1;
    }
    return 0;
}

/* PlaceIn: every picture from where the Ultima 7 engine would put it on the map to where it is drawn in the diamond view, the camera
   (on the screen) taken off; what can't be seen is dropped. Returns the new count. */
static int u8_place(int count, double camX, double camY)
{
    double cell = tileW;
    for (int pass = 0; pass < 2; pass++)
        for (int i = 0; i < count; i++)
        {
            Drawn *d = &drawn[i];
            if ((d->place == P_ATTACHED) != (pass == 1)) continue;
            double sx, sy;
            if (d->place == P_ATTACHED)
            {
                const Drawn *body = d->attachTo >= 0 && d->attachTo < count ? &drawn[d->attachTo] : NULL;
                if (!body) { d->picture = NULL; continue; }
                d->x = body->x + (int)d->hotX; d->y = body->y + (int)d->hotY; /* by the body as it is drawn */
                continue;
            }
            if (d->place == P_SCREEN) { sx = d->x; sy = d->y; }
            else if (d->place == P_CENTER) { double mx = d->x + d->w / 2.0, my = d->y + d->h / 2.0; sx = u8_sx(mx, my) - d->w / 2.0; sy = u8_sy(mx, my) - d->h / 2.0; }
            else
            {
                double ax = d->x + d->w / 2.0, ay = d->y + d->h;
                if (d->place == P_THING) ax += cell / 2;             /* the nearest corner of its cell */
                else if (d->place == P_CHAR) ay -= cell / 2;         /* its feet's own point */
                else if (d->place == P_CELL) { ax = d->x + cell; ay = d->y + cell; } /* its cell's nearest corner */
                double px = u8_sx(ax, ay), py = u8_sy(ax, ay);
                if (d->hasHot) { sx = px - d->hotX; sy = py - d->hotY; }
                else { sx = px - d->w / 2.0; sy = py - d->h; }
            }
            d->x = (int)floor(sx - camX); d->y = (int)floor(sy - camY);
        }
    /* what's off the screen goes (the slabs' and walls' order was settled on the map already) */
    int n = 0;
    for (int i = 0; i < count; i++)
    {
        Drawn *d = &drawn[i];
        if (!d->picture || d->x + d->w < 0 || d->y + d->h < 0 || d->x > SCREEN_W || d->y > SCREEN_H) continue;
        if (n != i) drawn[n] = *d;
        n++;
    }
    return n;
}

/* The ground in the diamond view (U8GameWindow.Tiles): each cell's diamond (its tile under it first), back to front. */
static void u8_ground(uint32_t ms, double camX, double camY)
{
    if (!floors[1]) return;
    int t = tileW;
    int s0 = (int)floor(camY * 2 / t) - 2, s1 = (int)ceil((camY + SCREEN_H) * 2 / t) + 1;
    int d0 = (int)floor((camX - u8OriginX) / t) - 2, d1 = (int)ceil((camX + SCREEN_W - u8OriginX) / t) + 2;
    for (int s = s0 < 0 ? 0 : s0; s <= s1 && s <= mapW + mapH - 2; s++)
        for (int dd = d0; dd <= d1; dd++)
        {
            if (((s + dd) & 1) != 0) continue;
            int x = (s + dd) / 2, y = (s - dd) / 2;
            if (x < 0 || y < 0 || x >= mapW || y >= mapH) continue;
            int left = (int)floor((x - y) * t + u8OriginX - t - camX), top = (int)floor((x + y) * t / 2.0 - camY);
            if (underTile && underTile[y * mapW + x] >= 0) blit_box(tile_picture(underTile[y * mapW + x], ms), left, top, 2 * t, t);
            blit_box(tile_picture(floors[1][y * mapW + x], ms), left, top, 2 * t, t);
        }
}

/* The map cells the screen can show (the view back on the map), a few more south for what stands high. */
static void u8_cells_seen(double camX, double camY, int *x0, int *y0, int *x1, int *y1)
{
    double a0 = camX - u8OriginX, a1 = camX + SCREEN_W - u8OriginX, b0 = 2 * camY, b1 = 2 * (camY + SCREEN_H);
    *x0 = (int)floor((a0 + b0) / 2 / tileW) - 1; *x1 = (int)floor((a1 + b1) / 2 / tileW) + 1;
    *y0 = (int)floor((b0 - a1) / 2 / tileH) - 1; *y1 = (int)floor((b1 - a0) / 2 / tileH) + 1;
}

#ifdef GPU_WORLD
double worldDrawMs[6]; static double worldMark; /* testing: the ground, the floors above, things, people, their order, the pictures (main.c prints them) */
#define WORLD_MARK(k) { double t_ = platform_ms_precise(); worldDrawMs[k] += t_ - worldMark; worldMark = t_; }
#else
#define WORLD_MARK(k)
#endif
/* ---- Character Kit trail creatures (b1174 - Windows U6GameWindow.Kit.cs, the IIgs's creature.s): a leader whose body follows the
   path it took, like the Snake game - its pieces' pictures by their neighbours (straights, corners, the tail by the side it joins),
   the head facing away from its neck. Built from each placed character's Kit (Character Editor / Tools > Character Kits). ---- */
static void kit_fire(int npc, int trigger, int value);
static void kit_rotate(int ox, int oy, int facing, int *rx, int *ry);
typedef struct Creature { int npc, len, n, laid, hx, hy, cx[16], cy[16]; const Sprite *look[18]; int parts, partActor[8], partMove[8], partOx[8], partOy[8], partToLeader[8], lastFacing; } Creature;
static Creature creatures[16]; static uint32_t creatureBite[16]; static int creatureCount; static const Actor *creaturesFor; static int creaturesForCount;
static const Sprite *kit_look(cJSON *looks, const char *name)
{
    cJSON *l = get(looks, name);
    const char *g = str(l, "SpriteGroup"), *n = str(l, "SpriteName");
    return n && *n ? sprite_find(g ? g : "", n) : NULL;
}
static void creatures_build(void)
{
    creatureCount = 0; creaturesFor = npcs; creaturesForCount = npcCount;
    static const char *names[18] = { "HeadNorth", "HeadEast", "HeadSouth", "HeadWest", "AttackNorth", "AttackEast", "AttackSouth", "AttackWest",
        "TailNorth", "TailEast", "TailSouth", "TailWest", "StraightVertical", "StraightHorizontal", "CornerNorthEast", "CornerNorthWest", "CornerSouthEast", "CornerSouthWest" };
    for (int i = 0; i < npcCount && creatureCount < 16; i++)
    {
        cJSON *c = NULL, *o;
        cJSON_ArrayForEach(o, get(get(get(gameJson, "Project"), "Characters"), "Characters")) if (num(o, "Id", -2) == npcs[i].characterId) { c = o; break; }
        cJSON *kit = get(c, "Kit");
        if (!kit || !cJSON_IsTrue(get(kit, "Enabled")) || num(kit, "TrailLength", 0) <= 0) continue;
        Creature *k = &creatures[creatureCount++];
        memset(k, 0, sizeof *k);
        kit_fire(i, 0, -1); /* When it appears */
        k->npc = i; k->len = (int)num(kit, "TrailLength", 0); if (k->len > 16) k->len = 16;
        cJSON *looks = get(kit, "TrailLooks");
        for (int j = 0; j < 18; j++) k->look[j] = kit_look(looks, names[j]);
        /* its glued parts (b1181 - Windows AddKitPart): each its character, beside the leader at its place (turned the way it faces) */
        cJSON *pk;
        int lx = (int)floor(npcs[i].px / tileW), ly = (int)floor(npcs[i].py / tileH), lf = npcs[i].lift / 8;
        cJSON_ArrayForEach(pk, get(kit, "PartKinds"))
        {
            int move = (int)num(pk, "Movement", 1); /* 0 follows the trail, 1 stays beside, 2 free, 3 does not move */
            if (move == 0 || k->parts >= 8) continue;
            cJSON *pc = NULL, *o;
            cJSON_ArrayForEach(o, get(get(get(gameJson, "Project"), "Characters"), "Characters")) if (num(o, "Id", -2) == num(pk, "CharacterId", -1)) { pc = o; break; }
            if (!pc) continue;
            int ox = (int)num(pk, "OffsetX", 1), oy = (int)num(pk, "OffsetY", 0), rx, ry;
            kit_rotate(ox, oy, npcs[i].facing, &rx, &ry);
            int actor = world_add_actor(pc, lx + rx, ly + ry, lf < 1 ? 1 : lf);
            if (actor < 0) continue;
            k = &creatures[creatureCount - 1]; /* (npcs moved: the creature is where it was - its index kept) */
            k->partActor[k->parts] = actor; k->partMove[k->parts] = move; k->partOx[k->parts] = ox; k->partOy[k->parts] = oy;
            k->partToLeader[k->parts] = (int)num(pk, "DamageToLeader", 100);
            k->parts++;
        }
        k->lastFacing = npcs[i].facing;
    }
    creaturesFor = npcs; creaturesForCount = npcCount; /* (its parts joined the list: not a new map) */
}
/* a part's place turned with the leader: the Kit canvas shows it facing south */
static void kit_rotate(int ox, int oy, int facing, int *rx, int *ry)
{
    switch (facing) { case DIR_N: *rx = -ox; *ry = -oy; break; case DIR_E: *rx = -oy; *ry = ox; break; case DIR_W: *rx = oy; *ry = -ox; break; default: *rx = ox; *ry = oy; }
}
/* a part's character hurt: its share to its leader, its own hit points kept unless it has them (Windows KitPartWounded) */
static int kit_part_owner(int characterId, int *share)
{
    for (int i = 0; i < creatureCount; i++)
        for (int p = 0; p < creatures[i].parts; p++)
            if (world_actor_character(creatures[i].partActor[p]) == characterId) { *share = creatures[i].partToLeader[p]; return creatures[i].npc; }
    return -1;
}
static int creature_of(int npc) { for (int i = 0; i < creatureCount; i++) if (creatures[i].npc == npc) return i; return -1; }
/* ---- its event pages (b1179 - Windows U6GameWindow.Kit.cs KitFire): a trigger (KitTrigger: 0 Create, 1 Each turn, 2 On killed, 5 On hit,
   6 On health below, 7 On sees target, 8 On loses target, 9 On strikes, 11 On stuck, 14/15 ailment gained/cured, 16 On healed,
   17 On protected), then its commands run as the creature ---- */
static cJSON *kit_of_character(int characterId)
{
    cJSON *o;
    cJSON_ArrayForEach(o, get(get(get(gameJson, "Project"), "Characters"), "Characters")) if (num(o, "Id", -2) == characterId) return get(o, "Kit");
    return NULL;
}
static int kitFiring;
static void kit_fire(int npc, int trigger, int value)
{
    if (npc < 0 || npc >= npcCount || kitFiring > 4) return;
    cJSON *kit = kit_of_character(npcs[npc].characterId), *page;
    if (!kit || !cJSON_IsTrue(get(kit, "Enabled"))) return;
    cJSON_ArrayForEach(page, get(kit, "Events"))
    {
        if (num(page, "Trigger", -1) != trigger || num(page, "Part", -1) != -1) continue;
        if (trigger == 6 && value >= 0 && value != num(page, "Value", 50)) continue; /* (On health below: the page whose line was crossed) */
        cJSON *cmds = get(page, "Commands");
        if (!cmds || !cJSON_GetArraySize(cmds)) continue;
        kitFiring++;
        events_run_commands(cmds, npc + 1);
        kitFiring--;
    }
}
void world_kit_fire_character(int characterId, int trigger)
{
    for (int i = 0; i < npcCount; i++) if (npcs[i].characterId == characterId) { kit_fire(i, trigger, -1); return; }
}
void world_kit_hp_changed(int characterId, int before, int after)
{
    int share = 100, owner = after < before ? kit_part_owner(characterId, &share) : -1;
    if (owner >= 0 && !kitFiring) /* a glued part hit: its share to its leader (b1181) */
    {
        int leaderId = npcs[owner].characterId, lhp = 0;
        if (vitals_hp(leaderId, &lhp)) { kitFiring++; vitals_damage(leaderId, (before - after) * share / 100, "its part"); kitFiring--; }
        return;
    }
    int npc = -1;
    for (int i = 0; i < npcCount; i++) if (npcs[i].characterId == characterId) { npc = i; break; }
    if (npc < 0) return;
    cJSON *kit = kit_of_character(characterId), *page;
    if (!kit || !cJSON_IsTrue(get(kit, "Enabled"))) return;
    if (after > before) { kit_fire(npc, 16, -1); return; }
    kit_fire(npc, 5, -1);
    int mx = vitals_max_hp(characterId); if (mx <= 0) mx = 1;
    cJSON_ArrayForEach(page, get(kit, "Events"))
        if (num(page, "Trigger", -1) == 6) { int v = (int)num(page, "Value", 50); if (before * 100 / mx >= v && after * 100 / mx < v) kit_fire(npc, 6, v); }
}
/* Windows' LayTrail: the body square by square behind the head like the Snake game - each segment on a free square beside the last,
   straight behind first, else turning, backing out of dead ends; as many as fit */
static int layBest, layPath, layTries, layBx[16], layBy[16], layPx[16], layPy[16];
static int lay_free(const Creature *k, int x, int y)
{
    if (x == k->hx && y == k->hy) return 0;
    for (int j = 0; j < layPath; j++) if (layPx[j] == x && layPy[j] == y) return 0;
    if (world_creature_at(x, y) >= 0) return 0;
    return world_player_square_free(x, y) == 1;
}
static void lay_go(const Creature *k, int fx, int fy, int dx, int dy)
{
    if (layPath > layBest) { layBest = layPath; memcpy(layBx, layPx, sizeof layBx); memcpy(layBy, layPy, sizeof layBy); }
    if (layPath >= k->len || ++layTries > 4000) return;
    int dirs[3][2] = { { dx, dy }, { dy, -dx }, { -dy, dx } };
    for (int d = 0; d < 3; d++)
    {
        int nx = fx + dirs[d][0], ny = fy + dirs[d][1];
        if (!lay_free(k, nx, ny)) continue;
        layPx[layPath] = nx; layPy[layPath] = ny; layPath++;
        lay_go(k, nx, ny, dirs[d][0], dirs[d][1]);
        if (layBest >= k->len) return;
        layPath--;
    }
}
static int creature_lay(Creature *k, int x, int y, int dx, int dy)
{
    layBest = layPath = layTries = 0;
    lay_go(k, x, y, dx, dy);
    int tries[4][2] = { { 0, 1 }, { 1, 0 }, { -1, 0 }, { 0, -1 } };
    for (int t = 0; t < 4 && layBest < k->len; t++)
    {
        int keep = layBest, kx[16], ky[16]; memcpy(kx, layBx, sizeof kx); memcpy(ky, layBy, sizeof ky);
        layBest = layPath = layTries = 0; lay_go(k, x, y, tries[t][0], tries[t][1]);
        if (layBest <= keep) { layBest = keep; memcpy(layBx, kx, sizeof kx); memcpy(layBy, ky, sizeof ky); }
    }
    for (int j = 0; j < layBest; j++) { k->cx[j] = layBx[j]; k->cy[j] = layBy[j]; }
    return layBest;
}
static void creature_step(Creature *k, int x, int y)
{
    for (int j = k->n < k->len ? k->n : k->len - 1; j > 0; j--) { k->cx[j] = k->cx[j - 1]; k->cy[j] = k->cy[j - 1]; }
    if (k->len > 0) { k->cx[0] = k->hx; k->cy[0] = k->hy; if (k->n < k->len) k->n++; }
    k->hx = x; k->hy = y;
}
/* each drawing: the bodies follow (the first time: laid straight behind the leader; squares skipped between two drawings filled) */
static uint32_t kitClockMs; static int kitTurns, kitSees[16];
static void creatures_update(void)
{
    if (creaturesFor != npcs || creaturesForCount != npcCount) creatures_build();
    uint32_t now = platform_ticks();
    if (!kitClockMs) kitClockMs = now;
    while (now - kitClockMs >= 1000) /* Each turn: once a second of play (Value: every that many) */
    {
        kitClockMs += 1000; kitTurns++;
        for (int i = 0; i < creatureCount; i++)
        {
            cJSON *kit = kit_of_character(npcs[creatures[i].npc].characterId), *page;
            cJSON_ArrayForEach(page, get(kit, "Events"))
                if (num(page, "Trigger", -1) == 1) { int v = (int)num(page, "Value", 1); if (v <= 1 || kitTurns % v == 0) { kitFiring++; events_run_commands(get(page, "Commands"), creatures[i].npc + 1); kitFiring--; } }
        }
    }
    for (int i = 0; i < creatureCount; i++) /* On sees / loses target: the main character within its range, in sight */
    {
        cJSON *kit = kit_of_character(npcs[creatures[i].npc].characterId), *page; int range = 0;
        cJSON_ArrayForEach(page, get(kit, "Events")) if (num(page, "Trigger", -1) == 7 || num(page, "Trigger", -1) == 8) range = (int)num(page, "Value", 8);
        if (range <= 0) continue;
        int hx = (int)floor(npcs[creatures[i].npc].px / tileW), hy = (int)floor(npcs[creatures[i].npc].py / tileH);
        int px = (int)floor(player.px / tileW), py = (int)floor(player.py / tileH);
        int far_ = abs(hx - px) > abs(hy - py) ? abs(hx - px) : abs(hy - py);
        int sees = far_ <= range && world_square_seen(hx, hy);
        if (sees != kitSees[i]) { kitSees[i] = sees; kit_fire(creatures[i].npc, sees ? 7 : 8, -1); }
    }
    for (int i = 0; i < creatureCount; i++)
    {
        Creature *k = &creatures[i]; const Actor *a = &npcs[k->npc];
        int x = (int)floor(a->px / tileW), y = (int)floor(a->py / tileH);
        if (!k->laid)
        {
            int dx = 0, dy = 0;
            switch (a->facing) { case DIR_N: dy = 1; break; case DIR_E: dx = -1; break; case DIR_W: dx = 1; break; default: dy = -1; }
            k->hx = x; k->hy = y; k->laid = 1;
            k->n = creature_lay(k, x, y, dx, dy); /* free squares, curling round (Windows LayTrail - b1184); too little room: it grows as it moves */
            continue;
        }
        for (int guard = 0; guard < 8 && (abs(x - k->hx) + abs(y - k->hy)) > 1; guard++)
            creature_step(k, k->hx + (x != k->hx ? (x > k->hx ? 1 : -1) : 0), k->hy + (x == k->hx ? (y > k->hy ? 1 : -1) : 0));
        if (x != k->hx || y != k->hy) creature_step(k, x, y);
        for (int p = 0; p < k->parts; p++) /* beside parts: where it goes, turned with it */
        {
            if (k->partMove[p] != 1) continue;
            int rx, ry; kit_rotate(k->partOx[p], k->partOy[p], a->facing, &rx, &ry);
            int pa = k->partActor[p];
            if (pa <= 0 || pa > npcCount || npcs[pa - 1].gone) continue;
            if ((int)floor(npcs[pa - 1].px / tileW) != x + rx || (int)floor(npcs[pa - 1].py / tileH) != y + ry) world_actor_place(pa, x + rx, y + ry, a->lift / 8 < 1 ? 1 : a->lift / 8);
            npcs[pa - 1].facing = a->facing;
        }
    }
}
static int creature_side(int fx, int fy, int tx, int ty) { return tx > fx ? 4 : tx < fx ? 8 : ty > fy ? 2 : 1; } /* N 1 S 2 E 4 W 8 */
/* the leader's look: its head picture facing away from its neck (NULL: its own) */
static const Sprite *creature_head(int npc)
{
    int i = creature_of(npc); if (i < 0) return NULL;
    Creature *k = &creatures[i]; if (!k->laid || k->n == 0) return NULL;
    int s = creature_side(k->cx[0], k->cy[0], k->hx, k->hy); /* the head's side of the neck: the way it faces */
    int h = s == 1 ? 0 : s == 4 ? 1 : s == 2 ? 2 : 3;
    if ((int32_t)(creatureBite[i] - platform_ticks()) > 0 && k->look[4 + h]) return k->look[4 + h]; /* striking: its bite picture (b1187) */
    return k->look[h];
}
/* a creature's leader strikes (combat.c): its bite picture 450 ms, as Windows CreatureStruck (b1187) */
void world_kit_struck(int actor)
{
    if (actor <= 0) return;
    int i = creature_of(actor - 1); if (i >= 0) creatureBite[i] = platform_ticks() + 450;
}
/* after the characters: every body's pieces, depth-sorted as characters are */
static void creatures_draw(uint32_t ms, int cx, int cy, int *count)
{
    for (int i = 0; i < creatureCount; i++)
    {
        Creature *k = &creatures[i]; const Actor *a = &npcs[k->npc];
        if (a->gone || !k->laid || vitals_dead(a->characterId)) continue;
        for (int j = 0; j < k->n; j++)
        {
            int px = j ? k->cx[j - 1] : k->hx, py = j ? k->cy[j - 1] : k->hy, toPrev = creature_side(k->cx[j], k->cy[j], px, py), look;
            if (j + 1 >= k->n) look = toPrev == 1 ? 8 : toPrev == 4 ? 9 : toPrev == 2 ? 10 : 11;
            else
            {
                int pair = toPrev | creature_side(k->cx[j], k->cy[j], k->cx[j + 1], k->cy[j + 1]);
                look = pair == 3 ? 12 : pair == 12 ? 13 : pair == 5 ? 14 : pair == 9 ? 15 : pair == 6 ? 16 : 17;
            }
            const Picture *pic = k->look[look] ? sprite_picture_at(k->look[look], ms) : NULL;
            if (!pic) continue;
            int left = k->cx[j] * tileW - a->lift * LIFT_SHIFT, top = k->cy[j] * tileH - a->lift * LIFT_SHIFT;
            Drawn *d = add_drawn(floor_of(a->lift) - 1, (k->cx[j] + 0.5 + k->cy[j] + 0.5) * 100.0 + a->lift, pic, left - cx, top - cy, tileW, tileH, count);
            if (d) d->actor = k->npc + 1; /* (a click on the body picks its leader - world_actor_at) */
        }
    }
}
/* Change Movement (b1176): how an actor gets about from now on - 0 land, 1 sea, 2 air (flies: it rises), 3 stationary, 4 ghost */
void world_actor_set_movement(int actor, int kind)
{
    if (actor <= 0 || actor > npcCount) return;
    Actor *a = &npcs[actor - 1];
    if (kind == 2 && a->movement != 2) { a->groundMovement = a->movement; a->flyPrefer = 10; }
    a->movement = kind;
}
/* Grow / Shorten / Set Length (b1176): a Character Kit creature's body (its leader actor): longer fills in as it moves, shorter loses its tail now */
int world_creature_length(int actor, int delta, int setTo)
{
    int i = creature_of(actor - 1);
    if (i < 0) return 0;
    Creature *k = &creatures[i];
    int len = setTo >= 0 ? setTo : k->len + delta;
    k->len = len < 0 ? 0 : len > 16 ? 16 : len;
    if (k->n > k->len) k->n = k->len;
    return 1;
}
/* a creature's body segments now (-1: not a creature) - Advanced If > Creature: how long its body is (b1176) */
int world_creature_segments(int actor) { int i = actor > 0 ? creature_of(actor - 1) : -1; return i < 0 ? -1 : creatures[i].n; }
/* a body square: its leader's index in npcs (-1 none) - blocks the way, a blow there is a blow to it */
int world_creature_at(int x, int y)
{
    for (int i = 0; i < creatureCount; i++)
    {
        Creature *k = &creatures[i];
        if (npcs[k->npc].gone || vitals_dead(npcs[k->npc].characterId)) continue;
        for (int j = 0; j < k->n; j++) if (k->cx[j] == x && k->cy[j] == y) return k->npc;
    }
    return -1;
}

static void draw_world_once(uint32_t *pixels, uint32_t ms)
{
#ifdef GPU_WORLD
    worldMark = platform_ms_precise();
#endif
    screen = pixels;
    uint32_t black = world_shade_colour(0xFF000000u);
    blitShading = 1;
    int cx = (int)floor(cameraX), cy = (int)floor(cameraY);
    double camX = cx, camY = cy;
    if (u8View) cx = cy = 0; /* Ultima 8: everything laid out on the map first, then placed in the diamond view (u8_place) */
    u6Rules = u6View; drawCameraX = cx;
#ifdef GPU_WORLD
    if (gpuWorld) { platform_gpu_begin(black); platform_gpu_clear(pixels); } /* the layer over the chip's world: nothing on it yet */
    else
#endif
    if (u6View) /* Ultima 6: only the Game View is seen - only it is cleared (the HUD covers the rest) */
        for (int j = viewY * frame_scale; j < (viewY + viewH) * frame_scale && j < FRAME_H; j++)
            for (int i = viewX * frame_scale; i < (viewX + viewW) * frame_scale && i < FRAME_W; i++) pixels[j * FRAME_W + i] = black;
    else for (int i = 0; i < FRAME_PIXELS; i++) pixels[i] = black;
    int ceiling = ceiling_over_player();
    int draggedUid = gumps_dragged_map_thing();
    hiddenSlabCount = 0;

    /* The ground. */
    int x0 = cx / tileW - 1, y0 = cy / tileH - 1, x1 = (cx + SCREEN_W) / tileW + 1, y1 = (cy + SCREEN_H) / tileH + 1;
    if (u6View) { x0 = (cx + viewX) / tileW - 1; y0 = (cy + viewY) / tileH - 1; x1 = (cx + viewX + viewW) / tileW + 1; y1 = (cy + viewY + viewH) / tileH + 1; } /* Ultima 6: the Game View's tiles only */
    if (u8View) { u8_cells_seen(camX, camY, &x0, &y0, &x1, &y1); u8_ground(ms, camX, camY); } /* Ultima 8: the diamonds */
    for (int y = y0 < 0 ? 0 : y0; !u8View && y <= y1 && y < mapH; y++)
        for (int x = x0 < 0 ? 0 : x0; x <= x1 && x < mapW; x++)
            if (floors[1])
            {
                if (underTile && underTile[y * mapW + x] >= 0) blit_box(tile_picture(underTile[y * mapW + x], ms), x * tileW - cx, y * tileH - cy, tileW, tileH); /* its tile under it */
                blit_box(tile_picture_at(floors[1][y * mapW + x], x, y, ms), x * tileW - cx, y * tileH - cy, tileW, tileH);
                if (overlay && overlay[y * mapW + x] >= 0) blit_box(tile_picture_at(overlay[y * mapW + x], x, y, ms), x * tileW - cx, y * tileH - cy, tileW, tileH); /* the overlay over it */
            }
    for (int k = 0; !u8View && k < kitTileCount; k++) /* Object Kits' floor tiles: over the ground, under everything standing there */
        if (!kitTiles[k].gone && kitTiles[k].floor == 1 && kitTiles[k].tile >= 0) blit_box(tile_picture(kitTiles[k].tile, ms), kitTiles[k].x - cx, kitTiles[k].y - cy, tileW, tileH);
    if (u6View) sight_wall_ground(pixels);

    WORLD_MARK(0)
    int count = 0;
    /* Upper floors' tiles, at their floor's height. */
    for (int f = 2; f <= MAX_FLOORS; f++)
    {
        if (!floors[f]) continue;
        int lift = base_lift(f), overhead = ceiling < (1 << 30) && lift >= ceiling + ceilingIsFloor; /* the floors overhead go */
        for (int y = y0 < 0 ? 0 : y0; y <= y1 + 4 && y < mapH; y++)
            for (int x = x0 < 0 ? 0 : x0; x <= x1 + 4 && x < mapW; x++)
            {
                int tile = floors[f][y * mapW + x];
                if (tile < 0) continue;
                if (overhead) { add_hidden_slab(f - 1, x * tileW - lift * LIFT_SHIFT - cx, y * tileH - lift * LIFT_SHIFT - cy, tileW, tileH, x * unitsX, y * unitsY, unitsX, unitsY); continue; }
                Drawn *d = add_drawn(f - 1, -5000000.0 + (x + y) * 100.0, tile_picture(tile, ms), x * tileW - lift * LIFT_SHIFT - cx, y * tileH - lift * LIFT_SHIFT - cy, u8View ? sheetTileW : tileW, u8View ? sheetTileH : tileH, &count); /* a floor: before everything standing on it */
                if (d && u8View) d->place = P_CELL; /* Ultima 8: its cell's diamond */
                if (d) { d->slab = 1; d->sl = x * unitsX; d->sr = (x + 1) * unitsX - 1; d->sf = y * unitsY; d->sn = (y + 1) * unitsY - 1; }
            }
    }
    WORLD_MARK(1)
    /* Things: bottom-centred on their cell, in a box rounded up to 8 pixels, up and left by their lift. */
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone) continue;
        if (hidden_above(t->z, t->solid || (t->def && t->def->type == T_TILE && t->def->floorTile), ceiling)
            || (t->category != 4 && above_players_floor(t->z, ceiling))) /* a body, a bag on a floor above: it goes with that floor */
        {
            if (t->def && t->def->type == T_TILE && (t->def->solid || t->def->floorTile) && t->z >= base_lift(2) && t->z == base_lift(floor_of(t->z)))
            {
                Body b;
                thing_box(t, &b);
                add_hidden_slab(floor_of(t->z) - 1, b.left * UNIT - t->z * LIFT_SHIFT - cx, b.top * UNIT - t->z * LIFT_SHIFT - cy, b.width * UNIT, b.depth * UNIT, b.left, b.top, b.width, b.depth);
            }
            if (t->steps)
            {
                cJSON *step;
                cJSON_ArrayForEach(step, t->steps)
                {
                    if (!flag(step, "IsLanding")) continue;
                    int al = t->x * unitsX + t->offX + num(step, "FootX", 0), at = t->y * unitsY + t->offY + num(step, "FootY", 0), top = t->z + num(step, "TopLift", 1);
                    int sw = num(step, "SizeX", 1) > 1 ? num(step, "SizeX", 1) : 1, sd = num(step, "SizeY", 1) > 1 ? num(step, "SizeY", 1) : 1;
                    add_hidden_slab(floor_of(top) - 1, al * UNIT - top * LIFT_SHIFT - cx, at * UNIT - top * LIFT_SHIFT - cy, sw * UNIT, sd * UNIT, al, at, sw, sd);
                }
            }
            continue;
        }
        if (t->uid == draggedUid) continue; /* being dragged: only the one under the pointer is seen */
        if (t->def && t->def->type == T_TRAP && t->def->trapHidden && !t->sprung) continue; /* a hidden trap: unseen till it goes off */
        if (t->steps)
        {
            cJSON *step;
            int index = 0;
            cJSON_ArrayForEach(step, t->steps)
            {
                const Sprite *ss = link_of(get(step, "Sprite"));
                int frame = num(step, "Frame", 0), landing = flag(step, "IsLanding");
                const Picture *sp = landing || frame > 0 ? (ss && ss->frameCount ? frame_picture(&ss->frames[frame < ss->frameCount ? frame : ss->frameCount - 1]) : NULL) : sprite_picture_at(ss, ms);
                index++;
                if (!sp) continue;
                int sx = t->x * tileW + t->offX * UNIT + num(step, "PictureX", 0) - t->z * LIFT_SHIFT, sy = t->y * tileH + t->offY * UNIT + num(step, "PictureY", 0) - t->z * LIFT_SHIFT;
                int al = t->x * unitsX + t->offX + num(step, "FootX", 0), at = t->y * unitsY + t->offY + num(step, "FootY", 0);
                int sw = num(step, "SizeX", 1) > 1 ? num(step, "SizeX", 1) : 1, sd = num(step, "SizeY", 1) > 1 ? num(step, "SizeY", 1) : 1, topLift = num(step, "TopLift", 1);
                if (landing)
                {
                    int slab = t->z + (topLift - 1 > 0 ? topLift - 1 : 0);
                    if (ceiling < (1 << 30) && slab + 1 >= ceiling + ceilingIsFloor)
                    {
                        int landingLift = t->z + topLift;
                        add_hidden_slab(floor_of(landingLift) - 1, al * UNIT - landingLift * LIFT_SHIFT - cx, at * UNIT - landingLift * LIFT_SHIFT - cy, sw * UNIT, sd * UNIT, al, at, sw, sd);
                        continue;
                    }
                    Drawn *ld = add_drawn(floor_of(t->z + topLift) - 1, -5000000.0 + (t->x + t->y) * 100.0 + index * 0.01, sp, sx - cx, sy - cy, sp->width, sp->height, &count); /* with that floor's tiles */
                    if (ld) { ld->slab = 1; ld->sl = al; ld->sr = al + sw - 1; ld->sf = at; ld->sn = at + sd - 1; }
                    continue;
                }
                Drawn *d = add_drawn(floor_of(t->z) - 1, (t->x + t->y + 1) * 100.0 + t->z + index * 0.01, sp, sx - cx, sy - cy, sp->width, sp->height, &count);
                if (!d) continue;
                set_box(d, al, at, sw, sd, t->z, topLift > 0 ? topLift : 1);
                d->thing = t->uid; d->order = t->seq ? t->seq : t->uid;
            }
            continue;
        }
        const Sprite *ls = look_of(t);
        const Picture *pic = t->fixedFrame && ls && t->fixedFrame - 1 < ls->frameCount ? frame_picture(&ls->frames[t->fixedFrame - 1]) : sprite_picture_at(ls, ms);
        /* How a door looks as it opens and closes (DoorMotion): an animation's frame, the closed door sliding or fading */
        const DoorMove *doorMove = t->def && t->def->type == T_DOOR ? door_move_of(t->uid) : NULL;
        double doorOpenAmount = t->def && t->def->type == T_DOOR && t->open ? 1 : 0;
        const Picture *underFade = NULL;
        if (doorMove)
        {
            double along = doorMove->durationMs > 0 ? doorMove->elapsedMs / doorMove->durationMs : 1;
            along = along > 1 ? 1 : along;
            double eased = along < 0.5 ? 2 * along * along : 1 - pow(-2 * along + 2, 2) / 2;
            doorOpenAmount = doorMove->opening ? eased : 1 - eased;
            if (t->def->doorOpening == 1)
            {
                int index = doorMove->sprite->frameCount - 1;
                double sum = 0;
                for (int f = 0; f < doorMove->sprite->frameCount; f++) { sum += doorMove->sprite->frames[f].ms; if (doorMove->elapsedMs < sum) { index = f; break; } }
                pic = frame_picture(&doorMove->sprite->frames[doorMove->backwards ? doorMove->sprite->frameCount - 1 - index : index]);
            }
            else
            {
                if (t->def->doorOpening == 3 && doorMove->opening && t->def->open) underFade = sprite_picture_at(t->def->open, ms); /* opening onto its open sprite, which shows under it */
                pic = doorMove->sprite->frameCount ? frame_picture(&doorMove->sprite->frames[0]) : pic;
            }
        }
        if (t->def && t->def->type == T_DOOR && t->open && !doorMove && t->def->doorOpening == 3 && !t->def->open) continue; /* faded away, with nothing left */
        if (!pic) { if (!t->fixedFrame) frame_sound(t->uid, ls, ms, t->x * tileW + tileW / 2.0, t->y * tileH + tileH / 2.0); continue; }
        int qw = (pic->width + UNIT - 1) / UNIT * UNIT, qh = (pic->height + UNIT - 1) / UNIT * UNIT;
        int left = t->x * tileW + (tileW - qw) / 2 + t->offX * UNIT - t->z * LIFT_SHIFT + t->fineX; /* (fineX / fineY: an Object Kit's piece exactly where it was glued) */
        int top = (t->y + 1) * tileH - qh + t->offY * UNIT - t->z * LIFT_SHIFT + t->fineY;
        if (!t->fixedFrame) frame_sound(t->uid, ls, ms, left + qw / 2.0, top + qh / 2.0); /* its frame sounds from its picture's middle */
        int doorClipOn = 0, doorClipL = 0, doorClipT = 0, doorOpacity = 0;
        if (t->def && t->def->type == T_DOOR)
        {
            int kind = t->def->doorOpening;
            if (t->open && !doorMove && kind < 2) { left += t->def->openOffX; top += t->def->openOffY; } /* ShiftOpenDoor: hanging from its hinge */
            if (kind == 2 && doorOpenAmount > 0)
            {
                /* slid by that much, still hidden past where the closed door stands when it slides into the wall */
                doorClipOn = t->def->slideHidden; doorClipL = left - cx; doorClipT = top - cy;
                left += (int)floor(t->def->slideX * doorOpenAmount + 0.5); top += (int)floor(t->def->slideY * doorOpenAmount + 0.5);
            }
            if (kind == 3 && doorMove)
            {
                doorOpacity = (int)((1 - doorOpenAmount) * 255);
                if (doorOpacity < 1) doorOpacity = 1;
                if (underFade) { Drawn *under = add_drawn(floor_of(t->z) - 1, (t->x + t->y + 1) * 100.0 + t->z - 0.01, underFade, left - cx, top - cy, qw, qh, &count); if (under) { under->thing = t->uid; under->wall = 1; } }
            }
        }
        if (t->def && t->def->type == T_VEHICLE && t->open) continue; /* boarded: you are it */
        if (!u8View && (left - cx + qw < 0 || top - cy + qh < 0 || left - cx > SCREEN_W || top - cy > SCREEN_H)) continue; /* off the screen (add_drawn's rule), before its depth is worked out */
        int flat = t->def && (t->def->type == T_TRAP || (t->def->type == T_TILE && !t->def->solid));
        Drawn *d = add_drawn(floor_of(t->z) - 1, (t->x + t->y + 1) * 100.0 + t->z - (flat ? 1000 : 0), pic, left - cx, top - cy, qw, qh, &count);
        if (!d) continue;
        if (doorClipOn) { d->clip = 1; d->cl = doorClipL; d->ct = doorClipT; d->cr = doorClipL + qw; d->cb = doorClipT + qh; }
        if (doorOpacity) d->opacity = doorOpacity;
        Body b;
        thing_box(t, &b);
        set_box(d, b.left, b.top, b.width, b.depth, b.z, flat ? 0 : b.height);
        d->wall = t->def && (t->def->type == T_WALL || t->def->type == T_DOOR || t->def->type == 12 /* Window */);
        d->occludes = t->def && t->def->occludes;
        d->hangs = t->hangs || t->staysPut; /* staying where it's put: drawn as a hung thing */
        d->thing = t->uid; d->order = t->seq ? t->seq : t->uid;
        if (u8View) u8_sprite_hot(d, ls); /* Ultima 8: its Origin on the nearest corner of its cell (U8Anchor) */
        if (t->category == 4 && t->placed) /* things on it (b1104): each on its spot, over it */
        {
            cJSON *kind = object_json_of(t->itemId), *spots = get(kind, "ThingSpots");
            for (int si = 0; si < cJSON_GetArraySize(spots); si++)
            {
                int onId = spot_thing(t, kind, si);
                if (onId < 0) continue;
                const Picture *onPic = sprite_picture_at(link_of(object_json_of(onId)), ms);
                if (!onPic) continue;
                cJSON *spot = cJSON_GetArrayItem(spots, si);
                Drawn *od = add_drawn(floor_of(t->z) - 1, (t->x + t->y + 1) * 100.0 + t->z + 0.5 + si * 0.01, onPic, left - cx + num(spot, "X", 0), top - cy + num(spot, "Y", 0), onPic->width, onPic->height, &count);
                if (od) { set_box(od, b.left, b.top, b.width, b.depth, b.z, flat ? 0 : b.height); od->thing = t->uid; od->order = d->order; }
            }
        }
        if (t->def && t->def->type == T_TILE && (t->def->solid || t->def->floorTile) && t->z >= base_lift(2) && t->z == base_lift(floor_of(t->z)))
        { d->slab = 1; d->sl = b.left; d->sr = b.left + b.width - 1; d->sf = b.top; d->sn = b.top + b.depth - 1; } /* a tile object that is part of an upper floor */
    }
    WORLD_MARK(2)
    /* Blood: puddles on the ground, under everything standing there. */
    for (int i = 0; i < puddleCount; i++)
    {
        Puddle *pd = &puddles[i];
        const Picture *pic = pd->blood && pd->frame < pd->blood->frameCount ? frame_picture(&pd->blood->frames[pd->frame]) : NULL;
        if (!pic || hidden_above(pd->lift, 0, ceiling) || above_players_floor(pd->lift, ceiling)) continue;
        double px = pd->ux * 8 + 4.0, py = pd->uy * 8 + 4.0;
        Drawn *d = add_drawn(floor_of(pd->lift) - 1, (px / tileW + py / tileH) * 100.0 + pd->lift - 50, pic, (int)(px - pic->width / 2.0) - pd->lift * LIFT_SHIFT - cx, (int)(py - pic->height / 2.0) - pd->lift * LIFT_SHIFT - cy, pic->width, pic->height, &count);
        if (d) { d->mirror = pd->mirrored; if (u8View) d->place = P_CENTER; }
    }
    /* Characters and the player. */
    creatures_update(); /* Character Kit creatures: their bodies follow (b1174) */
    creatures_draw(ms, cx, cy, &count);
    for (int i = -1; i < npcCount; i++)
    {
        const Actor *a = i < 0 ? &player : &npcs[i];
        if (i >= 0 && (a->gone || (ceiling < (1 << 30) && a->lift >= ceiling + ceilingIsFloor))) continue;
        if (i < 0 && u8View && world_u8_player_hidden()) continue; /* Ultima 8: drowned - gone */
        int invisible = vitals_has(a->characterId, 32), shimmer = invisible && (i < 0 || items_in_party(a->characterId));
        if (invisible && !shimmer) continue; /* ShowInvisibility: unseen */
        if (rideUid && i >= 0 && items_in_party(a->characterId)) continue; /* aboard with you: out of sight */
        if (asleep_in_bed_look(i < 0 ? 0 : i + 1)) continue; /* in a bed drawn with them in it (Ultima 6) */
        const Sprite *s = a->walkingNow && a->walking[slot_of(a->facing)] ? a->walking[slot_of(a->facing)] : a->idle[slot_of(a->facing)];
        if (i >= 0 && creatureCount && creature_head(i)) s = creature_head(i); /* a Character Kit creature's leader: its head (b1174) */
        if (rideUid && i < 0 && ride_sprite(a->walkingNow)) s = ride_sprite(a->walkingNow); /* riding: its look (RideSprite) */
        uint32_t at = ms; /* standing plays its Idle frames too, as Windows */
        if (u6Rules && is_u5()) /* Ultima 5: one look, Idle facing south (ultima5.txt C12) - else whatever south look it has */
        {
            const Sprite *south = a->idle[slot_of(DIR_S)] ? a->idle[slot_of(DIR_S)] : a->walking[slot_of(DIR_S)];
            if (south) s = south;
            at = ms;
        }
        else if (u6Rules && !a->walkingNow && a->shownPose < 0) /* Ultima 6: standing on a chair - sitting, the chair's way (Nuvie's sit_on_chair) */
        {
            int chairFacing = chair_under((int)floor(a->px / tileW), (int)floor(a->py / tileH), a->lift);
            if (chairFacing >= 0)
                for (int k = 0; k < a->poseCount; k++)
                    if (!strcmp(a->poses[k].name, "Sit") && a->poses[k].dirs[slot_of(chairFacing)]) { s = a->poses[k].dirs[slot_of(chairFacing)]; break; }
        }
        if (a->shownPose >= 0 && a->poses[a->shownPose].dirs[slot_of(a->facing)] && !(u6Rules && is_u5())) { s = a->poses[a->shownPose].dirs[slot_of(a->facing)]; at = ms - a->poseSince; }
        const Picture *pic = sprite_picture_at(s, at);
        if (a->joinedSprite && a->joinedFrame < a->joinedSprite->frameCount) pic = frame_picture(&a->joinedSprite->frames[a->joinedFrame]);
        if (!pic) continue;
        int qw = (pic->width + UNIT - 1) / UNIT * UNIT, qh = (pic->height + UNIT - 1) / UNIT * UNIT;
        if (u8View) { qw = pic->width; qh = pic->height; } /* Ultima 8 (FitToFrame): each frame at its own size, the feet kept */
        int drawnLift = i < 0 ? (int)floor(player_drawn_lift() + 0.5) : a->lift; /* Ultima 8: the Avatar drawn falling or in a jump */
        int left = (int)floor(a->px - qw / 2.0) - drawnLift * LIFT_SHIFT, top = (int)floor(a->py + tileH / 2.0 - qh) - drawnLift * LIFT_SHIFT;
        if (i < 0) frame_sound(-(i + 2), s, at, cameraX + viewX + viewW / 2.0, cameraY + viewY + viewH / 2.0); /* the main character's own: as it is */
        else frame_sound(-(i + 2), s, at, left + qw / 2.0, top + qh / 2.0);
        Drawn *d = add_drawn(floor_of(a->lift) - 1, (a->px / tileW + a->py / tileH) * 100.0 + a->lift, pic, left - cx, top - cy, qw, qh, &count);
        if (!d) continue;
        if (shimmer) d->opacity = 102; /* 40% */
        double feetY = a->py + tileH / 2.0;
        set_box(d, (int)floor((a->px - a->sizeX * UNIT / 2.0) / UNIT + 0.5), (int)floor((feetY - a->sizeY * UNIT) / UNIT + 0.5), a->sizeX, a->sizeY, a->lift, a->sizeZ);
        d->actor = i + 1; d->order = 1 << 30;
        int bodyIndex = (int)(d - drawn), before = count;
        if (u8View) { d->place = P_CHAR; if (!a->joinedSprite) u8_frame_hot(d, s, at); }
        if (!a->joinedSprite) draw_weapon_in_hand(a, s, at, pic, left - cx, top - cy, qw, qh, floor_of(a->lift) - 1, drawn[bodyIndex].key - (floor_of(a->lift) - 1) * 10000000.0, &count);
        if (u8View && count > before) /* the weapon: by the body as it is drawn (U8GameWindow.WeaponInHand: placed on the screen) */
        {
            Drawn *w = &drawn[count - 1];
            w->place = P_ATTACHED; w->attachTo = bodyIndex;
            w->hotX = w->x - (left - cx); w->hotY = w->y - (top - cy);
        }
    }
    WORLD_MARK(3)
    /* Whatever rests on something is drawn after it (Exult: greater in z). */
    /* (Everything against everything: only what's compared, close together in memory - the PS2's cache is 8 KB, all of drawn[] is 40
       - and only for what stands higher than something's top; b854) */
    static DrawnBox *boxes; static int *wallAt, boxCap;
    if (boxCap < drawnCap)
    {
        boxCap = drawnCap; free(boxes); free(wallAt);
        boxes = (DrawnBox *)malloc(sizeof(DrawnBox) * (size_t)boxCap); wallAt = (int *)malloc(sizeof(int) * (size_t)boxCap);
        if (!boxes || !wallAt) { free(boxes); free(wallAt); boxes = NULL; wallAt = NULL; boxCap = 0; count = 0; }
    }
    int boxCount = 0, lowestTop = 1 << 30, walls = 0, topSlab = -1, slabs = 0;
    for (int i = 0; i < count; i++)
    {
        const Drawn *d = &drawn[i];
        if (d->wall) wallAt[walls++] = i;
        if (d->slab && d->band > topSlab) topSlab = d->band;
        if (!d->hasBox) continue;
        boxes[boxCount++] = (DrawnBox){ d->xl, d->xr, d->yf, d->yn, d->zt, i };
        if (d->zt < lowestTop) lowestTop = d->zt;
    }
    for (int pass = 0; pass < 2; pass++)
        for (int i = 0; i < count; i++)
        {
            Drawn *d = &drawn[i];
            if (!d->hasBox || d->wall || lowestTop + 1 > d->zb) continue;
            const int xl = d->xl, xr = d->xr, yf = d->yf, yn = d->yn, zb = d->zb;
            for (int k = 0; k < boxCount; k++)
            {
                const DrawnBox *u = &boxes[k];
                if (u->zt + 1 > zb || u->xr < xl || xr < u->xl || u->yn < yf || yn < u->yf || u->at == i) continue;
                if (drawn[u->at].key + 0.5 > d->key) d->key = drawn[u->at].key + 0.5;
            }
        }
    /* Walls, doors and windows: whatever is near them is drawn before or after them as Exult decides (OrderAmongWalls); hung on a wall: over it. */
    for (int i = 0; i < count; i++)
    {
        Drawn *d = &drawn[i];
        if (!d->hasBox || d->wall) continue;
        double lowest = 1e30, key = d->key;
        for (int k = 0; k < walls; k++)
        {
            const Drawn *w = &drawn[wallAt[k]];
            if (d->x >= w->x + w->w || w->x >= d->x + d->w || d->y >= w->y + w->h || w->y >= d->y + d->h) continue; /* their pictures don't meet: no order between them */
            if (d->hangs)
            {
                if (!(d->x >= w->x + w->w || w->x >= d->x + d->w || d->y >= w->y + w->h || w->y >= d->y + d->h) && w->key + 0.25 > key) key = w->key + 0.25;
                continue;
            }
            int cmp = u6Rules ? top_down_compare(d, w) : exult_compare(d, w);
            if (cmp > 0 && w->key + 0.25 > key) key = w->key + 0.25;
            else if (cmp < 0 && w->key - 0.25 < lowest) lowest = w->key - 0.25;
        }
        d->key = key < lowest ? key : lowest;
    }
    /* UpperFloorOrder: an upper floor's tiles are a thin slab - something on a lower floor wholly in front of them (south or east, not under)
       is nearer the viewer and drawn over them (objs.cc compare); what is under or behind them stays covered. */
    for (int i = 0; i < count; i++) if (drawn[i].slab) { const Drawn *s = &drawn[i]; boxes[slabs++] = (DrawnBox){ s->x, s->x + s->w, s->y, s->y + s->h, s->band, i }; }
    for (int i = 0; i < hiddenSlabCount; i++) if (hiddenSlabs[i].band > topSlab) topSlab = hiddenSlabs[i].band;
    for (int i = 0; i < count; i++)
    {
        Drawn *d = &drawn[i];
        if (!d->hasBox || d->slab || d->band >= topSlab) continue;
        int liftTo = -1;
        for (int j = 0; j < slabs; j++)
        {
            const DrawnBox *at = &boxes[j]; /* where its picture is */
            if (at->zt <= d->band || d->x >= at->xr || at->xl >= d->x + d->w || d->y >= at->yn || at->yf >= d->y + d->h) continue;
            const Drawn *s = &drawn[at->at];
            if (!s->slab || s->band <= d->band || d->x >= s->x + s->w || s->x >= d->x + d->w || d->y >= s->y + s->h || s->y >= d->y + d->h) continue;
            int south = d->yf > s->sn, east = d->xl > s->sr, north = d->yn < s->sf, west = d->xr < s->sl;
            if ((south || east) && !north && !west) { if (s->band > liftTo) liftTo = s->band; }
            else if (!(south && west) && !(north && east)) { liftTo = -2; break; } /* under it or behind it: the floor above covers it */
        }
        for (int j = 0; j < hiddenSlabCount && liftTo != -2; j++)
        {
            const HiddenSlab *s = &hiddenSlabs[j];
            if (s->band <= d->band || d->x >= s->x + s->w || s->x >= d->x + d->w || d->y >= s->y + s->h || s->y >= d->y + d->h) continue;
            int south = d->yf > s->sn, east = d->xl > s->sr, north = d->yn < s->sf, west = d->xr < s->sl;
            if (!((south || east) && !north && !west) && !(south && west) && !(north && east)) liftTo = -2; /* under it: stays covered, as under a slab that shows */
        }
        if (liftTo >= 0) d->key = liftTo * 10000000.0 - 2500000.0 + (d->key - d->band * 10000000.0) * 0.1; /* over that floor's slabs, under all that stands on it */
    }
    count = seated_draw_order(count);
    if (u8View) count = u8_place(count, camX, camY); /* Ultima 8: into the diamond view, on the screen */
    WORLD_MARK(4)
    sort_drawn(count);
    for (int i = 0; i < count; i++)
    {
        blitOpacity = drawn[i].opacity ? drawn[i].opacity : 255; blitMirror = drawn[i].mirror;
        blitClip = drawn[i].clip; blitClipL = drawn[i].cl; blitClipT = drawn[i].ct; blitClipR = drawn[i].cr; blitClipB = drawn[i].cb;
        blit_box(drawn[i].picture, drawn[i].x, drawn[i].y, drawn[i].w, drawn[i].h);
        blitClip = 0;
        /* (a stack on the map: only its look - how many shows in the inventory; issues.odt 2026-12-19) */
    }
    blitOpacity = 255; blitMirror = 0;
    blitShading = 0;
    WORLD_MARK(5)
#ifdef GPU_WORLD
    gpuWorld = 0;
#endif
    draw_status_outlines(pixels);
    drawnCount = count;
    lastMs = ms;
}
void world_camera_origin(double *x, double *y) { *x = floor(cameraX); *y = floor(cameraY); }
void world_draw_stats(int *thingsOnMap, int *drawnLast) { *thingsOnMap = thingCount; *drawnLast = drawnCount; }

/* ---------------- The characters, for events ---------------- */

static Actor *actor_of(int i) { return i == 0 ? &player : i > 0 && i <= npcCount ? &npcs[i - 1] : NULL; }

/* A character's Idle look facing south (the HUD's Character Sprite - U6GameWindow.U6Hud.cs HudCharacterSprite); NULL if not here. */
const Sprite *world_character_idle_south(int characterId)
{
    int i = world_actor_by_character(characterId);
    const Actor *a = actor_of(i);
    return a ? a->idle[slot_of(DIR_S)] : NULL;
}

int world_actor_count(void) { return npcCount + 1; }

int world_actor_by_character(int characterId)
{
    if (player.characterId == characterId) return 0;
    for (int i = 0; i < npcCount; i++) if (npcs[i].characterId == characterId) return i + 1;
    return -1;
}

int world_actor_character(int actor) { const Actor *a = actor_of(actor); return a ? a->characterId : -1; }

const Sprite *world_actor_face(int actor) { const Actor *a = actor_of(actor); return a ? a->face : NULL; }

/* On the visible screen itself (GameTestWindow.IsInSight). */
int world_actor_in_sight(int actor)
{
    const Actor *a = actor_of(actor);
    if (a && u8View) { double sx = u8_sx(a->px, a->py), sy = u8_sy(a->px, a->py); return sx >= cameraX && sx <= cameraX + SCREEN_W && sy >= cameraY && sy <= cameraY + SCREEN_H; } /* Ultima 8: where it is drawn */
    return a && a->px >= cameraX + viewX && a->px <= cameraX + viewX + viewW && a->py >= cameraY + viewY && a->py <= cameraY + viewY + viewH; /* the Game View (Ultima 6), else the screen */
}

/* The character whose picture is under a point of the screen, topmost first (as a click hits it); -1 for none. */
int world_actor_at(int sx, int sy)
{
    for (int i = drawnCount - 1; i >= 0; i--)
    {
        const Drawn *d = &drawn[i];
        if (sx < d->x || sy < d->y || sx >= d->x + d->w || sy >= d->y + d->h) continue;
        const Picture *p = d->picture;
        double s = fmin((double)d->w / p->width, (double)d->h / p->height);
        int dw = (int)(p->width * s + 0.5), dh = (int)(p->height * s + 0.5);
        int ox = d->x + (d->w - dw) / 2, oy = d->y + (d->h - dh) / 2;
        if (sx < ox || sy < oy || sx >= ox + dw || sy >= oy + dh) continue;
        uint32_t c = p->pixels[(size_t)((sy - oy) * p->height / dh) * (size_t)p->width + (size_t)((sx - ox) * p->width / dw)];
        if ((c >> 24) == 0) continue; /* see-through: what's behind is hit */
        return d->actor;
    }
    return -1;
}

int world_direction_of(const char *name) { int d = name && name[0] ? dir_of(name) : -1; return d >= 0 && u8View ? (d + 7) & 7 : d; } /* Ultima 8: picked as seen on the screen (WorldOfSlot) */

/* Change Pose: the pose kept (and facing, -1 = as it is); 0 when it has no such pose. "Idle" / "Walking" go back to the usual. */
int world_set_pose(int actor, const char *pose, int facing)
{
    Actor *a = actor_of(actor);
    if (!a) return 0;
    if (facing >= 0) a->facing = facing & 7;
    if (strcmp(pose, "Idle") == 0) { a->shownPose = -1; return 1; }
    for (int i = 0; i < a->poseCount; i++)
        if (strcmp(a->poses[i].name, pose) == 0) { a->shownPose = i; a->poseSince = lastMs; return 1; }
    return 0;
}

/* Teleport: to a cell (its middle), standing on the floor it was on. */
static int can_stand_at(const Actor *a, int cx, int cy, int fromLift, int *lift);
/* A free cell at or round (x, y), up to 3 cells out, on the actor's floor: the spot itself when nobody can be found free. */
void world_free_spot_near(int actor, int *x, int *y)
{
    Actor *a = actor_of(actor);
    if (!a) return;
    int onFloor = floor_of(a->lift < 0 ? 0 : a->lift), own = a->gone;
    a->gone = 1; /* not counting itself */
    for (int ring = 0; ring <= 3; ring++)
        for (int dy = -ring; dy <= ring; dy++)
            for (int dx = -ring; dx <= ring; dx++)
            {
                if ((abs(dx) > abs(dy) ? abs(dx) : abs(dy)) != ring) continue;
                int cx = *x + dx, cy = *y + dy;
                if (cx < 0 || cy < 0 || cx >= mapW || cy >= mapH || spawn_cell_taken(NULL, cx, cy, onFloor) || !can_stand_at(a, cx, cy, a->lift, &(int){ 0 })) continue;
                a->gone = own;
                *x = cx; *y = cy;
                return;
            }
    a->gone = own;
}

int world_teleport(int actor, int x, int y)
{
    Actor *a = actor_of(actor);
    if (!a || x < 0 || y < 0 || x >= mapW || y >= mapH) return 0;
    int onFloor = floor_of(a->lift);
    a->px = x * tileW + tileW / 2.0; a->py = y * tileH + tileH / 2.0;
    double feetY = a->py + tileH / 2.0;
    int l = (int)floor((a->px - a->sizeX * UNIT / 2.0) / UNIT + 0.5), t = (int)floor((feetY - a->sizeY * UNIT) / UNIT + 0.5);
    if (a->body >= 0) bodies[a->body].z = -1000; /* not in its own way */
    a->lift = standing_lift(l, t, a->sizeX, a->sizeY, onFloor);
    if (a->body >= 0) { Body *b = &bodies[a->body]; b->left = l; b->top = t; b->z = a->lift; }
    if (actor == 0) world_update(0, 0, 0); /* the camera follows by its dead zone (GameTestWindow.UpdateCamera), not centred */
    return 1;
}

/* The cell the player stands in, and the floor. */
void world_player_cell(int *x, int *y, int *onFloor)
{
    *x = (int)floor(player.px / tileW); *y = (int)floor(player.py / tileH); *onFloor = floor_of(player.lift);
}

/* Where the light is judged from: whoever the view follows (Camera Follows), else the player. */
static const Actor *light_eye(void)
{
    const Actor *a = cameraFollow > 0 ? actor_of(cameraFollow) : NULL;
    return a ? a : &player;
}
void world_eye_cell(int *x, int *y, int *onFloor)
{
    const Actor *a = light_eye();
    *x = (int)floor(a->px / tileW); *y = (int)floor(a->py / tileH); *onFloor = floor_of(a->lift);
}

/* Stop and turn to the player for a conversation (GameTestWindow.TalkTo: Idle, facing the player). */
void world_turn_to_player(int actor)
{
    Actor *a = actor_of(actor);
    if (!a || actor == 0) return;
    double dx = player.px - a->px, dy = player.py - a->py;
    int facing = fabs(dx) > fabs(dy) ? (dx > 0 ? DIR_E : DIR_W) : (dy > 0 ? DIR_S : DIR_N);
    world_set_pose(actor, "Idle", facing);
}

/* ---------------- Walking somewhere (Walk To Location): Exult's A* on map cells ---------------- */

/* The footprint (8-pixel units) of someone whose middle is at (px, py). */
static void foot_at(const Actor *a, double px, double py, int *l, int *t)
{
    double feetY = py + tileH / 2.0;
    *l = (int)floor((px - a->sizeX * UNIT / 2.0) / UNIT + 0.5);
    *t = (int)floor((feetY - a->sizeY * UNIT) / UNIT + 0.5);
}

static double cell_cx(int x) { return x * tileW + tileW / 2.0; }
static double cell_cy(int y) { return y * tileH + tileH / 2.0; }

/* While working out a walker's way, its own body isn't in its way. */
static int lift_own_body(Actor *a) { if (a->body < 0) return 0; int z = bodies[a->body].z; bodies[a->body].z = -100000; return z; }
static void put_own_body(Actor *a, int z) { if (a->body >= 0) bodies[a->body].z = z; }

/* ---------------- Land, sea and air (GameTestWindow.Movement) ---------------- */

static Actor *actor_of(int i);
void world_walk_cancel(int actor);

/* The free bands of lifts over a footprint: [low, high) with nothing solid in them, ground to sky. */
static int free_bands(int l, int t, int w, int d, int *lows, int *highs, int max)
{
    static const Body *solids[2048];
    int ns = 0, n = 0, cursor = 0;
    { BODIES_OVER(i, l, t, w, d) { if (ns >= 2048) break; if (bodies[i].height > 0) solids[ns++] = &bodies[i]; } }
    for (int i = 1; i < ns; i++) for (int k = i; k > 0 && solids[k]->z < solids[k - 1]->z; k--) { const Body *x = solids[k]; solids[k] = solids[k - 1]; solids[k - 1] = x; }
    for (int i = 0; i < ns; i++)
    {
        if (solids[i]->z > cursor && n < max) { lows[n] = cursor; highs[n] = solids[i]->z; n++; }
        if (solids[i]->z + solids[i]->height > cursor) cursor = solids[i]->z + solids[i]->height;
    }
    if (cursor < SKY_LIFT && n < max) { lows[n] = cursor; highs[n] = SKY_LIFT; n++; }
    return n;
}

/* A swimmer's step: every unit under it Water (Tile Properties), room for its height - it never leaves the water. */
static int sea_step(const Actor *a, int l, int t, int lift)
{
    if (l < 0 || t < 0 || l + a->sizeX > mapW * unitsX || t + a->sizeY > mapH * unitsY || !water) return -1;
    for (int y = t; y < t + a->sizeY; y++)
        for (int x = l; x < l + a->sizeX; x++) if (!water[(y / unitsY) * mapW + x / unitsX]) return -1;
    static const Body *solids[1024];
    int ns = 0;
    { BODIES_OVER(i, l, t, a->sizeX, a->sizeY) { if (ns >= 1024) break; solids[ns++] = &bodies[i]; } }
    return is_clear(solids, ns, lift, a->sizeZ) ? lift : -1;
}

/* A flier's step: from its band over the old footprint to a band over the new one where they overlap by its height,
   entering as high as the overlap lets it (floor 10 under the open sky, or down at a floor it's headed for). */
static int air_step(const Actor *a, int fl, int ft, int l, int t, int lift)
{
    if (l < 0 || t < 0 || l + a->sizeX > mapW * unitsX || t + a->sizeY > mapH * unitsY) return -1;
    int lows[64], highs[64], n = free_bands(fl, ft, a->sizeX, a->sizeY, lows, highs, 64), low = -1, high = -1;
    for (int i = 0; i < n; i++) if (lift >= lows[i] && lift < highs[i]) { low = lows[i]; high = highs[i]; }
    if (low < 0) return -1;
    int nlows[64], nhighs[64], nn = free_bands(l, t, a->sizeX, a->sizeY, nlows, nhighs, 64), best = -1;
    for (int i = 0; i < nn; i++)
    {
        int lo = low > nlows[i] ? low : nlows[i], hi = high < nhighs[i] ? high : nhighs[i];
        if (hi - lo < a->sizeZ) continue; /* no room to get across */
        int at = a->flyPrefer < lo ? lo : a->flyPrefer > hi - a->sizeZ ? hi - a->sizeZ : a->flyPrefer;
        if (best < 0 || abs(at - a->flyPrefer) < abs(best - a->flyPrefer)) best = at;
    }
    return best;
}

/* TryFlyStep: room for its whole height at this lift on the new footprint (nothing under it needed) - the lift, or -1. */
static int fly_room(int l, int t, int sx, int sy, int lift, int h)
{
    if (l < 0 || t < 0 || l + sx > mapW * unitsX || t + sy > mapH * unitsY) return -1;
    int lows[64], highs[64], n = free_bands(l, t, sx, sy, lows, highs, 64);
    for (int i = 0; i < n; i++) if (lift >= lows[i] && lift + h <= highs[i]) return lift;
    return -1;
}

/* Levitate: up by 3 floors from where they stand - under a ceiling only till the head touches it - walking in the air for a while. */
void world_levitate(int actor, double seconds)
{
    Actor *a = actor_of(actor);
    if (!a || a->gone || seconds <= 0) return;
    int l, t;
    foot_at(a, a->px, a->py, &l, &t);
    int own = actor > 0 ? lift_own_body(a) : -1;
    int lows[64], highs[64], n = free_bands(l, t, a->sizeX, a->sizeY, lows, highs, 64), top = a->lift;
    if (actor > 0) put_own_body(a, own);
    for (int i = 0; i < n; i++) if (a->lift >= lows[i] && a->lift < highs[i]) top = highs[i] - a->sizeZ > a->lift ? highs[i] - a->sizeZ : a->lift;
    int to = a->lift + 3 * LIFTS_PER_FLOOR < top ? a->lift + 3 * LIFTS_PER_FLOOR : top;
    if (a->levitateMs <= 0) a->groundMovement = a->movement;
    a->levitateMs = seconds * 1000;
    a->levitateLift = to;
    a->lift = to;
    if (actor > 0) { world_walk_cancel(actor); a->movement = 2; a->flyPrefer = to; if (a->body >= 0) bodies[a->body].z = to; }
    else camera_update();
}

/* Each frame: the time runs out - down they fall onto whatever is under them. */
void world_levitation_update(double ms)
{
    for (int i = 0; i <= npcCount; i++)
    {
        Actor *a = actor_of(i);
        if (!a || a->levitateMs <= 0 || (a->levitateMs -= ms) > 0) continue;
        a->levitateMs = 0;
        int l, t;
        foot_at(a, a->px, a->py, &l, &t);
        static const Body *under[1024];
        int n = 0;
        BODIES_OVER(k, l, t, a->sizeX, a->sizeY) { if (n >= 1024) break; if (k != a->body) under[n++] = &bodies[k]; }
        int ground = floor_below(under, n, a->lift);
        if (i > 0) { world_walk_cancel(i); a->movement = a->groundMovement; }
        if (ground < a->lift) a->lift = ground;
        if (a->body >= 0) bodies[a->body].z = a->lift;
        if (i == 0) camera_update();
    }
}

/* Exult's MOVE_ETHEREAL: walls and everything else are nothing to it, only the map's edge. */
static int ghost_step(const Actor *a, int l, int t, int lift)
{
    if (wraps) return lift;
    return l >= 0 && t >= 0 && l + a->sizeX <= mapW * unitsX && t + a->sizeY <= mapH * unitsY ? lift : -1;
}

/* A character's step onto a new footprint by how it moves: the lift it'd be at, or -1. */
static int mover_step(const Actor *a, int fl, int ft, int l, int t, int lift)
{
    if (a->movement == 1) return sea_step(a, l, t, lift);
    if (a->movement == 2) return air_step(a, fl, ft, l, t, lift);
    if (a->movement == 4) return ghost_step(a, l, t, lift);
    cliffFromX = (fl + a->sizeX / 2) / unitsX; cliffFromY = (ft + a->sizeY / 2) / unitsY; cliffPlayer = 0; /* a cliff stops it (CliffStops) */
    int r = try_step(l, t, a->sizeX, a->sizeY, lift, a->sizeZ);
    cliffFromX = -1;
    return r;
}

/* A flier that can't fly (knocked out, asleep, paralyzed, killed) falls onto whatever is under it. */
static void fall_if_grounded(int actor)
{
    Actor *a = actor_of(actor);
    if (!a || a->gone || a->movement != 2 || a->lift <= 0) return;
    int hp = 1;
    vitals_hp(a->characterId, &hp);
    if (!vitals_dead(a->characterId) && hp > 0 && !vitals_has(a->characterId, 2 | 4)) return;
    int l, t;
    foot_at(a, a->px, a->py, &l, &t);
    static const Body *under[1024];
    int n = 0;
    BODIES_OVER(i, l, t, a->sizeX, a->sizeY) { if (n >= 1024) break; if (i != a->body) under[n++] = &bodies[i]; }
    int ground = floor_below(under, n, a->lift);
    if (ground >= a->lift) return;
    world_walk_cancel(actor);
    a->lift = ground;
    if (a->body >= 0) bodies[a->body].z = ground;
}

/* CanSweep: from one point to another the way walkers go (along X, then Y), half a unit at a time, each new footprint by the walking rules. */
static int can_sweep(const Actor *a, double fx, double fy, double tx, double ty, int fromLift, int *lift)
{
    *lift = fromLift;
    double x = fx, y = fy, step = UNIT / 2.0;
    int ll, lt;
    foot_at(a, x, y, &ll, &lt);
    for (int pass = 0; pass < 2; pass++)
        for (;;)
        {
            double remaining = pass == 0 ? tx - x : ty - y;
            if (fabs(remaining) < 0.01) break;
            double move = (remaining > 0 ? 1 : -1) * fmin(step, fabs(remaining));
            if (pass == 0) x += move; else y += move;
            int l, t;
            foot_at(a, x, y, &l, &t);
            if (l == ll && t == lt) continue;
            int nl = mover_step(a, ll, lt, l, t, *lift);
            if (nl < 0) return 0;
            *lift = nl; ll = l; lt = t;
        }
    return 1;
}

static int door_by_hand_early(const ObjectDef *d) { return u8View || (d->doorOpening != 2 && !d->notByHand); } /* (Ultima 8: every door opens by hand) */

static int can_stand_at(const Actor *a, int cx, int cy, int fromLift, int *lift)
{
    int l, t;
    foot_at(a, cell_cx(cx), cell_cy(cy), &l, &t);
    if (a->movement == 2)
    {
        /* a flier: any free band with room over the cell - the one nearest the height it's at */
        int lows[64], highs[64], n = free_bands(l, t, a->sizeX, a->sizeY, lows, highs, 64), best = -1;
        for (int i = 0; i < n; i++)
            if (highs[i] - lows[i] >= a->sizeZ)
            {
                int at = fromLift < lows[i] ? lows[i] : fromLift > highs[i] - a->sizeZ ? highs[i] - a->sizeZ : fromLift;
                if (best < 0 || abs(at - fromLift) < abs(best - fromLift)) best = at;
            }
        *lift = best;
        return best >= 0;
    }
    *lift = a->movement == 1 ? sea_step(a, l, t, fromLift) : a->movement == 4 ? ghost_step(a, l, t, fromLift) : try_step(l, t, a->sizeX, a->sizeY, fromLift, a->sizeZ);
    return *lift >= 0;
}

typedef struct Node { int x, y, f, lift, cost, from, open; double px, py; } Node; /* px, py: where in its cell the walker stands */
static int find_path_core(Actor *a, int gx, int gy, int goalFloor, int allowPartial, int besideOnly, int *pathX, int *pathY, signed char *offX, signed char *offY, int max);

static int heuristic(int ax, int ay, int bx, int by) { return abs(world_wrap_cells_x(ax - bx)) + abs(world_wrap_cells_y(ay - by)); }

static int door_sound(const Thing *d, const char *key)
{
    cJSON *o;
    cJSON_ArrayForEach(o, get(get(get(gameJson, "Project"), "Objects"), "Objects")) if (num(o, "Id", -2) == d->itemId) return num(get(o, "Door"), key, -1);
    return -1;
}
static int door_unlock_sound(const Thing *d) { int s = door_sound(d, "UnlockSoundResourceId"); return s >= 0 ? s : door_sound(d, "LockSoundResourceId"); }
static int door_lock_sound(const Thing *d) { int s = door_sound(d, "LockSoundResourceId"); return s >= 0 ? s : door_sound(d, "UnlockSoundResourceId"); }
static int actor_under_roof(const Actor *a);

static int (*holdsKey)(int actor, int doorUid); /* LocksHouseDoor: the key to its own door, carried (schedules.c) */
static int index_of_actor(const Actor *a);

static int (*breaksDoor)(int actor, int doorUid, int locked); /* WouldBreakDown (combat.c) */
static void (*bashDoor)(int actor, int doorUid);               /* a blow at it (combat.c) */

static void doors_passable(const Actor *a, int passable)
{
    for (int i = 0; i < thingCount; i++)
    {
        Thing *t = &things[i];
        if (t->gone || !t->def || t->def->type != T_DOOR || t->open || t->body < 0 || !door_by_hand_early(t->def)) continue;
        int breaks = a != &player && breaksDoor && breaksDoor(index_of_actor(a), t->uid, t->locked); /* it breaks it down on the way */
        if (!breaks && !a->human) continue; /* only the sentient open doors */
        if (!breaks && t->locked && !(holdsKey && a != &player && holdsKey(index_of_actor(a), t->uid))) continue;
        if (passable) bodies[t->body].z -= 1000000; else bodies[t->body].z += 1000000;
    }
}

/* FindPath: from where the walker is to the goal cell (on a floor when asked: 0 = whatever floor), or beside it when it's taken.
   Fills path (cells) and returns its length; -1 when there's no way (allowPartial: the reachable cell nearest the goal instead). */
static int find_path(Actor *a, int gx, int gy, int goalFloor, int allowPartial, int besideOnly, int *pathX, int *pathY, signed char *offX, signed char *offY, int max)
{
    doors_passable(a, 1); /* WorldBodiesForPathing: closed unlocked doors will be opened on the way */
    int length = find_path_core(a, gx, gy, goalFloor, allowPartial, besideOnly, pathX, pathY, offX, offY, max);
    doors_passable(a, 0);
    return length;
}

/* SpotsInCell: offsets from a cell's middle where a walker may stand in it - the middle, then each 8px step off it within the
   cell, nearest first. Walls built in 8px steps can leave the way between two cells off their middles (a doorway between
   wall pieces): then the nearest spot that can be stood on and walked to is used (FindPathAStar's pointAt). */
static int spotCount; static signed char spotX[64], spotY[64];
static void make_spots(void)
{
    spotCount = 0;
    int rx = tileW / UNIT / 2, ry = tileH / UNIT / 2;
    for (int j = -ry; j <= ry; j++)
        for (int i = -rx; i <= rx; i++)
        {
            int x = i * UNIT, y = j * UNIT;
            if (abs(x) * 2 >= tileW || abs(y) * 2 >= tileH || spotCount >= 64) continue;
            /* sorted as it goes: by |x| + |y|, then by |y| */
            int k = spotCount++;
            while (k > 0 && (abs(spotX[k - 1]) + abs(spotY[k - 1]) > abs(x) + abs(y) || (abs(spotX[k - 1]) + abs(spotY[k - 1]) == abs(x) + abs(y) && abs(spotY[k - 1]) > abs(y))))
            { spotX[k] = spotX[k - 1]; spotY[k] = spotY[k - 1]; k--; }
            spotX[k] = (signed char)x; spotY[k] = (signed char)y;
        }
}

/* Which node a square (on a floor) is: a table of the squares reached only, grown as they come - not one entry for every square of the
   map on every floor (10 MB for a 512 x 512 map, b856) */
typedef struct PathSlot { int key, node; } PathSlot;
static PathSlot *pathSlots; static int pathSlotCap, pathSlotUsed;
static void path_slots_clear(void)
{
    if (!pathSlots || pathSlotCap > 16384) { free(pathSlots); pathSlotCap = 2048; pathSlots = (PathSlot *)malloc(sizeof(PathSlot) * (size_t)pathSlotCap); }
    pathSlotUsed = 0;
    if (!pathSlots) { pathSlotCap = 0; return; }
    memset(pathSlots, 0xFF, sizeof(PathSlot) * (size_t)pathSlotCap);
}
static PathSlot *path_slot_at(int key)
{
    unsigned i = (unsigned)key * 2654435761u >> 7;
    for (;; i++) { PathSlot *s = &pathSlots[i & (unsigned)(pathSlotCap - 1)]; if (s->key == key || s->key == -1) return s; }
}
static int path_slot(int key) { return pathSlotCap ? path_slot_at(key)->node : -1; } /* -1: not reached yet */
static void path_slot_put(int key, int node)
{
    if (!pathSlotCap) return;
    if (pathSlotUsed * 2 >= pathSlotCap)
    {
        PathSlot *was = pathSlots; int n = pathSlotCap;
        PathSlot *more = (PathSlot *)malloc(sizeof(PathSlot) * (size_t)(n * 2));
        if (more)
        {
            pathSlots = more; pathSlotCap = n * 2;
            memset(more, 0xFF, sizeof(PathSlot) * (size_t)pathSlotCap);
            for (int i = 0; i < n; i++) if (was[i].key != -1) *path_slot_at(was[i].key) = was[i];
            free(was);
        }
        else if (pathSlotUsed + 1 >= n) return; /* (always one empty: the look for one ends) */
    }
    *path_slot_at(key) = (PathSlot){ key, node };
    pathSlotUsed++;
}

/* The open nodes, the least score first and of equals the first made - the one a look through all of them found, without the look (b854) */
typedef struct OpenEntry { int score, node; } OpenEntry;
static int open_before(OpenEntry a, OpenEntry b) { return a.score < b.score || (a.score == b.score && a.node < b.node); }
static OpenEntry *openHeap; static int openCount, openCap;
static void open_push(int score, int node)
{
    if (openCount == openCap) { openCap = openCap ? openCap * 2 : 1024; openHeap = (OpenEntry *)realloc(openHeap, sizeof(OpenEntry) * (size_t)openCap); }
    OpenEntry e = { score, node };
    int i = openCount++;
    while (i > 0 && open_before(e, openHeap[(i - 1) / 2])) { openHeap[i] = openHeap[(i - 1) / 2]; i = (i - 1) / 2; }
    openHeap[i] = e;
}
static OpenEntry open_pop(void)
{
    OpenEntry top = openHeap[0], last = openHeap[--openCount];
    int i = 0;
    for (;;)
    {
        int c = i * 2 + 1;
        if (c >= openCount) break;
        if (c + 1 < openCount && open_before(openHeap[c + 1], openHeap[c])) c++;
        if (!open_before(openHeap[c], last)) break;
        openHeap[i] = openHeap[c]; i = c;
    }
    openHeap[i] = last;
    return top;
}

static int find_path_core(Actor *a, int gx, int gy, int goalFloor, int allowPartial, int besideOnly, int *pathX, int *pathY, signed char *offX, signed char *offY, int max)
{
    if (!spotCount) make_spots();
    int own = lift_own_body(a);
    int sx = (int)floor(a->px / tileW), sy = (int)floor(a->py / tileH);
    int startF = goalFloor ? floor_of(a->lift) : 0;
    if (sx == gx && sy == gy && startF == goalFloor && !besideOnly) { put_own_body(a, own); return 0; }
    int goalLift, goalFree;
    if (besideOnly) goalFree = 0; /* heading for a thing: end beside it, never on it */
    else if (goalFloor) goalFree = can_stand_at(a, gx, gy, base_lift(goalFloor), &goalLift) && floor_of(goalLift) == goalFloor;
    else
    {
        /* anyLift: clear on the highest floor under it */
        int l, t;
        foot_at(a, cell_cx(gx), cell_cy(gy), &l, &t);
        goalFree = try_step(l, t, a->sizeX, a->sizeY, standing_lift(l, t, a->sizeX, a->sizeY, MAX_FLOORS), a->sizeZ) >= 0;
    }
    /* Nodes: a cell on a floor (floor 0 when none is asked for). */
    path_slots_clear();
    int cap = 6100, count = 0;
    Node *nodes = (Node *)malloc(sizeof(Node) * (size_t)cap);
#define KEY(x, y, f) (((f) * mapH + (y)) * mapW + (x))
#define H(n) (heuristic((n).x, (n).y, gx, gy) + (goalFloor ? abs((n).f - goalFloor) * LIFTS_PER_FLOOR : 0))
    nodes[count] = (Node){ sx, sy, startF, a->lift, 0, -1, 1, a->px, a->py };
    path_slot_put(KEY(sx, sy, startF), count++);
    int nearest = 0, nearestH = H(nodes[0]), found = -1, expansions = 0;
    openCount = 0; open_push(nodes[0].cost + H(nodes[0]), 0);
    while (expansions++ < 6000)
    {
        /* the open node with the least cost + estimate */
        int best = -1;
        while (openCount > 0 && best < 0)
        {
            OpenEntry e = open_pop();
            if (nodes[e.node].open && nodes[e.node].cost + H(nodes[e.node]) == e.score) best = e.node; /* (else reached a shorter way since: that one's in too) */
        }
        if (best < 0) break;
        Node cur = nodes[best];
        nodes[best].open = 0;
        int h = H(cur);
        if (h < nearestH) { nearest = best; nearestH = h; }
        if (cur.f == goalFloor && ((cur.x == gx && cur.y == gy && goalFree) || (!goalFree && heuristic(cur.x, cur.y, gx, gy) == 1 && (best != 0 || besideOnly)))) { found = best; break; }
        static const int DX[4] = { 1, -1, 0, 0 }, DY[4] = { 0, 0, 1, -1 };
        for (int d = 0; d < 4; d++)
        {
            int nx = cur.x + DX[d], ny = cur.y + DY[d], lift;
            double toX = cell_cx(cur.x) + DX[d] * tileW, toY = cell_cy(cur.y) + DY[d] * tileH; /* the next cell's middle, over the seam if it's there */
            if (wraps) { nx = (nx + mapW) % mapW; ny = (ny + mapH) % mapH; }
            if (nx < 0 || ny < 0 || nx >= mapW || ny >= mapH) continue;
            if (edge_stops(cur.x, cur.y, nx, ny, 0)) continue; /* a cliff's edge, a dungeon's wall (Schedules.cs EdgeStops) */
            int already = goalFloor ? -1 : path_slot(KEY(nx, ny, 0));
            if (already >= 0 && nodes[already].cost <= cur.cost + 1) continue;
            double fx = cur.px, fy = cur.py; /* from its spot in this cell */
            int spotOx = 0, spotOy = 0;
            if (a->movement)
            {
                int fl, ft, l, t;
                foot_at(a, fx, fy, &fl, &ft);
                foot_at(a, cell_cx(nx), cell_cy(ny), &l, &t);
                if ((lift = mover_step(a, fl, ft, l, t, cur.lift)) < 0) continue;
            }
            else
            {
                /* to its spot in the next: the next cell's middle first, else its other 8px spots, nearest first */
                int found1 = 0;
                for (int sp = 0; sp < spotCount && !found1; sp++)
                {
                    double tx = toX + spotX[sp], ty = toY + spotY[sp];
                    if (!goalFloor)
                    {
                        int l, t;
                        foot_at(a, tx, ty, &l, &t);
                        if ((lift = try_step(l, t, a->sizeX, a->sizeY, cur.lift, a->sizeZ)) < 0) continue;
                    }
                    if (!can_sweep(a, fx, fy, tx, ty, cur.lift, goalFloor ? &lift : &(int){ 0 })) continue;
                    spotOx = spotX[sp]; spotOy = spotY[sp]; found1 = 1;
                }
                if (!found1) continue;
            }
            int nf = goalFloor ? floor_of(lift) : 0, k = KEY(nx, ny, nf), cost = cur.cost + 1;
            int at = path_slot(k);
            if (at >= 0 && nodes[at].cost <= cost) continue;
            if (at < 0)
            {
                if (count == cap) { cap *= 2; nodes = (Node *)realloc(nodes, sizeof(Node) * (size_t)cap); }
                at = count++;
                path_slot_put(k, at);
            }
            nodes[at] = (Node){ nx, ny, nf, lift, cost, best, 1, cell_cx(nx) + spotOx, cell_cy(ny) + spotOy };
            open_push(cost + H(nodes[at]), at);
        }
    }
    int end = found >= 0 ? found : allowPartial && nearest != 0 ? nearest : -1, length = -1;
    if (end >= 0)
    {
        length = 0;
        for (int n = end; n > 0 && nodes[n].from >= 0; n = nodes[n].from) length++;
        if (length > max) length = max;
        int i = length;
        for (int n = end; n > 0 && nodes[n].from >= 0 && i > 0; n = nodes[n].from)
        {
            i--; pathX[i] = nodes[n].x; pathY[i] = nodes[n].y;
            if (offX) { offX[i] = (signed char)(nodes[n].px - cell_cx(nodes[n].x)); offY[i] = (signed char)(nodes[n].py - cell_cy(nodes[n].y)); }
        }
    }
#undef KEY
#undef H
    free(nodes);
    put_own_body(a, own);
    return length;
}

/* ---------------- The main character's walk (GameTestWindow.PlayerWalk.cs FindPlayerPath) ----------------
   A* in 8px steps from where the player really stands, so it threads a gap as narrow as the player wherever it lies in a cell (a hole in
   an upper floor, a passage in the top half of a row), which cell middle to cell middle never reaches. A turn costs a little more than a
   step: straight lines, no zigzag. In the goal cell the last point is its middle when there's room. The path is kept as its corners. */
typedef struct PlayerNode { double x, y; int lift, cost, from; signed char floor, dir, open; } PlayerNode;
typedef struct PlayerHeapEntry { int score, node; } PlayerHeapEntry;

static void player_heap_push(PlayerHeapEntry *heap, int *size, int score, int node)
{
    int i = (*size)++;
    while (i > 0)
    {
        int up = (i - 1) / 2;
        if (heap[up].score <= score) break;
        heap[i] = heap[up];
        i = up;
    }
    heap[i].score = score; heap[i].node = node;
}

static PlayerHeapEntry player_heap_pop(PlayerHeapEntry *heap, int *size)
{
    PlayerHeapEntry top = heap[0], last = heap[--*size];
    int i = 0;
    for (;;)
    {
        int child = i * 2 + 1;
        if (child >= *size) break;
        if (child + 1 < *size && heap[child + 1].score < heap[child].score) child++;
        if (heap[child].score >= last.score) break;
        heap[i] = heap[child];
        i = child;
    }
    heap[i] = last;
    return top;
}

#ifdef __mc68000__
#define PLAYER_PATH_NODES 12000 /* a 68k's memory and time */
#else
#define PLAYER_PATH_NODES 60000
#endif
#define PLAYER_HASH_SIZE (1 << 17)

static unsigned player_hash(long x4, long y4, int floorKey, int dir)
{
    unsigned long h = (unsigned long)x4 * 73856093ul ^ (unsigned long)y4 * 19349663ul ^ (unsigned long)(floorKey * 8 + dir + 1) * 83492791ul;
    return (unsigned)(h & (PLAYER_HASH_SIZE - 1));
}

static int find_player_path_core(Actor *a, int gx, int gy, int goalFloor, int besideOnly, int *pathX, int *pathY, signed char *offX, signed char *offY, int max)
{
    enum { StepCost = 2, TurnCost = 1 };
    static const int DX[4] = { 1, -1, 0, 0 }, DY[4] = { 0, 0, 1, -1 };
    int own = lift_own_body(a), goalLift, goalFree;
    double goalX = cell_cx(gx), goalY = cell_cy(gy);
    if (besideOnly) goalFree = 0;
    else if (goalFloor) goalFree = can_stand_at(a, gx, gy, base_lift(goalFloor), &goalLift) && floor_of(goalLift) == goalFloor;
    else
    {
        int l, t;
        foot_at(a, goalX, goalY, &l, &t);
        goalFree = try_step(l, t, a->sizeX, a->sizeY, a->lift, a->sizeZ) >= 0;
    }
    int cap = 4096, count = 0, heapSize = 0, heapCap = 8192, length = -1;
    PlayerNode *nodes = (PlayerNode *)malloc(sizeof(PlayerNode) * (size_t)cap);
    PlayerHeapEntry *heap = (PlayerHeapEntry *)malloc(sizeof(PlayerHeapEntry) * (size_t)heapCap);
    int *table = (int *)malloc(sizeof(int) * PLAYER_HASH_SIZE);
    if (!nodes || !heap || !table) { free(nodes); free(heap); free(table); put_own_body(a, own); return -1; }
    for (int i = 0; i < PLAYER_HASH_SIZE; i++) table[i] = -1;
#define FLOOR_KEY(lift) (goalFloor ? floor_of(lift) : 0)
#define PLAYER_H(x, y, f) (StepCost * ((int)floor((fabs(world_wrap_dx(goalX - (x))) + fabs(world_wrap_dy(goalY - (y)))) / UNIT + 0.5) + (goalFloor ? abs((f) - goalFloor) * LIFTS_PER_FLOOR : 0)))
    int startFloor = FLOOR_KEY(a->lift);
    nodes[0] = (PlayerNode){ a->px, a->py, a->lift, 0, -1, (signed char)startFloor, -1, 1 };
    table[player_hash((long)floor(a->px * 4 + 0.5), (long)floor(a->py * 4 + 0.5), startFloor, -1)] = 0;
    count = 1;
    player_heap_push(heap, &heapSize, PLAYER_H(a->px, a->py, startFloor), 0);
    int found = -1, expansions = 0;
    while (heapSize > 0 && expansions++ < PLAYER_PATH_NODES)
    {
        PlayerHeapEntry entry = player_heap_pop(heap, &heapSize);
        PlayerNode here = nodes[entry.node];
        if (entry.score != here.cost + PLAYER_H(here.x, here.y, here.floor)) continue; /* a better way here was found since */
        int cx = (int)floor(here.x / tileW), cy = (int)floor(here.y / tileH);
        int apart = heuristic(cx, cy, gx, gy);
        if (here.floor == goalFloor && (besideOnly ? apart == 1 : (apart == 0 || (!goalFree && apart == 1)))) { found = entry.node; break; }
        for (int d = 0; d < 4; d++)
        {
            double x = here.x + DX[d] * UNIT, y = here.y + DY[d] * UNIT;
            int lift;
            if (!can_sweep(a, here.x, here.y, x, y, here.lift, &lift)) continue; /* the step itself: stairs are climbed a lift at a time */
            if (wraps)
            {
                double w = mapW * (double)tileW, h = mapH * (double)tileH;
                if (x < 0) x += w; else if (x >= w) x -= w;
                if (y < 0) y += h; else if (y >= h) y -= h;
            }
            int nx = (int)floor(x / tileW), ny = (int)floor(y / tileH);
            if (nx < 0 || ny < 0 || nx >= mapW || ny >= mapH) continue;
            int floorThere = FLOOR_KEY(lift), cost = here.cost + StepCost + (here.dir >= 0 && here.dir != d ? TurnCost : 0);
            long x4 = (long)floor(x * 4 + 0.5), y4 = (long)floor(y * 4 + 0.5);
            unsigned slot = player_hash(x4, y4, floorThere, d);
            int at = -1;
            while (table[slot] >= 0)
            {
                PlayerNode *n = &nodes[table[slot]];
                if ((long)floor(n->x * 4 + 0.5) == x4 && (long)floor(n->y * 4 + 0.5) == y4 && n->floor == floorThere && n->dir == d) { at = table[slot]; break; }
                slot = (slot + 1) & (PLAYER_HASH_SIZE - 1);
            }
            if (at >= 0 && nodes[at].cost <= cost) continue;
            if (at < 0)
            {
                if (count >= PLAYER_PATH_NODES) continue;
                if (count == cap)
                {
                    PlayerNode *grown = (PlayerNode *)realloc(nodes, sizeof(PlayerNode) * (size_t)cap * 2);
                    if (!grown) continue;
                    nodes = grown; cap *= 2;
                }
                at = count++;
                table[slot] = at;
            }
            nodes[at] = (PlayerNode){ x, y, lift, cost, entry.node, (signed char)floorThere, (signed char)d, 1 };
            if (heapSize == heapCap)
            {
                PlayerHeapEntry *grown = (PlayerHeapEntry *)realloc(heap, sizeof(PlayerHeapEntry) * (size_t)heapCap * 2);
                if (!grown) continue;
                heap = grown; heapCap *= 2;
            }
            player_heap_push(heap, &heapSize, cost + PLAYER_H(x, y, floorThere), at);
        }
    }
    if (found >= 0)
    {
        /* corners only, last first: a point stays when the step after it goes another way */
        int kept = 0, nextDir = -2;
        double lastX = nodes[found].x, lastY = nodes[found].y;
        int cell = (int)floor(lastX / tileW), row = (int)floor(lastY / tileH), middleLift;
        double middleX = cell_cx(cell), middleY = cell_cy(row);
        int addMiddle = (fabs(middleX - lastX) > 0.01 || fabs(middleY - lastY) > 0.01)
            && can_sweep(a, lastX, lastY, middleX, middleY, nodes[found].lift, &middleLift) && FLOOR_KEY(middleLift) == nodes[found].floor;
        for (int n = found; n > 0; n = nodes[n].from)
        {
            if (nodes[n].dir != nextDir) kept++;
            nextDir = nodes[n].dir;
        }
        length = kept + (addMiddle ? 1 : 0);
        if (length > max) { kept -= length - max; length = max; } /* too long for one walk: as far as it goes, then planned again */
        int i = kept;
        int skip = 0;
        nextDir = -2;
        int total = 0;
        for (int n = found; n > 0; n = nodes[n].from) { if (nodes[n].dir != nextDir) total++; nextDir = nodes[n].dir; }
        skip = total - kept;
        nextDir = -2;
        for (int n = found; n > 0; n = nodes[n].from)
        {
            if (nodes[n].dir != nextDir)
            {
                if (skip > 0) skip--;
                else if (i > 0)
                {
                    i--;
                    pathX[i] = (int)floor(nodes[n].x / tileW); pathY[i] = (int)floor(nodes[n].y / tileH);
                    offX[i] = (signed char)(nodes[n].x - cell_cx(pathX[i])); offY[i] = (signed char)(nodes[n].y - cell_cy(pathY[i]));
                }
            }
            nextDir = nodes[n].dir;
        }
        if (addMiddle && length == kept + 1) { pathX[kept] = cell; pathY[kept] = row; offX[kept] = 0; offY[kept] = 0; }
    }
#undef FLOOR_KEY
#undef PLAYER_H
    free(nodes); free(heap); free(table);
    put_own_body(a, own);
    return length;
}

static int find_player_path(Actor *a, int gx, int gy, int goalFloor, int besideOnly, int *pathX, int *pathY, signed char *offX, signed char *offY, int max)
{
    doors_passable(a, 1); /* closed unlocked doors are opened on the way */
    int length = find_player_path_core(a, gx, gy, goalFloor, besideOnly, pathX, pathY, offX, offY, max);
    doors_passable(a, 0);
    return length;
}

#define MAX_PATH 512
typedef struct Walk { int active, count, at; int x[MAX_PATH], y[MAX_PATH]; signed char ox[MAX_PATH], oy[MAX_PATH]; int doorToClose, blocked, lockBehind; } Walk; /* ox, oy: its spot off the cell's middle */
static Walk *walks; /* one per actor */

static Walk *walk_of(int actor)
{
    if (!walks) walks = (Walk *)calloc((size_t)(npcCount + 1), sizeof(Walk));
    return actor >= 0 && actor <= npcCount ? &walks[actor] : NULL;
}

/* Starts a walk there (the player: first to the middle of the cell they stand in); 0 when there's no way just now. */
int world_actor_stationary(int actor) { Actor *a = actor_of(actor); return a && a->movement == 3; }

int world_walk_to(int actor, int x, int y, int goalFloor, int beside)
{
    Actor *a = actor_of(actor);
    Walk *w = walk_of(actor);
    if (!a || !w) return 0;
    if (a->movement == 3) return 0; /* Stationary: it never moves (Character Editor > Moves on) */
    a->flyPrefer = goalFloor ? base_lift(goalFloor) : a->levitateMs > 0 ? a->levitateLift : FLY_LIFT; /* levitating: at its own height */
    int n = actor == 0 && !a->movement ? find_player_path(a, x, y, goalFloor, beside, w->x + 1, w->y + 1, w->ox + 1, w->oy + 1, MAX_PATH - 1) /* in 8px steps, as Windows */
        : find_path(a, x, y, goalFloor, actor != 0, beside, w->x + 1, w->y + 1, w->ox + 1, w->oy + 1, MAX_PATH - 1);
    if (n < 0) return 0;
    w->x[0] = (int)floor(a->px / tileW); w->y[0] = (int)floor(a->py / tileH);
    w->ox[0] = (signed char)(a->px - cell_cx(w->x[0])); w->oy[0] = (signed char)(a->py - cell_cy(w->y[0])); /* from where it stands */
    w->count = n + 1; w->at = 0; w->active = 1;
    a->shownPose = -1;
    return 1;
}

int world_walking(int actor) { Walk *w = walk_of(actor); return w && w->active; }
int world_actor_walking_now(int actor) { Actor *a = actor_of(actor); return a && a->walkingNow; }

void world_walk_cancel(int actor) { Walk *w = walk_of(actor); Actor *a = actor_of(actor); if (w) w->active = 0; if (a) a->walkingNow = 0; }

void world_actor_cell(int actor, int *x, int *y, int *onFloor)
{
    Actor *a = actor_of(actor);
    if (!a) { *x = *y = -1; *onFloor = 1; return; }
    *x = (int)floor(a->px / tileW); *y = (int)floor(a->py / tileH); *onFloor = floor_of(a->lift);
}

/* Whether someone could stand on the cell (on that floor; 0 = any). */
int world_can_stand(int actor, int x, int y, int onFloor)
{
    Actor *a = actor_of(actor);
    if (!a || x < 0 || y < 0 || x >= mapW || y >= mapH) return 0;
    int own = lift_own_body(a), lift, ok;
    if (onFloor) ok = can_stand_at(a, x, y, base_lift(onFloor), &lift) && floor_of(lift) == onFloor;
    else ok = can_stand_at(a, x, y, a->lift, &lift);
    put_own_body(a, own);
    return ok;
}

static Thing *thing_by_uid(int uid);

static void door_set_open(Thing *t, int open)
{
    static int movingPartners;
    t->open = open;
    t->solid = t->def->solid && !open;
    door_move_start(t, open); /* its look takes its time */
    if (t->body >= 0)
    {
        if (open) { bodies[t->body].width = bodies[t->body].depth = 0; bodies[t->body].z = -100000; }
        else thing_box(t, &bodies[t->body]);
    }
    if (u8View || !t->def->withNeighbours || movingPartners) return; /* (Ultima 8: no double doors moving together) */
    /* a double door: the double doors right next to it (on its floor) follow */
    movingPartners = 1;
    for (int i = 0; i < thingCount; i++)
    {
        Thing *o = &things[i];
        if (o == t || o->gone || !o->def || o->def->type != T_DOOR || !o->def->withNeighbours || floor_of(o->z) != floor_of(t->z) || abs(o->x - t->x) > 1 || abs(o->y - t->y) > 1) continue;
        if (open && !o->open && !o->locked) door_set_open(o, 1);
        else if (!open && o->open) world_door_close(o->uid);
    }
    movingPartners = 0;
}

/* Opened by hand (a double-click, someone walking through)? Never a sliding door, nor one set Not by hand (a laser door's button). */
static int door_by_hand(const ObjectDef *d) { return u8View || (d->doorOpening != 2 && !d->notByHand); } /* (Ultima 8: every door opens by hand) */

int world_door_by_hand(int uid)
{
    Thing *t = thing_by_uid(uid);
    return !t || !t->def || t->def->type != T_DOOR || door_by_hand(t->def);
}

/* NpcOpensDoor: a human walking into a closed, unlocked door opens it (and will close it behind). */
static int open_door_in_way(Actor *a, Walk *w, int l, int t)
{
    if (!a->human || a == &player) return 0;
    for (int i = 0; i < thingCount; i++)
    {
        Thing *d = &things[i];
        if (d->gone || !d->def || d->def->type != T_DOOR || d->open || d->body < 0 || !door_by_hand(d->def)) continue;
        if (!overlaps(&bodies[d->body], l, t, a->sizeX, a->sizeY)) continue;
        if (!d->locked && breaksDoor && breaksDoor(index_of_actor(a), d->uid, 0)) return 0; /* it'd rather break it down */
        if (d->locked)
        {
            /* its own door, key in hand: unlocked to get through (and locked again behind it once outside) */
            if (!holdsKey || !holdsKey(index_of_actor(a), d->uid)) continue;
            d->locked = 0;
            world_sound_at_thing(door_unlock_sound(d), d->uid);
            w->lockBehind = 1;
        }
        door_set_open(d, 1);
        w->doorToClose = d->uid;
        return 1;
    }
    return 0;
}

/* NpcBashesDoor: a walker blocked by a door it would break down hits it - a blow every two standard delays - until it breaks. */
static int bash_door_in_way(int actor, Actor *a, int l, int t, double seconds)
{
    if (a == &player || !breaksDoor || !bashDoor) return 0;
    for (int i = 0; i < thingCount; i++)
    {
        Thing *d = &things[i];
        if (d->gone || !d->def || d->def->type != T_DOOR || d->open || d->body < 0 || !door_by_hand(d->def) || !overlaps(&bodies[d->body], l, t, a->sizeX, a->sizeY)) continue;
        if (!breaksDoor(actor, d->uid, d->locked)) return 0;
        a->walkingNow = 0;
        if ((a->bashMs -= seconds * 1000) > 0) return 1;
        a->bashMs = 400;
        bashDoor(actor, d->uid);
        return 1;
    }
    return 0;
}

void world_set_door_breaker(int (*breaks)(int actor, int doorUid, int locked), void (*bash)(int actor, int doorUid)) { breaksDoor = breaks; bashDoor = bash; }

/* CloseDoorsBehindNpcs: once clear of the doorway (a tile all round), the door is closed again - unless someone is in it. */
static void close_doors_behind(void)
{
    for (int i = 0; i <= npcCount; i++)
    {
        Walk *w = walk_of(i);
        Actor *a = actor_of(i);
        if (!w || !a || !w->doorToClose) continue;
        Thing *d = thing_by_uid(w->doorToClose);
        if (!d || !d->open) { w->doorToClose = 0; continue; }
        Body b;
        thing_box(d, &b);
        int l, t;
        foot_at(a, a->px, a->py, &l, &t);
        Body doorway = { b.left - 1, b.top - 1, b.width + 2, b.depth + 2, 0, 0 };
        if (overlaps(&doorway, l, t, a->sizeX, a->sizeY)) continue;
        int blocked = 0;
        for (int k = 0; k <= npcCount && !blocked; k++)
        {
            Actor *o = actor_of(k);
            int ol, ot;
            foot_at(o, o->px, o->py, &ol, &ot);
            if (overlaps(&b, ol, ot, o->sizeX, o->sizeY)) blocked = 1;
        }
        if (blocked) continue; /* someone in the doorway: next frame */
        door_set_open(d, 0);
        w->doorToClose = 0;
        /* LockBehindIfLeaving: its own door, and it's now outside (nothing over its head) */
        if (holdsKey && holdsKey(i, d->uid) && !actor_under_roof(a)) { d->locked = 1; world_sound_at_thing(door_lock_sound(d), d->uid); }
        w->lockBehind = 0;
    }
}

/* One frame of a walk: toward the next cell's middle, one axis at a time, never past it; blocked: it stops. */
static void step_walk(int actor, double seconds)
{
    Actor *a = actor_of(actor);
    Walk *w = walk_of(actor);
    if (!a || !w || !w->active) return;
    double budget = TILES_PER_SECOND * tileW * seconds;
    while (budget > 0.0001)
    {
        if (w->at >= w->count) { w->active = 0; a->walkingNow = 0; return; }
        double gx = cell_cx(w->x[w->at]) + w->ox[w->at], gy = cell_cy(w->y[w->at]) + w->oy[w->at]; /* its spot in that cell */
        double rx = world_wrap_dx(gx - a->px), ry = world_wrap_dy(gy - a->py);
        if (fabs(rx) < 0.01 && fabs(ry) < 0.01) { a->px = gx; a->py = gy; w->at++; continue; }
        int alongX = fabs(rx) > 0.01;
        double remaining = alongX ? rx : ry, move = fmin(fmin(fabs(remaining), budget), UNIT / 2.0); /* half a unit at a time, as at Windows' 60 frames a second: a slow frame never takes a stair's two lifts at once */
        a->facing = alongX ? (remaining > 0 ? DIR_E : DIR_W) : (remaining > 0 ? DIR_S : DIR_N);
        double nx = a->px + (alongX ? (remaining > 0 ? move : -move) : 0), ny = a->py + (alongX ? 0 : (remaining > 0 ? move : -move));
        int intoCell = (int)floor(nx / tileW) != (int)floor(a->px / tileW) || (int)floor(ny / tileH) != (int)floor(a->py / tileH);
        if (intoCell && !u6_turn_may_step(actor)) { a->walkingNow = 0; return; } /* Ultima 6 turn by turn: no step left this round (u6.c, Nuvie) */
        int l0, t0, l1, t1;
        foot_at(a, a->px, a->py, &l0, &t0);
        foot_at(a, nx, ny, &l1, &t1);
        if (l1 != l0 || t1 != t0)
        {
            int own = lift_own_body(a);
            int lift = mover_step(a, l0, t0, l1, t1, a->lift);
            put_own_body(a, own);
            if (a->movement == 2 && lift >= 0 && lift != a->lift)
            {
                /* ClimbToward: up or down a lift every 25 ms, inside its own cell, then the step */
                a->climbMs += seconds * 1000;
                while (a->climbMs >= 25 && a->lift != lift) { a->climbMs -= 25; a->lift += lift > a->lift ? 1 : -1; }
                if (a->body >= 0) bodies[a->body].z = a->lift;
                a->walkingNow = 1;
                if (a->lift != lift) return;
                a->climbMs = 0;
            }
            if (lift < 0 && open_door_in_way(a, w, l1, t1)) return; /* a closed, unlocked door: opened, on next frame */
            if (lift < 0 && bash_door_in_way(actor, a, l1, t1, seconds)) return; /* a door of a side it's hostile to: broken down */
            if (lift < 0 && ask_aside(actor, l1, t1, alongX ? (remaining > 0 ? 1 : -1) : 0, alongX ? 0 : (remaining > 0 ? 1 : -1))) return; /* someone in the way moved aside (or swapped): on next frame */
            if (lift < 0) { w->active = 0; w->blocked = 1; a->walkingNow = 0; return; } /* something in the way: stop, think again */
            a->lift = lift;
            if (a->body >= 0) { bodies[a->body].left = l1; bodies[a->body].top = t1; bodies[a->body].z = lift; }
        }
        a->px = nx; a->py = ny;
        if (intoCell) u6_turn_stepped(actor);
        wrap_actor(a, actor == 0);
        a->walkingNow = 1;
        budget -= move;
    }
}

/* Each frame: everyone walking somewhere takes their step (the player's own keys cancel theirs). */
void world_walks_update(double seconds)
{
    for (int i = 0; i <= npcCount; i++) if (!magic_frozen(i)) step_walk(i, seconds); /* Time Stop: everyone but the party stands still */
    for (int i = 1; i <= npcCount; i++) fall_if_grounded(i);
    close_doors_behind();
}

/* ---------------- Things on the map, for items (Pickup / Drop / Give Item) ---------------- */

static Thing *thing_by_uid(int uid)
{
    static int lastAt[1024]; /* where each was found last: most calls ask again about the same ones */
    int k = uid & 1023, at = lastAt[k];
    if (at < thingCount && things[at].uid == uid && !things[at].gone) return &things[at];
    for (int i = 0; i < thingCount; i++) if (things[i].uid == uid && !things[i].gone) { lastAt[k] = i; return &things[i]; }
    return NULL;
}

static int cells_apart(int ax, int ay, int bx, int by) { int dx = abs(ax - bx), dy = abs(ay - by); return dx > dy ? dx : dy; }

/* ThingOf: an object - the very one if it's still there, else the same kind of object within 2 cells of where it was. */
int world_find_object(int instanceId, int objectId, int x, int y)
{
    int best = -1, bestApart = 3;
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || t->category != 4 || t->itemId != objectId) continue;
        if (t->instanceId == instanceId) return t->uid;
        int apart = cells_apart(t->x, t->y, x, y);
        if (apart <= 2 && apart < bestApart) { bestApart = apart; best = t->uid; }
    }
    return best;
}

/* ThingOf: a book or container of that kind within 2 cells of where it was, the nearest. */
int world_find_item(int category, int itemId, int x, int y)
{
    int best = -1, bestApart = 3;
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || t->category != category || t->itemId != itemId) continue;
        int apart = cells_apart(t->x, t->y, x, y);
        if (apart <= 2 && apart < bestApart) { bestApart = apart; best = t->uid; }
    }
    return best;
}

int world_thing_there(int uid) { return thing_by_uid(uid) != NULL; }

/* Find Thing (GameTestWindow.FindThing.cs): a thing's handle - an object's own number on the map, a book's or
   container's (a body's) 1000000 + its number; one without a number yet gets one now. */
#define ITEM_HANDLE_BASE 1000000
int world_thing_handle(int uid)
{
    Thing *t = thing_by_uid(uid);
    if (!t) return -1;
    if (t->instanceId <= 0)
    {
        int top = 0;
        for (int i = 0; i < thingCount; i++) if (things[i].instanceId > top) top = things[i].instanceId;
        t->instanceId = top + 1;
    }
    return t->category == 4 ? t->instanceId : ITEM_HANDLE_BASE + t->instanceId;
}

int world_thing_by_handle(int handle)
{
    if (handle <= 0) return -1;
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone) continue;
        if (handle < ITEM_HANDLE_BASE ? (t->category == 4 && t->instanceId == handle) : (t->category != 4 && t->instanceId == handle - ITEM_HANDLE_BASE)) return t->uid;
    }
    return -1;
}

int world_find_nearest(int category, int itemId, int x, int y, int onFloor)
{
    int best = -1, bestScore = 0;
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || t->category != category || t->itemId != itemId) continue;
        int score = (floor_of(t->z) == onFloor ? 0 : 1000000) + cells_apart(t->x, t->y, x, y);
        if (best < 0 || score < bestScore) { best = t->uid; bestScore = score; }
    }
    return best;
}

int world_thing_on_top(int x, int y, int onFloor)
{
    int best = -1, bestZ = 0;
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || t->x != x || t->y != y || floor_of(t->z) != onFloor) continue;
        if (t->def && (t->def->type == 1 || t->def->type == 24)) continue; /* tiles and roofs */
        if (best < 0 || t->z > bestZ) { best = t->uid; bestZ = t->z; }
    }
    return best;
}

void world_thing_info(int uid, int *category, int *itemId, int *quantity, int *x, int *y, int *instanceId)
{
    const Thing *t = thing_by_uid(uid);
    *category = t ? t->category : -1; *itemId = t ? t->itemId : -1; *quantity = t ? t->quantity : 0;
    *x = t ? t->x : -1; *y = t ? t->y : -1; *instanceId = t ? t->instanceId : 0;
}

/* Picked up: off the map (what rested on it comes down). */
void world_thing_remove(int uid)
{
    Thing *t = thing_by_uid(uid);
    if (!t) return;
    t->gone = 1;
    Body b;
    thing_box(t, &b);
    if (t->body >= 0) for (int k = 0; k < (t->bodyN > 0 ? t->bodyN : 1); k++) { bodies[t->body + k].width = bodies[t->body + k].depth = 0; bodies[t->body + k].z = -100000; }
    (void)b;
    settle_all(); /* whatever rested on it falls */
}

/* Put down at a cell (PutDownAt): resting on whatever is there, on that floor. Returns its uid (-1 if it can't be shown). */
static const Sprite *body_look(int characterId, int *sizeX, int *sizeY);

int world_thing_put(int category, int itemId, int quantity, int x, int y, int onFloor)
{
    if (thingCount >= thingCap) { thingCap *= 2; things = (Thing *)realloc(things, sizeof(Thing) * (size_t)thingCap); }
    if (bodyCount + 1 >= bodyCap) { bodyCap *= 2; bodies = (Body *)realloc(bodies, sizeof(Body) * (size_t)bodyCap); }
    Thing *t = &things[thingCount];
    memset(t, 0, sizeof *t);
    t->uid = nextUid++; t->category = category; t->itemId = itemId; t->quantity = quantity > 0 ? quantity : 1;
    t->x = x; t->y = y; t->facing = DIR_S; t->burnLeft = -1;
    if (category == 4)
    {
        const ObjectDef *d = def_of(itemId);
        if (!d) return -1;
        t->def = d;
        t->sizeX = d->sizeX; t->sizeY = d->sizeY;
        int flat = d->type == T_TRAP || (d->type == T_TILE && !d->solid);
        t->sizeZ = flat ? 0 : d->sizeZ;
        t->solid = d->solid; t->solidOffX = d->solidOffX; t->solidOffY = d->solidOffY;
        t->open = d->type == T_DOOR && d->doorStartsOpen; t->lit = d->type == T_LIGHT && d->lightStartsLit;
        t->liquid = d->type == T_LIQUID ? d->liquidStart : -1;
    }
    else if (category == 5 && itemId <= -1000)
    {
        /* a body put down again: looking as it did, not solid, walked over (world_put_body) */
        t->sprite = body_look(-1000 - itemId, &t->sizeX, &t->sizeY);
        t->sizeZ = 1;
    }
    else
    {
        cJSON *data = NULL, *c;
        cJSON *source = category == 5 ? containersJson : booksJson;
        cJSON_ArrayForEach(c, source) if (num(c, "Id", -2) == itemId) data = c;
        if (!data) return -1;
        t->sprite = sprite_find(str(data, "SpriteGroup"), str(data, "SpriteName"));
        t->sizeX = num(data, "SizeX", 1); t->sizeY = num(data, "SizeY", 1); t->sizeZ = num(data, "SizeZ", 1);
        t->solid = flag(data, "IsSolid"); t->solidOffX = num(data, "SolidOffsetX", 0); t->solidOffY = num(data, "SolidOffsetY", 0);
    }
    if (t->sizeX < 1) t->sizeX = 1;
    if (t->sizeY < 1) t->sizeY = 1;
    Body b;
    thing_box(t, &b);
    t->z = standing_lift(b.left, b.top, b.width, b.depth, onFloor);
    t->homeFloor = onFloor;
    if (category == 4) t->elevates = t->def->elevates;
    else { cJSON *data = NULL, *c; cJSON *source = category == 5 ? containersJson : booksJson; cJSON_ArrayForEach(c, source) if (num(c, "Id", -2) == itemId) data = c; t->elevates = flag(data, "AllowElevation"); }
    thingCount++;
    add_thing_body(t);
    settle_all();
    return t->uid;
}

void world_thing_spot(int uid, int *x, int *y, int *offX, int *offY, int *z)
{
    const Thing *t = thing_by_uid(uid);
    *x = t ? t->x : -1; *y = t ? t->y : -1; *offX = t ? t->offX : 0; *offY = t ? t->offY : 0; *z = t ? t->z : 0;
}

int world_thing_copy_at(int fromUid, int quantity, int x, int y, int offX, int offY, int z)
{
    int i = 0;
    while (i < thingCount && things[i].uid != fromUid) i++; /* gone too: it may have been picked up */
    if (i >= thingCount) return -1;
    int category = things[i].category, itemId = things[i].itemId;
    int uid = world_thing_put(category, itemId, quantity, x, y, floor_of(z < 0 ? 0 : z));
    if (uid < 0) return -1;
    Thing *from = &things[i], *t = thing_by_uid(uid); /* after the put: the array may have moved */
    t->offX = offX; t->offY = offY; t->z = z; t->homeFloor = floor_of(z < 0 ? 0 : z);
    t->facing = from->facing; t->lit = from->lit; t->spent = from->spent; t->burnLeft = from->burnLeft; t->liquid = from->liquid;
    t->hangs = from->hangs; t->staysPut = from->staysPut; t->liesUnder = from->liesUnder;
    if (t->body >= 0) thing_box(t, &bodies[t->body]);
    settle_all();
    return uid;
}

/* How long a pose plays once as they face now (PoseLengthMs): its frames' times, 500 when it has none. */
int world_pose_length(int actor, const char *pose)
{
    Actor *a = actor_of(actor);
    if (!a) return 500;
    for (int i = 0; i < a->poseCount; i++)
        if (strcmp(a->poses[i].name, pose) == 0 && a->poses[i].dirs[slot_of(a->facing)]) return a->poses[i].dirs[slot_of(a->facing)]->totalMs > 0 ? a->poses[i].dirs[slot_of(a->facing)]->totalMs : 500;
    return 500;
}

/* FaceCell: turned toward a cell, in a pose. */
void world_face_cell(int actor, int x, int y, const char *pose)
{
    Actor *a = actor_of(actor);
    if (!a) return;
    double dx = x * tileW + tileW / 2.0 - a->px, dy = y * tileH + tileH / 2.0 - a->py;
    world_set_pose(actor, pose, fabs(dx) > fabs(dy) ? (dx > 0 ? DIR_E : DIR_W) : (dy > 0 ? DIR_S : DIR_N));
}

/* ---------------- Words over someone's head (Show Bark, ShowFloatingText) ---------------- */

typedef struct Bark { int actor; char text[160]; uint32_t until; char font[48]; } Bark;
static Bark barks[16];

void world_bark_font(int actor, const char *text, int ms, const char *font);
void world_bark(int actor, const char *text, int ms) { world_bark_font(actor, text, ms, NULL); }
/* A bark in a font of its own (Show Bark's Language not understood: the language's font). */
void world_bark_font(int actor, const char *text, int ms, const char *font)
{
    /* Ultima 6 has no floating text (the user, 2026-12-30): "Name: words" in the text area, as Windows / the IIgs (b1133) */
    if (u6_on() && !u6_is_u5() && u6_talking()) { const char *bn = world_actor_name(actor); u6_say(u6_wordf("SaysLine", text, bn ? bn : "")); return; }
    int slot = -1;
    for (int i = 0; i < 16 && slot < 0; i++) if (barks[i].until > lastMs && barks[i].actor == actor) slot = i; /* Exult's add_text: their earlier words go */
    for (int i = 0; i < 16 && slot < 0; i++) if (barks[i].until <= lastMs) slot = i;
    if (slot < 0) slot = 0;
    barks[slot].actor = actor;
    snprintf(barks[slot].text, sizeof barks[slot].text, "%s", text);
    barks[slot].until = lastMs + (uint32_t)(ms > 0 ? ms : 1000);
    snprintf(barks[slot].font, sizeof barks[slot].font, "%s", font ? font : "");
}

static void draw_thing_barks(uint32_t *pixels);

/* Drawn over everything: centred over the head, 2 pixels above the picture (GameTextLabel in the InGameFont). */
static void draw_effects(uint32_t *pixels);
static void draw_splashes(uint32_t *pixels);
static void draw_hurled(uint32_t *pixels);

static void draw_hit_outline(uint32_t *pixels);

void world_draw_barks(uint32_t *pixels)
{
    draw_hit_outline(pixels);
    draw_effects(pixels);
    if (u8View) draw_splashes(pixels); /* Ultima 8: water and lava splashes */
    draw_hurled(pixels); /* things in the air (Burst) */
    draw_thing_barks(pixels);
    const Font *fIn = font_get("InGameFont");
    for (int i = 0; i < 16; i++)
    {
        if (barks[i].until <= lastMs || !barks[i].text[0]) continue;
        const Actor *a = actor_of(barks[i].actor);
        if (!a) continue;
        const Font *f = barks[i].font[0] && font_get(barks[i].font) ? font_get(barks[i].font) : fIn;
        const char *ff = NULL; uint32_t fc = 0; /* Ultima 6: System Settings > Floating Text (b1137) */
        if (!barks[i].font[0] && u6_floating_style(&ff, &fc) && ff && font_get(ff)) f = font_get(ff);
        const Picture *pic = sprite_picture_at(a->idle[slot_of(a->facing)], 0);
        int h = pic ? (pic->height + UNIT - 1) / UNIT * UNIT : tileH;
        int w = font_text_width(f, barks[i].text);
        int x = (int)floor(a->px - cameraX - w / 2.0), y = (int)floor(a->py + tileH / 2.0 - h - font_line_height(f) - 2 - a->lift * LIFT_SHIFT - cameraY);
        int rx, ry, rw, rh;
        if (u8View && drawn_rect_of(barks[i].actor, 0, &rx, &ry, &rw, &rh)) { x = rx + rw / 2 - w / 2; y = ry - font_line_height(f) - 2; } /* Ultima 8: over where it is drawn */
        font_draw(f, pixels, x, y, barks[i].text, fc);
    }
}

const char *world_map_name(void) { return mapName; }
int world_actor_facing(int actor) { Actor *a = actor_of(actor); return a ? a->facing : DIR_S; }

/* LightAround: Get_light_strength summed over the lit lights on screen (6 tiles round it too), and the strongest kind among them. */
int world_light_strength(int *gives)
{
    int total = 0;
    *gives = 0;
    double margin = 6 * UNIT;
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || !t->lit || !t->def || t->def->type != T_LIGHT) continue;
        double x = t->x * tileW + tileW / 2.0, y = t->y * tileH + tileH / 2.0;
        if (x < cameraX - margin || x > cameraX + SCREEN_W + margin || y < cameraY - margin || y > cameraY + SCREEN_H + margin) continue;
        const Actor *eye = light_eye();
        int dx = (int)fabs(floor((x - eye->px) / UNIT + 0.5)), dy = (int)fabs(floor((y - eye->py) / UNIT + 0.5));
        int strength = 75 - 2 * dx - 3 * dy;
        if (strength <= 0) continue;
        total += strength * t->def->brightness;
        if (strength * t->def->brightness > 0 && t->def->gives > *gives) *gives = t->def->gives;
    }
    /* every lit light a party member - or whoever the view follows - holds in a hand */
    const Actor *heldEye = light_eye();
    for (int a = 0; a <= npcCount; a++)
    {
        Actor *who = actor_of(a);
        if (!who) continue;
        if (!items_in_party(who->characterId) && !(cameraFollow > 0 && a == cameraFollow)) continue;
        int dx = (int)fabs(floor((who->px - heldEye->px) / UNIT + 0.5)), dy = (int)fabs(floor((who->py - heldEye->py) / UNIT + 0.5));
        int strength = 75 - 2 * dx - 3 * dy;
        if (strength <= 0) continue;
        int brightness[3], lightGives[3], n = items_hand_lights(who->characterId, brightness, lightGives); /* two hands and Magic light */
        for (int k = 0; k < n; k++)
        {
            total += strength * brightness[k];
            if (strength * brightness[k] > 0 && lightGives[k] > *gives) *gives = lightGives[k];
        }
    }
    return total;
}

void world_actor_pixel(int actor, double *px, double *py) { Actor *a = actor_of(actor); *px = a ? a->px : 0; *py = a ? a->py : 0; }
int world_tile_w(void) { return tileW; }
int world_tile_h(void) { return tileH; }
int world_map_w(void) { return mapW; }
int world_map_h(void) { return mapH; }
/* Whether its last walk was stopped by something in the way (asked once: the answer is cleared). */
int world_walk_blocked(int actor) { Walk *w = walk_of(actor); int b = w && w->blocked; if (w) w->blocked = 0; return b; }
/* On the screen, enlarged by margin pixels all round. */
int world_on_screen(double px, double py, double margin)
{
    if (u8View) { double sx = u8_sx(px, py), sy = u8_sy(px, py); px = sx; py = sy; } /* Ultima 8: where it is drawn - the camera is on the screen */
    return px >= cameraX - margin && px <= cameraX + SCREEN_W + margin && py >= cameraY - margin && py <= cameraY + SCREEN_H + margin;
}
void world_view_center(double *x, double *y) { *x = cameraX + viewX + viewW / 2.0; *y = cameraY + viewY + viewH / 2.0; }

/* ---------------- Chairs and beds (GameTestWindow.Furniture, from Exult's Sit / Sleep schedules) ---------------- */

typedef struct Seat { int uid, spot, bed; double fromX, fromY; int fromLift; } Seat;
static Seat *seats;       /* per actor: uid 0 = not seated */
static Seat *heading;     /* per actor: the chair or bed it's walking to */

static void seats_ready(void)
{
    if (!seats) { seats = (Seat *)calloc((size_t)npcCount + 2, sizeof(Seat)); heading = (Seat *)calloc((size_t)npcCount + 2, sizeof(Seat)); }
}

/* ResolveDirection: the facing whose look and spots are used - its own, else South, else any set. */
static int furniture_facing(const ObjectDef *d, int facing)
{
    if (d->facing[facing]) return facing;
    if (d->facing[DIR_S]) return DIR_S;
    for (int i = 0; i < 8; i++) if (d->facing[i]) return i;
    return -1;
}

static int spot_count(const Thing *t)
{
    int f = furniture_facing(t->def, t->facing);
    if (f < 0) return 0;
    return t->def->spotCount[f] > 0 ? t->def->spotCount[f] : 1; /* none set: one in the middle of its picture */
}

/* Where someone in this spot has their feet (world pixels, without the lift shift), and the lift. */
static int spot_position(const Thing *t, int spot, double *x, double *y, int *lift)
{
    const Picture *pic = sprite_picture_at(look_of(t), 0);
    if (!pic || spot < 0 || spot >= spot_count(t)) return 0;
    int f = furniture_facing(t->def, t->facing);
    double sx = pic->width / 2.0, sy = pic->height;
    if (t->def->spotCount[f] > 0) { sx = t->def->spotX[f][spot]; sy = t->def->spotY[f][spot]; }
    int qw = (pic->width + UNIT - 1) / UNIT * UNIT, qh = (pic->height + UNIT - 1) / UNIT * UNIT;
    double left = t->x * tileW + (tileW - qw) / 2 + t->offX * UNIT, top = (t->y + 1) * tileH - qh + t->offY * UNIT;
    double scale = fmin((double)qw / pic->width, (double)qh / pic->height);
    double insetX = (qw - pic->width * scale) / 2, insetY = (qh - pic->height * scale) / 2;
    *x = left + insetX + sx * scale; *y = top + insetY + sy * scale; *lift = t->z;
    return 1;
}

static int spot_taken(int uid, int spot, int except)
{
    for (int a = 0; a <= npcCount; a++)
        if (a != except && ((seats[a].uid == uid && seats[a].spot == spot) || (heading[a].uid == uid && heading[a].spot == spot))) return 1;
    return 0;
}

static int nearest_free_spot(const Thing *t, double x, double y, int who)
{
    int best = -1;
    double bestDistance = 1e30;
    for (int i = 0; i < spot_count(t); i++)
    {
        double px, py; int lift;
        if (spot_taken(t->uid, i, who) || !spot_position(t, i, &px, &py, &lift)) continue;
        double d = fabs(px - x) + fabs(py - y);
        if (d < bestDistance) { bestDistance = d; best = i; }
    }
    return best;
}

static Thing *cover_of(const Thing *bed)
{
    if (!bed->def || bed->def->coverId < 0) return NULL;
    for (int i = 0; i < thingCount; i++)
    {
        Thing *c = &things[i];
        if (!c->gone && c->category == 4 && c->itemId == bed->def->coverId && c->x == bed->x && c->y == bed->y) return c;
    }
    return NULL;
}

/* Exult Sleep_schedule: the cover turned down over a sleeper (its second frame), or the bed made again (its first). */
/* Exult's cover turned down / the bed made; Ultima 6 (Nuvie U6Actor::wt_sleep): a bed with a "someone asleep in it" look shows it
   and its sleeper isn't drawn (U6GameWindow.Furniture.cs SetCover). */
static void set_cover(const Thing *bed, int turnedDown)
{
    int f = furniture_facing(bed->def, bed->facing);
    if (f >= 0 && bed->def->slept[f]) ((Thing *)bed)->sleptIn = turnedDown;
    Thing *c = cover_of(bed); if (c) c->fixedFrame = turnedDown ? 2 : 1;
}
static int asleep_in_bed_look(int actor)
{
    if (!seats || actor < 0 || actor > npcCount || !seats[actor].uid || !seats[actor].bed) return 0; /* (no one has sat down yet on this map: none made) */
    const Thing *t = thing_by_uid(seats[actor].uid);
    return t && t->sleptIn;
}

static int someone_on(int uid) { for (int a = 0; seats && a <= npcCount; a++) if (seats[a].uid == uid) return 1; return 0; }

/* Not Exult (which lets you): a chair or bed someone is sitting or lying on, or walking to, is too heavy to move. */
int world_thing_occupied(int uid)
{
    seats_ready();
    for (int a = 0; a <= npcCount; a++) if (seats[a].uid == uid || heading[a].uid == uid) return 1;
    return 0;
}

/* Sits or lies them down on the spot. */
static void take_seat(int actor, Thing *t, int spot)
{
    Actor *a = actor_of(actor);
    double x, y; int lift;
    if (!a || !spot_position(t, spot, &x, &y, &lift)) return;
    int bed = t->def->type == T_BED || t->def->type == T_BEDROLL;
    seats[actor] = (Seat){ t->uid, spot, bed, a->px, a->py, a->lift };
    a->px = x; a->py = y - tileH / 2.0; a->lift = lift;
    if (a->body >= 0) bodies[a->body].z = -100000; /* in the chair: not in anyone's way as a standing body */
    int f = furniture_facing(t->def, t->facing);
    world_set_pose(actor, bed ? "Sleeping" : "Sit", f >= 0 ? f : t->facing);
    if (bed) set_cover(t, 1);
    world_furniture_event(t->uid, 9, actor); /* By Enter on the chair or bed */
    if (actor == 0 && bed) mechanisms_lay_down(t->uid); /* the slider: how many hours (Exult's rest) */
}

/* Gets up: back where they stood, standing; a bed is made again. */
void world_stand_up(int actor)
{
    seats_ready();
    heading[actor].uid = 0;
    Seat s = seats[actor];
    if (!s.uid) return;
    seats[actor].uid = 0;
    Thing *t = thing_by_uid(s.uid);
    if (t && s.bed && !someone_on(s.uid)) set_cover(t, 0);
    Actor *a = actor_of(actor);
    a->px = s.fromX; a->py = s.fromY; a->lift = s.fromLift;
    if (a->body >= 0)
    {
        int l, tp;
        foot_at(a, a->px, a->py, &l, &tp);
        bodies[a->body].left = l; bodies[a->body].top = tp; bodies[a->body].z = a->lift;
    }
    world_set_pose(actor, "Idle", -1);
    if (t) world_furniture_event(t->uid, 11, actor); /* By Exit */
}

int world_seated(int actor) { seats_ready(); return seats[actor].uid != 0; }
/* The world waiting for the avatar's turn (Ultima 6): whoever was stopped half way between two squares goes on to the middle of its own -
   as the Apple IIgs, where everyone is always on a square (SettleOnSquares, b868: two slimes side by side showed a gap). */
void world_settle_on_squares(double ms)
{
    double by = tileW * ms / 160;
    for (int i = 0; i < npcCount; i++)
    {
        Actor *a = &npcs[i];
        if (a->gone || vitals_dead(a->characterId) || world_seated(i + 1)) continue;
        double tx = floor(a->px / tileW) * tileW + tileW / 2.0, ty = floor(a->py / tileH) * tileH + tileH / 2.0, dx = tx - a->px, dy = ty - a->py;
        if (fabs(dx) < 0.01 && fabs(dy) < 0.01) continue;
        a->px += dx > by ? by : dx < -by ? -by : dx;
        a->py += dy > by ? by : dy < -by ? -by : dy;
    }
}
int world_seated_on(int actor) { seats_ready(); return seats[actor].uid; }
int world_in_bed(int actor) { seats_ready(); return seats[actor].uid != 0 && seats[actor].bed; }

/* Sit_schedule / Sleep_schedule: the nearest free chair (any distance) or bed (within 24 tiles) it can walk to - heading there. 0 if none. */
static int go_to_furniture(int actor, int bed, int onlyUid, int maxTiles);
int world_go_to_furniture(int actor, int bed, int onlyUid) { return go_to_furniture(actor, bed, onlyUid, 0); }
/* A party member sitting with the main character: only chairs within so many tiles (Exult find_closest: 24). */
int world_go_to_chair_within(int actor, int tiles) { return go_to_furniture(actor, 0, 0, tiles); }

static int go_to_furniture(int actor, int bed, int onlyUid, int maxTiles)
{
    seats_ready();
    Actor *a = actor_of(actor);
    if (!a || !a->human) return 0; /* a rat doesn't take a chair or a bed */
    int cx = (int)floor(a->px / tileW), cy = (int)floor(a->py / tileH);
    int range = maxTiles > 0 ? (int)floor(maxTiles * 8.0 / tileW + 0.5) : bed ? (int)floor(24 * 8.0 / tileW + 0.5) : 1 << 30;
    /* the candidates, nearest first */
    static int uids[2048], dists[2048];
    int n = 0;
    for (int i = 0; i < thingCount && n < 2048; i++)
    {
        Thing *t = &things[i];
        if (t->gone || !t->def || t->def->type != (bed ? T_BED : T_CHAIR) || (onlyUid && t->uid != onlyUid)) continue;
        int ax = abs(t->x - cx), ay = abs(t->y - cy);
        if ((ax > ay ? ax : ay) > range) continue;
        int d = ax + ay, k = n++;
        while (k > 0 && dists[k - 1] > d) { uids[k] = uids[k - 1]; dists[k] = dists[k - 1]; k--; }
        uids[k] = t->uid; dists[k] = d;
    }
    for (int i = 0; i < n; i++)
    {
        Thing *t = thing_by_uid(uids[i]);
        int spot = nearest_free_spot(t, a->px, a->py, actor);
        double px, py; int lift;
        if (spot < 0 || !spot_position(t, spot, &px, &py, &lift)) continue;
        int gx = (int)floor(px / tileW), gy = (int)floor((py - 1) / tileH);
        heading[actor] = (Seat){ t->uid, spot, bed, 0, 0, 0 };
        if (abs(cx - gx) + abs(cy - gy) <= 1) { world_arrive_furniture(actor); return 1; }
        if (world_walk_to(actor, gx, gy, 0, 1)) return 1;
        heading[actor].uid = 0; /* not reachable: the next one */
    }
    return 0;
}

/* Reached the chair or bed it was heading for: sits or lies down (if the spot is still free). 0 when it wasn't heading for one. */
int world_arrive_furniture(int actor)
{
    seats_ready();
    Seat h = heading[actor];
    if (!h.uid) return 0;
    heading[actor].uid = 0;
    Thing *t = thing_by_uid(h.uid);
    double x, y; int lift;
    if (!t || spot_taken(h.uid, h.spot, actor) || !spot_position(t, h.spot, &x, &y, &lift)) return -1; /* taken meanwhile: look again shortly */
    take_seat(actor, t, h.spot);
    return 1;
}

/* ---- The main character: double-clicking a chair or bed - walk up, look at it, turn its way, sit (Exult's sit_down) ---- */

typedef struct PendingSit { int uid, phase; double waitMs, targetX, targetY; } PendingSit;
static PendingSit pendingSit; /* phase 0 = none, 4 = walking there, 3 = last steps, 1 = looking, 2 = turned */

int vitals_bark(int characterId, int kind);

/* Told it can't be done: the character's own line (Character Editor > Verbose). */
static void cant_reach_seat(void)
{
    game_log("You can't get to it from here.");
    vitals_bark(world_actor_character(0), 16 /* CantSit */);
}

/* The way from this point up to the seat crosses nothing solid but the seat's own furniture: no sitting down through a table. */
static int nothing_between(double fromX, double fromY, int uid)
{
    double dx = pendingSit.targetX - fromX, dy = pendingSit.targetY - fromY, most = fmax(fabs(dx), fabs(dy));
    int steps = (int)ceil(most / 4.0), mine[1] = { uid }, me[1] = { 0 };
    for (int i = 0; i <= steps; i++)
    {
        double t = steps ? i / (double)steps : 1;
        int l, tp;
        player_foot(fromX + dx * t, fromY + dy * t, &l, &tp);
        if (world_blocked(l, tp, player.sizeX, player.sizeY, player.lift + 1, player.lift + player.sizeZ, mine, 1, me, 1)) return 0;
    }
    return 1;
}

int world_player_sit(int uid)
{
    seats_ready();
    Thing *t = thing_by_uid(uid);
    if (!t || !t->def || (t->def->type != T_CHAIR && t->def->type != T_BED && t->def->type != T_BEDROLL)) return 0;
    if (seats[0].uid) world_stand_up(0);
    int spot = nearest_free_spot(t, player.px, player.py + tileH / 2.0, 0);
    double x, y; int lift;
    if (spot < 0 || !spot_position(t, spot, &x, &y, &lift)) return 0;
    int gx = (int)floor(x / tileW), gy = (int)floor((y - 1) / tileH), px = (int)floor(player.px / tileW), py = (int)floor(player.py / tileH);
    pendingSit = (PendingSit){ uid, 4, 0, x, y - tileH / 2.0 };
    if (abs(px - gx) + abs(py - gy) <= 1 && nothing_between(player.px, player.py, uid)) { pendingSit.phase = 3; return 1; }
    /* The cell round the seat nearest the player that goes straight on to the seat: walked round whatever is in the way (a table). */
    int cellX[8], cellY[8], cellD[8], cells = 0;
    for (int dy = -1; dy <= 1; dy++)
        for (int dx = -1; dx <= 1; dx++)
        {
            if (!dx && !dy) continue;
            int cx = gx + dx, cy = gy + dy;
            if (cx < 0 || cy < 0 || cx >= mapW || cy >= mapH || !world_can_stand(0, cx, cy, floor_of(player.lift)) || !nothing_between(cell_cx(cx), cell_cy(cy), uid)) continue;
            int d = abs(cx - px) + abs(cy - py), at = cells++;
            while (at > 0 && cellD[at - 1] > d) { cellX[at] = cellX[at - 1]; cellY[at] = cellY[at - 1]; cellD[at] = cellD[at - 1]; at--; }
            cellX[at] = cx; cellY[at] = cy; cellD[at] = d;
        }
    for (int i = 0; i < cells; i++) if (world_walk_to(0, cellX[i], cellY[i], 0, 0)) return 1;
    pendingSit.phase = 0;
    cant_reach_seat();
    return 0;
}

int world_player_sitting_down(void) { return pendingSit.phase != 0; }

static void player_sit_update(double seconds)
{
    if (!pendingSit.phase) return;
    Thing *t = thing_by_uid(pendingSit.uid);
    if (!t) { pendingSit.phase = 0; return; }
    if (pendingSit.phase == 4) { if (!world_walking(0)) pendingSit.phase = 3; return; }
    if (pendingSit.phase == 3)
    {
        /* the last steps: toward the seat, one axis at a time; there (or stopped by the chair) - look at it */
        double rx = pendingSit.targetX - player.px, ry = pendingSit.targetY - player.py;
        int alongX = fabs(rx) > 0.5;
        if (!alongX && fabs(ry) <= 0.5) goto look;
        double remaining = fabs(alongX ? rx : ry), step = fmin(fmin(TILES_PER_SECOND * tileW * seconds, remaining), UNIT / 2.0); /* half a unit a frame at most, as at Windows' 60 */
        if (step <= 0) return;
        double nx = player.px + (alongX ? (rx > 0 ? step : -step) : 0), ny = player.py + (alongX ? 0 : (ry > 0 ? step : -step));
        int l0, t0, l1, t1;
        player_foot(player.px, player.py, &l0, &t0);
        player_foot(nx, ny, &l1, &t1);
        int lift = l1 == l0 && t1 == t0 ? player.lift : try_step(l1, t1, player.sizeX, player.sizeY, player.lift, player.sizeZ);
        if (lift >= 0) { player.px = nx; player.py = ny; player.lift = lift; player.facing = alongX ? (rx > 0 ? DIR_E : DIR_W) : (ry > 0 ? DIR_S : DIR_N); player.walkingNow = 1; return; }
        if (alongX && fabs(ry) > 0.5) { pendingSit.targetX = player.px; return; }
    look:
        player.walkingNow = 0;
        {
            const Picture *pic = sprite_picture_at(look_of(t), 0);
            double cx = t->x * tileW + tileW / 2.0, cy = (t->y + 1) * tileH;
            (void)pic;
            double dx = cx - player.px, dy = cy - (player.py + tileH / 2.0);
            player.facing = fabs(dx) > fabs(dy) ? (dx > 0 ? DIR_E : DIR_W) : (dy > 0 ? DIR_S : DIR_N);
        }
        player.shownPose = -1;
        pendingSit.phase = 1; pendingSit.waitMs = 1000;
        return;
    }
    if ((pendingSit.waitMs -= seconds * 1000) > 0) return;
    if (pendingSit.phase == 1)
    {
        int f = furniture_facing(t->def, t->facing);
        player.facing = f >= 0 ? f : t->facing; /* turn the way the chair faces */
        pendingSit.phase = 2; pendingSit.waitMs = 300;
        return;
    }
    pendingSit.phase = 0;
    /* not actually beside it (the way was blocked): no jumping onto it from across a table */
    if (fabs(player.px - pendingSit.targetX) > tileW * 1.5 || fabs(player.py - pendingSit.targetY) > tileH * 1.5 || !nothing_between(player.px, player.py, pendingSit.uid)) { cant_reach_seat(); return; }
    int spot = nearest_free_spot(t, player.px, player.py + tileH / 2.0, 0);
    if (spot < 0) return;
    take_seat(0, t, spot);
}

/* At the start of play: a bed with a cover gets it laid on it (its own object). */
static void spawn_bed_covers(void)
{
    int count = thingCount;
    for (int i = 0; i < count; i++)
    {
        Thing *bed = &things[i];
        if (bed->gone || !bed->def || bed->def->type != T_BED || bed->def->coverId < 0 || !def_of(bed->def->coverId) || cover_of(bed)) continue;
        int bx = bed->x, by = bed->y, bz = bed->z, ox = bed->offX, oy = bed->offY, facing = bed->facing;
        int uid = world_thing_put(4, things[i].def->coverId, 1, bx, by, floor_of(bz));
        Thing *c = thing_by_uid(uid);
        if (c) { c->z = bz; c->offX = ox; c->offY = oy; c->facing = facing; c->fixedFrame = 1; c->spawned = 1; }
    }
}

void world_cancel_player_sit(void) { pendingSit.phase = 0; }

/* Someone sitting or lying is drawn over their chair or bed, and a bed's cover over its sleeper (or over the empty bed). */
/* The chair (or bed) under its sitter whichever way it faces; a chair's back (if it has one) laid over the chair, over them. Returns the new count. */
static int seated_draw_order(int count)
{
    seats_ready();
    int total = count;
    for (int i = 0; i < count; i++)
    {
        Drawn *d = &drawn[i];
        if (d->actor < 0 || d->actor > npcCount || !seats[d->actor].uid) continue;
        Thing *f = thing_by_uid(seats[d->actor].uid);
        int chair = -1;
        for (int j = 0; j < count; j++)
            if (drawn[j].thing == seats[d->actor].uid)
            {
                if (drawn[j].key + 0.5 > d->key) d->key = drawn[j].key + 0.5;
                chair = j;
            }
        int fi = f && f->def && !seats[d->actor].bed ? furniture_facing(f->def, f->facing) : -1;
        const Picture *backPic = fi >= 0 && f->def->back[fi] ? sprite_picture_at(f->def->back[fi], lastMs) : NULL;
        if (chair >= 0 && backPic)
        {
            Drawn copy = drawn[chair];
            double key = drawn[i].key + 0.25;
            Drawn *b = add_drawn(copy.band, 0, backPic, copy.x, copy.y, copy.w, copy.h, &total); /* may move the array: d is not used after this */
            if (b) { int order = b->order; *b = copy; b->picture = backPic; b->key = key; b->order = order; }
            d = &drawn[i];
        }
        Thing *c = f && seats[d->actor].bed ? cover_of(f) : NULL;
        if (c) for (int j = 0; j < count; j++) if (drawn[j].thing == c->uid) drawn[j].key = d->key + 0.25;
    }
    for (int i = 0; i < count; i++)
    {
        Thing *bed = drawn[i].thing ? thing_by_uid(drawn[i].thing) : NULL;
        if (!bed || !bed->def || bed->def->type != T_BED || someone_on(bed->uid)) continue;
        Thing *c = cover_of(bed);
        if (c) for (int j = 0; j < count; j++) if (drawn[j].thing == c->uid && drawn[j].key < drawn[i].key + 0.5) drawn[j].key = drawn[i].key + 0.5;
    }
    return total;
}

/* What a click lands on: the topmost character (actor) or thing (uid) whose picture is under the point. */
void world_hit(int sx, int sy, int *actor, int *uid)
{
    *actor = -1; *uid = 0;
    for (int i = drawnCount - 1; i >= 0; i--)
    {
        const Drawn *d = &drawn[i];
        if (sx < d->x || sy < d->y || sx >= d->x + d->w || sy >= d->y + d->h) continue;
        const Picture *p = d->picture;
        double s = fmin((double)d->w / p->width, (double)d->h / p->height);
        int dw = (int)(p->width * s + 0.5), dh = (int)(p->height * s + 0.5);
        int ox = d->x + (d->w - dw) / 2, oy = d->y + (d->h - dh) / 2;
        if (sx < ox || sy < oy || sx >= ox + dw || sy >= oy + dh) continue;
        uint32_t c = p->pixels[(size_t)((sy - oy) * p->height / dh) * (size_t)p->width + (size_t)((sx - ox) * p->width / dw)];
        if ((c >> 24) == 0) continue;
        if (d->actor >= 0) { *actor = d->actor; return; }
        if (d->thing) { *uid = d->thing; return; }
        return; /* the ground or a floor: nothing to use */
    }
}

/* Choosing a target: the topmost someone or something whose picture's box the point is in, see-through pixels too (a fire's flames flicker, with gaps
   between them, and change from frame to frame); the ground and floors don't count. */
void world_hit_box(int sx, int sy, int *actor, int *uid)
{
    *actor = -1; *uid = 0;
    for (int i = drawnCount - 1; i >= 0; i--)
    {
        const Drawn *d = &drawn[i];
        if (sx < d->x || sy < d->y || sx >= d->x + d->w || sy >= d->y + d->h) continue;
        if (d->actor >= 0) { *actor = d->actor; return; }
        if (d->thing) { *uid = d->thing; return; }
    }
}

/* What kind of thing it is (ObjectType for objects; -1 for books and containers). */
int world_thing_type(int uid) { Thing *t = thing_by_uid(uid); return t && t->def ? t->def->type : -1; }

/* ---------------- Using things on the map (doors, lights, covers) ---------------- */

int world_thing_object_id(int uid) { Thing *t = thing_by_uid(uid); return t && t->category == 4 ? t->itemId : -1; }
int world_thing_instance(int uid) { Thing *t = thing_by_uid(uid); return t ? t->instanceId : 0; }

void world_door_state(int uid, int *open, int *locked)
{
    Thing *t = thing_by_uid(uid);
    *open = t && t->open; *locked = t && t->locked;
}

void world_door_open(int uid) { Thing *t = thing_by_uid(uid); if (t && t->def && t->def->type == T_DOOR && !t->open) door_set_open(t, 1); }

/* TryCloseDoor: closes it - unless someone is standing in the doorway. */
int world_door_close(int uid)
{
    Thing *t = thing_by_uid(uid);
    if (!t || !t->def || t->def->type != T_DOOR || !t->open) return 1;
    Body b;
    thing_box(t, &b);
    for (int k = 0; k <= npcCount; k++)
    {
        Actor *o = actor_of(k);
        int l, tp;
        foot_at(o, o->px, o->py, &l, &tp);
        if (overlaps(&b, l, tp, o->sizeX, o->sizeY)) return 0;
    }
    door_set_open(t, 0);
    return 1;
}

void world_door_set_locked(int uid, int locked) { Thing *t = thing_by_uid(uid); if (t) t->locked = locked; }

int world_light_lit(int uid) { Thing *t = thing_by_uid(uid); return t && t->lit; }
void world_light_set(int uid, int lit) { Thing *t = thing_by_uid(uid); if (t) t->lit = lit; }

/* The bed a cover lies on, or 0. */
int world_bed_under_cover(int uid)
{
    Thing *c = thing_by_uid(uid);
    if (!c) return 0;
    for (int i = 0; i < thingCount; i++)
    {
        Thing *b = &things[i];
        if (b != c && !b->gone && b->def && b->def->type == T_BED && b->def->coverId == c->itemId && cover_of(b) == c) return b->uid;
    }
    return 0;
}

/* The nearest bed to the player (Sleep On Bed "Nearest"), or 0. */
int world_nearest_bed(void)
{
    int best = 0, bestD = 1 << 30, px = (int)floor(player.px / tileW), py = (int)floor(player.py / tileH);
    for (int i = 0; i < thingCount; i++)
    {
        Thing *b = &things[i];
        if (b->gone || !b->def || b->def->type != T_BED) continue;
        int d = abs(b->x - px) + abs(b->y - py);
        if (d < bestD) { bestD = d; best = b->uid; }
    }
    return best;
}

/* Words over a thing for a while ("Locked"). */
typedef struct ThingBark { int uid; char text[64]; uint32_t until; } ThingBark;
static ThingBark thingBarks[8];

void world_bark_thing(int uid, const char *text, int ms)
{
    int slot = 0;
    for (int i = 0; i < 8; i++) if (thingBarks[i].until <= lastMs) { slot = i; break; }
    thingBarks[slot].uid = uid;
    snprintf(thingBarks[slot].text, sizeof thingBarks[slot].text, "%s", text);
    thingBarks[slot].until = lastMs + (uint32_t)(ms > 0 ? ms : 1000);
}

static void draw_thing_barks(uint32_t *pixels)
{
    const Font *f = font_get("InGameFont");
    for (int i = 0; i < 8; i++)
    {
        if (thingBarks[i].until <= lastMs) continue;
        Thing *t = thing_by_uid(thingBarks[i].uid);
        if (!t) continue;
        const Picture *pic = sprite_picture_at(look_of(t), 0);
        int qw = pic ? (pic->width + UNIT - 1) / UNIT * UNIT : tileW, qh = pic ? (pic->height + UNIT - 1) / UNIT * UNIT : tileH;
        int left = t->x * tileW + (tileW - qw) / 2 + t->offX * UNIT - t->z * LIFT_SHIFT, top = (t->y + 1) * tileH - qh + t->offY * UNIT - t->z * LIFT_SHIFT;
        int w = font_text_width(f, thingBarks[i].text);
        int rx, ry, rw, rh;
        if (u8View && drawn_rect_of(-1, t->uid, &rx, &ry, &rw, &rh)) { font_draw(f, pixels, rx + rw / 2 - w / 2, ry - font_line_height(f) - 4, thingBarks[i].text, 0); continue; } /* Ultima 8: just over where it is drawn */
        font_draw(f, pixels, (int)floor(left + qw / 2.0 - w / 2.0 - cameraX), (int)floor(top - font_line_height(f) - 2 - cameraY), thingBarks[i].text, 0);
    }
}

/* Under a roof (something solid over the player's head): weather isn't drawn. */
int world_indoors(void) { return ceiling_over_player() < (1 << 30); }

/* A light's state, to carry it with the light (picked up, put down). */
void world_light_state(int uid, int *lit, int *spent, double *burnLeft)
{
    Thing *t = thing_by_uid(uid);
    *lit = t && t->lit; *spent = t && t->spent; *burnLeft = t ? t->burnLeft : -1;
}

void world_set_light_state(int uid, int lit, int spent, double burnLeft)
{
    Thing *t = thing_by_uid(uid);
    if (!t) return;
    t->lit = lit; t->spent = spent; t->burnLeft = burnLeft;
}

int world_light_spent(int uid) { Thing *t = thing_by_uid(uid); return t && t->spent; }

/* Lit: it starts burning (its Burn Minutes) if it hasn't yet. */
void world_light_lit_now(int uid)
{
    Thing *t = thing_by_uid(uid);
    if (t && t->def && t->def->burnMinutes > 0 && t->burnLeft < 0) t->burnLeft = t->def->burnMinutes;
}

/* BurnLights for the map: every lit light burns down with the game clock; burnt out, it's spent (its sound, its By Stay event). */
void world_burn_lights(double minutes)
{
    if (minutes <= 0) return;
    for (int i = 0; i < thingCount; i++)
    {
        Thing *t = &things[i];
        if (t->gone || !t->lit || t->burnLeft < 0 || !t->def || t->def->type != T_LIGHT) continue;
        t->burnLeft -= minutes;
        if (t->burnLeft > 0) continue;
        t->lit = 0; t->spent = 1;
        world_sound_at_thing(t->def->spentSound, t->uid);
        world_furniture_event(t->uid, 10, -1); /* By Stay */
    }
}

/* A placed container's own contents (Map Editor: Ctrl + double-click), or NULL. */
void *world_thing_own_contents(int uid)
{
    Thing *t = thing_by_uid(uid);
    cJSON *own = t && t->placed ? get(t->placed, "OwnContents") : NULL;
    if (cJSON_IsArray(own)) return own;
    /* opened in the editor's play test before: its live contents */
    cJSON *live = t && t->placed && num(t->placed, "InstanceId", 0) != 0 ? get(t->placed, "Contents") : NULL;
    return cJSON_IsArray(live) ? live : NULL;
}

/* ---------------- Gravity (SettleAll, Map_chunk::gravity) ---------------- */

typedef struct SettleBody { int left, top, w, d, z, h, elevates, surface, floorOnly, liesUnder, hangs, fixed, index; Thing *t; } SettleBody;

static int by_lift(const void *a, const void *b)
{
    const SettleBody *p = (const SettleBody *)a, *q = (const SettleBody *)b;
    return p->z != q->z ? (p->z < q->z ? -1 : 1) : (p->index < q->index ? -1 : p->index > q->index ? 1 : 0);
}

static int sb_overlaps(const SettleBody *b, const SettleBody *f) { return b->left < f->left + f->w && f->left < b->left + b->w && b->top < f->top + f->d && f->top < b->top + b->d; }

/* BelowCeilingOf: a support starting below the next floor's slab of the floor at this lift. */
static int below_ceiling(const SettleBody *support, int lift) { return support->z < base_lift(floor_of(lift < 0 ? 0 : lift)) + LIFTS_PER_FLOOR - 1; }

static void settle_all_things(void);

/* Gravity for all - but a kite up in the air stays there: nothing holds it but the wind. */
static void u8_gravity(void);
static void settle_all(void)
{
    settle_all_things();
    for (int i = 0; i < thingCount; i++) if (things[i].flying && !things[i].gone) things[i].z = things[i].flying - 1;
    if (u8View) u8_gravity(); /* Ultima 8: a real fall for every character (U8Liquids ApplyGravityToCharacters) */
}

static void settle_all_things(void)
{
    int n = 0, cap = thingCount + (slabEnd - slabStart) + 1;
    SettleBody *all = (SettleBody *)calloc((size_t)cap, sizeof(SettleBody)), *settled = (SettleBody *)calloc((size_t)cap, sizeof(SettleBody));
    for (int i = slabStart; i < slabEnd; i++)
    {
        /* an upper floor's painted tiles: a slab, a floor */
        Body *b = &bodies[i];
        all[n] = (SettleBody){ b->left, b->top, b->width, b->depth, b->z, b->height, 1, 1, 1, 0, 0, 1, n, NULL };
        n++;
    }
    for (int i = 0; i < thingCount; i++)
    {
        Thing *t = &things[i];
        if (t->gone) continue;
        Body b;
        thing_box(t, &b);
        int type = t->def ? t->def->type : -1;
        int slab = t->def && type == T_TILE && t->def->solid && t->def->floorTile && t->z >= LIFTS_PER_FLOOR && t->z % LIFTS_PER_FLOOR == 0;
        SettleBody *s = &all[n];
        *s = (SettleBody){ b.left, b.top, b.width, b.depth, b.z, b.height, t->elevates || slab, slab || type == 32 /* Table */ || (type == T_TILE && t->def->solid),
                           slab || (type == T_TILE && t->def->solid), t->liesUnder, t->hangs || t->staysPut, 0, n, t };
        /* a tile has no gravity (a floor, a roof); hung on the wall, a wall set's piece, a vehicle's piece: they stay where they are */
        s->fixed = type == T_TILE || t->hangs || t->staysPut || t->wallSetPiece || t->vehicle; /* staying where it's put: at its height, like a hung thing */
        n++;
    }
    qsort(all, (size_t)n, sizeof(SettleBody), by_lift);
    int count = 0;
    for (int i = 0; i < n; i++)
    {
        SettleBody body = all[i];
        if (body.fixed || !body.t) { settled[count++] = body; continue; }
        int floorBase = base_lift(body.t->homeFloor), z = 0;
        for (int k = 0; k < count; k++)
        {
            const SettleBody *b = &settled[k];
            /* never held up by the floor above, nor by something put underneath or hung on the wall, nor by a floor below */
            if (!below_ceiling(b, body.z) || b->liesUnder || b->hangs || b->z < floorBase - 1 || !sb_overlaps(b, &body)) continue;
            int top = b->z + b->h;
            if (body.liesUnder) { if (b->floorOnly && top > z) z = top; }       /* put underneath: on the floor itself, under the table */
            else if (body.elevates) { if (b->elevates && top > z) z = top; }    /* on top of the highest elevating thing */
            else if (b->surface && top > z) z = top;                              /* lying flat: on a surface - a table top is a floor */
        }
        if (z < floorBase) z = floorBase; /* never below the floor it was put on */
        Thing *t = body.t;
        if (z != t->z)
        {
            t->z = z;
            if (t->body >= 0 && bodies[t->body].width > 0) { Body nb; thing_box(t, &nb); bodies[t->body] = nb; }
        }
        body.z = t->body >= 0 ? z : z;
        if (t->def && t->def->type == T_TILE && t->def->solid && t->def->floorTile && t->z >= LIFTS_PER_FLOOR && t->z % LIFTS_PER_FLOOR == 0) body.z = t->z - 1;
        settled[count++] = body;
    }
    free(all); free(settled);
    /* ApplyGravityToPlayer: the player comes down onto what's under them */
    int l, tp;
    player_foot(player.px, player.py, &l, &tp);
    const Body *here[512];
    int hn = 0;
    { BODIES_OVER(i, l, tp, player.sizeX, player.sizeY) { if (hn >= 512) break; here[hn++] = &bodies[i]; } }
    int below = floor_below(here, hn, player.lift);
    if (below < player.lift && player.levitateMs <= 0) player.lift = below; /* floating (Levitate): nothing pulls them down till it ends */
}

/* Any placed lever (of that object, -1: any) on - or off. */
int world_lever_on(int objectId, int on)
{
    for (int i = 0; i < thingCount; i++)
    {
        Thing *t = &things[i];
        if (t->gone || !t->def || t->def->type != 22 || (objectId >= 0 && t->itemId != objectId)) continue;
        if ((t->open != 0) == (on != 0)) return 1;
    }
    return 0;
}

/* Any door (of that object, -1: any) open - or closed. */
int world_door_open_any(int objectId, int open)
{
    for (int i = 0; i < thingCount; i++)
    {
        Thing *t = &things[i];
        if (t->gone || !t->def || t->def->type != T_DOOR || (objectId >= 0 && t->itemId != objectId)) continue;
        if ((t->open != 0) == (open != 0)) return 1;
    }
    return 0;
}

/* Move Camera: the world spot the view is centred on (held = 0: it follows as usual again). */
void world_camera_hold(int held, double x, double y) { cameraHeld = held; holdX = x; holdY = y; world_update(0, 0, 0); }
void world_camera_center(double *x, double *y)
{
    if (cameraHeld) { *x = holdX; *y = holdY; return; }
    *x = cameraX + viewX + viewW / 2.0; *y = cameraY + viewY + viewH / 2.0;
}
/* Camera Follows: someone else (0 = the player again). */
void world_camera_follow(int actor) { cameraFollow = actor; cameraHeld = 0; }

/* ---------------- Characters and things, for the event commands ---------------- */

int world_actor_gone(int actor) { Actor *a = actor_of(actor); return !a || a->gone; }

/* Place Character "Remove it from the map". */
void world_actor_remove(int actor)
{
    Actor *a = actor_of(actor);
    if (!a || actor == 0) return;
    world_walk_cancel(actor);
    a->gone = 1;
    if (a->body >= 0) { bodies[a->body].width = bodies[a->body].depth = 0; bodies[a->body].z = -100000; }
}

/* Place Character at a cell of a floor: there (brought onto the map if it was off it), standing on that floor. */
void world_actor_place(int actor, int x, int y, int onFloor)
{
    Actor *a = actor_of(actor);
    if (!a || x < 0 || y < 0 || x >= mapW || y >= mapH) return;
    world_walk_cancel(actor);
    a->gone = 0;
    a->px = x * tileW + tileW / 2.0; a->py = y * tileH + tileH / 2.0;
    int l, t;
    foot_at(a, a->px, a->py, &l, &t);
    if (a->body >= 0) bodies[a->body].z = -100000;
    a->lift = standing_lift(l, t, a->sizeX, a->sizeY, onFloor);
    if (a->body >= 0) { Body *b = &bodies[a->body]; b->left = l; b->top = t; b->width = a->sizeX; b->depth = a->sizeY; b->z = a->lift; b->height = a->sizeZ; }
    if (actor == 0) world_update(0, 0, 0); /* the camera follows by its dead zone (GameTestWindow.UpdateCamera), not centred */
}

/* Change Look: someone else's look (its poses), or back to its own. */
typedef struct SavedLook { int actor; const Sprite *idle[8], *walking[8]; Pose poses[MAX_POSES]; int poseCount; } SavedLook;
static SavedLook savedLooks[16]; static int savedLookCount;

void world_change_look(int actor, int other)
{
    Actor *a = actor_of(actor), *o = other >= 0 ? actor_of(other) : NULL;
    if (!a) return;
    int slot = -1;
    for (int i = 0; i < savedLookCount; i++) if (savedLooks[i].actor == actor) slot = i;
    if (!o)
    {
        if (slot < 0) return; /* already its own */
        SavedLook *s = &savedLooks[slot];
        memcpy(a->idle, s->idle, sizeof a->idle); memcpy(a->walking, s->walking, sizeof a->walking);
        memcpy(a->poses, s->poses, sizeof a->poses); a->poseCount = s->poseCount;
        savedLooks[slot] = savedLooks[--savedLookCount];
    }
    else
    {
        if (slot < 0 && savedLookCount < 16)
        {
            SavedLook *s = &savedLooks[savedLookCount++];
            s->actor = actor;
            memcpy(s->idle, a->idle, sizeof a->idle); memcpy(s->walking, a->walking, sizeof a->walking);
            memcpy(s->poses, a->poses, sizeof a->poses); s->poseCount = a->poseCount;
        }
        memcpy(a->idle, o->idle, sizeof a->idle); memcpy(a->walking, o->walking, sizeof a->walking);
        memcpy(a->poses, o->poses, sizeof a->poses); a->poseCount = o->poseCount;
    }
    a->shownPose = -1;
}

/* Change Object Look (NULL: its own again). */
void world_thing_look(int uid, const Sprite *sprite) { Thing *t = thing_by_uid(uid); if (t) t->lookOverride = sprite; }

/* Move Object: to a cell of a floor, resting on whatever is there. */
void world_thing_move(int uid, int x, int y, int onFloor)
{
    Thing *t = thing_by_uid(uid);
    if (!t || x < 0 || y < 0 || x >= mapW || y >= mapH) return;
    t->x = x; t->y = y; t->offX = t->offY = 0;
    t->seq = nextUid++; /* put down again: over what it ties with, as the Windows engine re-adds its visual */
    /* put down by hand: no longer tucked underneath anything, hung on the wall, nor staying put (DropOnMap) */
    int wasHung = t->hangs || t->staysPut;
    t->liesUnder = 0; t->hangs = 0; t->staysPut = 0;
    if (wasHung && t->solid && t->body < 0) { ensure_bodies(1); t->body = bodyCount; t->bodyN = 1; thing_box(t, &bodies[bodyCount++]); } /* off the wall: in the way again */
    Body b;
    thing_box(t, &b);
    if (t->body >= 0) bodies[t->body].z = -100000;
    t->z = standing_lift(b.left, b.top, b.width, b.depth, onFloor);
    t->homeFloor = onFloor;
    if (t->body >= 0) { if (bodies[t->body].width || t->solid) thing_box(t, &bodies[t->body]); }
    settle_all();
}

/* Set Door State: Locked (shut), Unlocked, Closed, Open. */
void world_door_set(int uid, const char *state)
{
    Thing *t = thing_by_uid(uid);
    if (!t || !t->def || t->def->type != T_DOOR) return;
    if (!strcmp(state, "Locked")) { if (t->open) door_set_open(t, 0); t->locked = 1; }
    else if (!strcmp(state, "Unlocked")) t->locked = 0;
    else if (!strcmp(state, "Closed")) { if (t->open) door_set_open(t, 0); }
    else if (!strcmp(state, "Open")) { t->locked = 0; if (!t->open) door_set_open(t, 1); }
}

/* Change Tile: a cell's tile on a floor (-1: none). The ground's walkability follows its tile; an upper floor's tile is a slab to stand on. */
int world_set_tile(int x, int y, int onFloor, int tile)
{
    if (x < 0 || y < 0 || x >= mapW || y >= mapH) return 0;
    if (onFloor < 1) onFloor = 1;
    if (onFloor > MAX_FLOORS) onFloor = MAX_FLOORS;
    if (!floors[onFloor])
    {
        floors[onFloor] = (int *)malloc(sizeof(int) * (size_t)(mapW * mapH));
        for (int i = 0; i < mapW * mapH; i++) floors[onFloor][i] = -1;
    }
    int was = floors[onFloor][y * mapW + x];
    floors[onFloor][y * mapW + x] = tile;
    if (onFloor == 1)
    {
        cell_rules(get(get(get(gameJson, "Project"), "TileProperties"), "ByTileKey"), y * mapW + x); /* (the overlay's rules still first) */
        return 1;
    }
    /* an upper floor's slab: added, or taken away */
    int left = x * unitsX, top = y * unitsY, z = base_lift(onFloor) - 1;
    for (int i = slabStart; i < slabEnd; i++)
        if (bodies[i].left == left && bodies[i].top == top && bodies[i].z == z)
        {
            if (tile < 0) { bodies[i].width = bodies[i].depth = 0; }
            else { bodies[i].width = unitsX; bodies[i].depth = unitsY; }
            return 1;
        }
    if (tile >= 0 && was < 0)
    {
        if (bodyCount + 1 >= bodyCap) { bodyCap *= 2; bodies = (Body *)realloc(bodies, sizeof(Body) * (size_t)bodyCap); }
        Body *b = &bodies[bodyCount++];
        b->left = left; b->top = top; b->width = unitsX; b->depth = unitsY; b->z = z; b->height = 1;
    }
    return 1;
}

/* ---------------- Play Animation: a sprite played at a spot or over someone ---------------- */

typedef struct Effect { int used, follows; const Sprite *sprite; double x, y; int lift; uint32_t since, until; } Effect;
static Effect effects[16];

int world_effect_start(const Sprite *sprite, int follows, int cellX, int cellY)
{
    for (int i = 0; i < 16; i++)
        if (!effects[i].used)
        {
            Effect *e = &effects[i];
            e->used = 1; e->sprite = sprite; e->follows = follows; e->since = lastMs; e->until = 0;
            if (follows < 0)
            {
                e->x = cellX * tileW + tileW / 2.0; e->y = cellY * tileH + tileH / 2.0;
                e->lift = standing_lift(cellX * unitsX, cellY * unitsY, unitsX, unitsY, floor_of(player.lift)); /* on whatever is there, on the player's floor */
            }
            return i;
        }
    return -1;
}

void world_effect_stop(int id) { if (id >= 0 && id < 16) effects[id].used = 0; }

/* Over the world (just under the words over heads): bottom-centre on the feet line, up-left by its lift. */
static void draw_effects(uint32_t *pixels)
{
    for (int i = 0; i < 16; i++)
    {
        Effect *e = &effects[i];
        if (!e->used) continue;
        if (e->until && lastMs >= e->until) { e->used = 0; continue; } /* played once */
        double x = e->x, y = e->y;
        int lift = e->lift;
        if (e->follows >= 0) { const Actor *a = actor_of(e->follows); if (!a) continue; x = a->px; y = a->py; lift = a->lift; }
        const Picture *pic = sprite_picture_at(e->sprite, lastMs - e->since);
        if (!pic) continue;
        int qw = (pic->width + UNIT - 1) / UNIT * UNIT, qh = (pic->height + UNIT - 1) / UNIT * UNIT;
        screen = pixels;
        if (u8View) { int sx, sy; u8_box(P_CHAR, x - qw / 2.0 - lift * LIFT_SHIFT, y + tileH / 2.0 - qh - lift * LIFT_SHIFT, qw, qh, &sx, &sy); blit_box(pic, sx, sy, qw, qh); continue; } /* Ultima 8: as a character is placed */
        blit_box(pic, (int)floor(x - qw / 2.0 - lift * LIFT_SHIFT - cameraX), (int)floor(y + tileH / 2.0 - qh - lift * LIFT_SHIFT - cameraY), qw, qh);
    }
}

/* ---------------- Hits, bodies, tiles (for vitals) ---------------- */

static int outlineActor = -1; static uint32_t outlineUntil;

/* Exult's hit: a red outline round the character's frame for 200 ms. */
void world_hit_outline(int actor) { outlineActor = actor; outlineUntil = lastMs + 200; }

/* The outline, drawn round the frame the character shows now (every see-through pixel touching a solid one). */
static void draw_hit_outline(uint32_t *pixels)
{
    if (outlineActor < 0 || lastMs >= outlineUntil) return;
    for (int i = 0; i < drawnCount; i++)
    {
        const Drawn *d = &drawn[i];
        if (d->actor != outlineActor) continue;
        const Picture *p = d->picture;
        double s = fmin((double)d->w / p->width, (double)d->h / p->height);
        int dw = (int)(p->width * s + 0.5), dh = (int)(p->height * s + 0.5), ox = d->x + (d->w - dw) / 2, oy = d->y + (d->h - dh) / 2;
#define SOLID(x, y) ((x) >= 0 && (y) >= 0 && (x) < dw && (y) < dh && (p->pixels[(size_t)((y) * p->height / dh) * (size_t)p->width + (size_t)((x) * p->width / dw)] >> 24) > 127)
        for (int y = -1; y <= dh; y++)
            for (int x = -1; x <= dw; x++)
            {
                if (SOLID(x, y) || !(SOLID(x - 1, y) || SOLID(x + 1, y) || SOLID(x, y - 1) || SOLID(x, y + 1))) continue;
                int sx = ox + x, sy = oy + y;
                frame_dot(pixels, sx, sy, 0xFFE01010u);
            }
#undef SOLID
    }
}

/* How a character's body looks and its size (their Body pose as they fell; never seen fall: facing south) - for it carried
   and put down again. */
static struct { int characterId, sizeX, sizeY; const Sprite *sprite; } bodyLooks[64];
static int bodyLookCount;

static void remember_body_look(int characterId, const Sprite *sprite, int sizeX, int sizeY)
{
    int i = 0;
    while (i < bodyLookCount && bodyLooks[i].characterId != characterId) i++;
    if (i == bodyLookCount) { if (bodyLookCount >= 64) return; bodyLookCount++; }
    bodyLooks[i].characterId = characterId; bodyLooks[i].sprite = sprite; bodyLooks[i].sizeX = sizeX; bodyLooks[i].sizeY = sizeY;
}

static const Sprite *body_look(int characterId, int *sizeX, int *sizeY)
{
    for (int i = 0; i < bodyLookCount; i++)
        if (bodyLooks[i].characterId == characterId) { if (sizeX) *sizeX = bodyLooks[i].sizeX; if (sizeY) *sizeY = bodyLooks[i].sizeY; return bodyLooks[i].sprite; }
    cJSON *project = get(gameJson, "Project"), *ch = NULL, *c;
    cJSON_ArrayForEach(c, get(get(project, "Characters"), "Characters")) if (num(c, "Id", -2) == characterId) ch = c;
    if (!ch) return NULL;
    static Actor made;
    memset(&made, 0, sizeof made);
    read_actor_poses(ch, get(project, "Poses"), &made);
    const Sprite *body = NULL;
    if (is_u6()) for (int i = 0; i < made.poseCount; i++) if (!strcmp(made.poses[i].name, "Sleeping")) body = made.poses[i].dirs[slot_of(DIR_S)]; /* Ultima 6: its sleeping look */
    if (!body) for (int i = 0; i < made.poseCount; i++) if (!strcmp(made.poses[i].name, "Body")) body = made.poses[i].dirs[slot_of(DIR_S)];
    if (!body) body = made.idle[slot_of(DIR_S)];
    remember_body_look(characterId, body, made.sizeX > 0 ? made.sizeX : 1, made.sizeY > 0 ? made.sizeY : 1);
    if (sizeX) *sizeX = made.sizeX > 0 ? made.sizeX : 1;
    if (sizeY) *sizeY = made.sizeY > 0 ? made.sizeY : 1;
    return body;
}

/* A body where someone fell: a container on the map looking like them (their Body pose), not solid, walked over. Its uid. */
int world_put_body(int actor, int x, int y, int onFloor)
{
    Actor *a = actor_of(actor);
    if (!a) return -1;
    if (thingCount >= thingCap) { thingCap *= 2; things = (Thing *)realloc(things, sizeof(Thing) * (size_t)thingCap); }
    Thing *t = &things[thingCount];
    memset(t, 0, sizeof *t);
    t->uid = nextUid++; t->category = 5; t->itemId = -1000 - a->characterId; t->quantity = 1; t->burnLeft = -1;
    t->x = x; t->y = y; t->facing = a->facing;
    const Sprite *body = NULL;
    if (is_u6()) for (int i = 0; i < a->poseCount; i++) if (!strcmp(a->poses[i].name, "Sleeping")) body = a->poses[i].dirs[slot_of(a->facing)]; /* Ultima 6: its sleeping look */
    if (!body) for (int i = 0; i < a->poseCount; i++) if (!strcmp(a->poses[i].name, "Body")) body = a->poses[i].dirs[slot_of(a->facing)];
    t->sprite = body ? body : a->idle[slot_of(a->facing)];
    t->sizeX = a->sizeX; t->sizeY = a->sizeY; t->sizeZ = 1;
    remember_body_look(a->characterId, t->sprite, a->sizeX, a->sizeY); /* picked up and put down again: the same look */
    t->homeFloor = onFloor;
    Body b;
    thing_box(t, &b);
    t->z = standing_lift(b.left, b.top, b.width, b.depth, onFloor);
    t->body = -1;
    thingCount++;
    return t->uid;
}

/* The key of the tile a floor shows at a cell ("sheet:local"), for Tile Properties; 0 if none. */
int world_tile_key(int x, int y, int onFloor, char *key, size_t size)
{
    if (onFloor < 1 || onFloor > MAX_FLOORS || !floors[onFloor] || x < 0 || y < 0 || x >= mapW || y >= mapH) return 0;
    int tile = floors[onFloor][y * mapW + x];
    if (tile < 0) return 0;
    int slot = tile / 100000;
    snprintf(key, size, "%s:%d", slot < sheetCount ? sheetNames[slot] : "", tile % 100000);
    return 1;
}

/* ---------------- For combat ---------------- */

int world_actor_lift(int actor) { Actor *a = actor_of(actor); return a ? a->lift : 0; }

/*
 * HasLineOfSight: nothing solid taller than eye level (3 lifts above the
 * feet) on the straight line between two feet positions. Characters and
 * windows don't block sight. Only the solids in the line's box are tried.
 */
static int line_clear(double fx, double fy, int fromLift, double tx, double ty, int sound);
int world_line_clear(double fx, double fy, int fromLift, double tx, double ty) { return line_clear(fx, fy, fromLift, tx, ty, 0); }
int world_sound_clear(double fx, double fy, int fromLift, double tx, double ty) { return line_clear(fx, fy, fromLift, tx, ty, 1); }
static int thing_lets_sound(const Thing *t) { return t->def && t->def->soundPasses; }
static int line_clear(double fx, double fy, int fromLift, double tx, double ty, int sound)
{
    static const Body *solids[512];
    int n = 0;
    int left = (int)floor(fmin(fx, tx) / UNIT) - 1, right = (int)ceil(fmax(fx, tx) / UNIT) + 1;
    int top = (int)floor((fmin(fy, ty) + tileH / 2.0) / UNIT) - 2, bottom = (int)ceil((fmax(fy, ty) + tileH / 2.0) / UNIT) + 2;
    for (int i = 0; i < thingCount && n < 512; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || t->body < 0) continue;
        if (t->def && t->def->type == T_WINDOW && (!t->def->winShutters || !t->def->winBlocks || t->open || t->spent)) continue; /* LetsSightThrough */
        if (sound && thing_lets_sound(t)) continue;
        const Body *b = &bodies[t->body];
        if (b->z + b->height <= fromLift + 3 || b->z > fromLift + 3) continue;
        if (b->left >= right || b->left + b->width <= left || b->top >= bottom || b->top + b->depth <= top) continue;
        solids[n++] = b;
    }
    if (!n) return 1;
    double length = fmax(fabs(tx - fx), fabs(ty - fy));
    int steps = (int)(length / 4);
    if (steps < 1) steps = 1;
    for (int i = 1; i < steps; i++)
    {
        double x = fx + (tx - fx) * i / steps, y = fy + (ty - fy) * i / steps + tileH / 2.0 - UNIT / 2.0;
        int ux = (int)floor(x / UNIT), uy = (int)floor(y / UNIT);
        for (int k = 0; k < n; k++)
            if (ux >= solids[k]->left && ux < solids[k]->left + solids[k]->width && uy >= solids[k]->top && uy < solids[k]->top + solids[k]->depth) return 0;
    }
    return 1;
}

/* A sprite at a map position and lift (a shot in the air). */
void world_draw_sprite(uint32_t *pixels, const Sprite *sprite, double x, double y, int lift, uint32_t ms)
{
    const Picture *pic = sprite_picture_at(sprite, ms);
    if (!pic) return;
    int qw = (pic->width + UNIT - 1) / UNIT * UNIT, qh = (pic->height + UNIT - 1) / UNIT * UNIT;
    screen = pixels;
    if (u8View) { int sx, sy; u8_box(P_CENTER, x - qw / 2.0 - lift * LIFT_SHIFT, y + tileH / 2.0 - qh - lift * LIFT_SHIFT, qw, qh, &sx, &sy); blit_box(pic, sx, sy, qw, qh); return; } /* Ultima 8: in flight, by its middle */
    blit_box(pic, (int)floor(x - qw / 2.0 - lift * LIFT_SHIFT - cameraX), (int)floor(y + tileH / 2.0 - qh - lift * LIFT_SHIFT - cameraY), qw, qh);
}

/* The project's id of a character (a copy placed again: the character it's a copy of). */
int world_character_source(int characterId) { return characterId >= 0 ? characterId % COPY_STEP : characterId; }

/* ---------------- Object Kits' bodies (b889 - Engine/ObjectKitBuilder.cs) ---------------- */

int world_thing_kit_body(int uid) { Thing *t = thing_by_uid(uid); return t && !t->gone ? t->kitBody : 0; }
/* A piece of an Object Kit copy (b905): the nth thing of that category / id in body, in the order glued; -1 none. */
int world_kit_piece(int body, int category, int itemId, int nth)
{
    int best = -1, bestIndex = 0, seen = -1, lastIndex = -1;
    for (int k = 0; k <= nth; k++)
    {
        best = -1; bestIndex = 0x7FFFFFFF;
        for (int i = 0; i < thingCount; i++)
        {
            const Thing *t = &things[i];
            if (t->gone || !body || t->kitBody != body || t->category != category || t->itemId != itemId) continue;
            if (t->kitIndex > lastIndex && t->kitIndex < bestIndex) { bestIndex = t->kitIndex; best = t->uid; }
        }
        if (best < 0) return -1;
        lastIndex = bestIndex; seen = k;
    }
    (void)seen;
    return best;
}
static KitAnchor *kit_anchor(int body)
{
    for (int i = 0; i < kitAnchorCount; i++) if (kitAnchors[i].instanceId == body && !kitAnchors[i].gone) return &kitAnchors[i];
    return NULL;
}
int world_kit_object(int body) { KitAnchor *a = kit_anchor(body); return a ? a->objectId : -1; }
int world_kit_hp(int body, int initial) { KitAnchor *a = kit_anchor(body); if (!a) return 0; if (!a->hpSet) { a->hp = initial; a->hpSet = 1; } return a->hp; }
void world_kit_set_hp(int body, int hp)
{
    KitAnchor *a = kit_anchor(body);
    if (!a) return;
    a->hp = hp; a->hpSet = 1;
    if (cJSON_GetObjectItem(a->json, "HitPointsRuntime")) cJSON_ReplaceItemInObject(a->json, "HitPointsRuntime", cJSON_CreateNumber(hp)); else cJSON_AddNumberToObject(a->json, "HitPointsRuntime", hp);
}
/* The body's pieces on the map now (their uids): at most max. */
int world_kit_pieces(int body, int *uids, int max)
{
    int n = 0;
    for (int i = 0; i < thingCount && n < max; i++) if (!things[i].gone && things[i].kitBody == body) uids[n++] = things[i].uid;
    return n;
}
/* The body gone for good (broken): its floor tiles and its anchor - kept so in a save (the pieces go by world_thing_remove). */
void world_kit_gone(int body)
{
    cJSON *tiles = cJSON_GetObjectItem(get(get(gameJson, "Project"), "Map"), "KitTiles"), *k;
    for (int i = 0; i < kitTileCount; i++) if (kitTiles[i].body == body) kitTiles[i].gone = 1;
    cJSON_ArrayForEach(k, tiles) if (num(k, "BodyId", 0) == body && !cJSON_GetObjectItem(k, "KitGone")) cJSON_AddBoolToObject(k, "KitGone", 1);
    KitAnchor *a = kit_anchor(body);
    if (a) { a->gone = 1; if (!cJSON_GetObjectItem(a->json, "KitGone")) cJSON_AddBoolToObject(a->json, "KitGone", 1); }
}

/* Lifted and put down (U*GameWindow.ObjectKits.cs LiftKitBody / BuildLooseKits): a piece grabbed lifts the whole body - its pieces,
   tiles and events go, its Custom object is put where the body was and is what is dragged, carried, packed; wherever a Custom object
   lies on the map again its body is built round it (world_update), its pieces' states (a chest's contents, a door, a light) as they were. */
typedef struct KitKept { int body, index, open, locked, lit; Item *box; } KitKept;
static KitKept *kitKept; static int kitKeptCount, kitKeptCap;
void events_kit_gone(int body);
void events_kit_add(cJSON *event, int body, int x, int y, int floor);
int gumps_dragged_map_thing(void);
Item *items_unpark(int uid, int category, int itemId, int quantity);
void items_repark(int uid, Item *item);

int world_kit_lift(int body)
{
    KitAnchor *a = kit_anchor(body);
    if (!a) return -1;
    int pieces[256], n = world_kit_pieces(body, pieces, 256);
    for (int i = 0; i < n; i++)
    {
        Thing *t = thing_by_uid(pieces[i]);
        if (kitKeptCount == kitKeptCap) { kitKeptCap = kitKeptCap ? kitKeptCap * 2 : 32; kitKept = (KitKept *)realloc(kitKept, sizeof(KitKept) * (size_t)kitKeptCap); }
        KitKept *k = &kitKept[kitKeptCount++];
        k->body = body; k->index = t->kitIndex; k->open = t->open; k->locked = t->locked; k->lit = t->lit;
        k->box = t->category == 5 ? items_unpark(t->uid, t->category, t->itemId, t->quantity) : NULL; /* a chest's contents go with the body */
        world_thing_remove(pieces[i]);
    }
    for (int i = 0; i < kitTileCount; i++) if (kitTiles[i].body == body) kitTiles[i].gone = 1;
    events_kit_gone(body);
    a->gone = 1;
    if (!cJSON_GetObjectItem(a->json, "KitGone")) cJSON_AddBoolToObject(a->json, "KitGone", 1);
    int z = num(a->json, "Z", 0);
    int uid = world_thing_put(4, a->objectId, 1, num(a->json, "X", 0), num(a->json, "Y", 0), floor_of(z < 0 ? 0 : z));
    Thing *t = thing_by_uid(uid);
    if (!t) return -1;
    t->offX = num(a->json, "OffsetX", 0); t->offY = num(a->json, "OffsetY", 0); t->fineX = num(a->json, "FineX", 0); t->fineY = num(a->json, "FineY", 0);
    t->z = z; t->homeFloor = floor_of(z < 0 ? 0 : z); t->facing = num(a->json, "Facing", DIR_S) & 7;
    t->kitOf = body; t->hp = a->hp; t->hpSet = a->hpSet;
    if (t->body >= 0) thing_box(t, &bodies[t->body]);
    { char line[96]; snprintf(line, sizeof line, "Object Kit: body %d lifted (%d pieces), its object at (%d,%d)", body, n, t->x, t->y); game_log(line); }
    return uid;
}

typedef struct KitMade { int uid, kx, ky, qw, qh; } KitMade;
typedef struct KitPainted { int tile, kx, ky; } KitPainted;

/* The layout's pieces made (an Object Kit inside: its own, flattened into this body), their corners in the kit's pixels (raised by their lift). */
static void kit_make(cJSON *kit, int facing, int ox, int oy, int lift, int z0, int floor, KitMade *made, int *n, KitPainted *painted, int *pn, cJSON **events, int (*evAt)[2], int *en, int depth)
{
    static const char *dirs[8] = { "North", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest" };
    cJSON *looks = get(get(kit, "Kit"), "Looks"), *look = get(looks, dirs[facing & 7]), *p;
    if (!look) look = get(looks, "South");
    if (!look || depth > 8) return;
    cJSON_ArrayForEach(p, get(look, "Tiles")) if (*pn < 256) painted[(*pn)++] = (KitPainted){ num(p, "Tile", -1), ox + num(p, "X", 0), oy + num(p, "Y", 0) };
    cJSON_ArrayForEach(p, get(look, "Events")) if (*en < 64) { events[*en] = get(p, "Event"); evAt[*en][0] = ox + num(p, "X", 0); evAt[*en][1] = oy + num(p, "Y", 0); (*en)++; }
    cJSON_ArrayForEach(p, get(look, "Pieces"))
    {
        int kind = num(p, "Kind", 0), id = num(p, "Id", -1), pl = num(p, "Lift", 0), f = num(p, "Facing", DIR_S) & 7;
        int kx = ox + num(p, "X", 0) - pl * LIFT_SHIFT, ky = oy + num(p, "Y", 0) - pl * LIFT_SHIFT;
        if (kind == 0) { const ObjectDef *d = def_of(id); if (d && d->type == T_CUSTOM) { cJSON *inner = object_json_of(id); if (inner) kit_make(inner, f, kx, ky, lift + pl, z0, floor, made, n, painted, pn, events, evAt, en, depth + 1); continue; } }
        if (*n >= 256) break;
        int uid = world_thing_put(kind == 0 ? 4 : kind == 1 ? 3 : 5, id, 1, 0, 0, floor);
        Thing *t = thing_by_uid(uid);
        if (!t) continue;
        t->facing = f; t->z = z0 + lift + pl;
        if (kind == 0 && t->def && t->def->type == T_DOOR && cJSON_IsBool(get(p, "StartsOpen"))) t->open = cJSON_IsTrue(get(p, "StartsOpen"));
        const Sprite *s = look_of(t);
        const Picture *pic = s && s->frameCount ? frame_picture(&s->frames[0]) : NULL;
        int qw = pic ? (pic->width + UNIT - 1) / UNIT * UNIT : tileW, qh = pic ? (pic->height + UNIT - 1) / UNIT * UNIT : tileH;
        made[(*n)++] = (KitMade){ uid, kx, ky, qw, qh };
    }
}

/* A Custom object lying on the map: its body built round it (as Engine/ObjectKitBuilder.cs Expand). */
static void kit_build(int anchorUid)
{
    Thing *a = thing_by_uid(anchorUid);
    cJSON *kit = a ? object_json_of(a->itemId) : NULL;
    if (!kit) return;
    int body = a->kitOf ? a->kitOf : ++kitNextBody, kitId = a->itemId, facing = a->facing, hp = a->hp, hpSet = a->hpSet;
    int ax = a->x, ay = a->y, aox = a->offX, aoy = a->offY, afx = a->fineX, afy = a->fineY, az = a->z, onFloor = floor_of(az < 0 ? 0 : az);
    world_thing_remove(anchorUid);
    static KitMade made[256]; static KitPainted painted[256]; static cJSON *events[64]; static int evAt[64][2];
    int n = 0, pn = 0, en = 0;
    kit_make(kit, facing, 0, 0, 0, az, onFloor, made, &n, painted, &pn, events, evAt, &en, 0);
    if (!n && !pn) return;
    int l = 1 << 30, t0 = 1 << 30, r = -(1 << 30), b = -(1 << 30);
    for (int i = 0; i < n; i++) { if (made[i].kx < l) l = made[i].kx; if (made[i].ky < t0) t0 = made[i].ky; if (made[i].kx + made[i].qw > r) r = made[i].kx + made[i].qw; if (made[i].ky + made[i].qh > b) b = made[i].ky + made[i].qh; }
    for (int i = 0; i < pn; i++) { if (painted[i].kx < l) l = painted[i].kx; if (painted[i].ky < t0) t0 = painted[i].ky; if (painted[i].kx + tileW > r) r = painted[i].kx + tileW; if (painted[i].ky + tileH > b) b = painted[i].ky + tileH; }
    int W = (r - l + UNIT - 1) / UNIT * UNIT, H = (b - t0 + UNIT - 1) / UNIT * UNIT;
    /* where the Map Editor draws the copy: centred on its cell, standing on its bottom edge, raised by its lift */
    double left = ax * tileW + (tileW - W) / 2.0 + aox * UNIT + afx - az * LIFT_SHIFT, top = (ay + 1) * tileH - H + aoy * UNIT + afy - az * LIFT_SHIFT;
    for (int i = 0; i < n; i++)
    {
        Thing *p = thing_by_uid(made[i].uid);
        if (!p) continue;
        double vx = left - l + made[i].kx, vy = top - t0 + made[i].ky;
        double gx = vx + p->z * LIFT_SHIFT - (tileW - made[i].qw) / 2.0, gy = vy + p->z * LIFT_SHIFT + made[i].qh - tileH;
        int cx = (int)floor(gx / tileW), cy = (int)floor(gy / tileH), rx = (int)floor(gx - cx * tileW + 0.5), ry = (int)floor(gy - cy * tileH + 0.5);
        p->x = cx; p->y = cy; p->offX = rx / UNIT; p->offY = ry / UNIT; p->fineX = rx % UNIT; p->fineY = ry % UNIT;
        p->kitBody = body; p->kitIndex = i; p->staysPut = 1; p->homeFloor = onFloor;
        for (int k = 0; k < kitKeptCount; k++)
            if (kitKept[k].body == body && kitKept[k].index == i)
            {
                p->open = kitKept[k].open; p->locked = kitKept[k].locked; p->lit = kitKept[k].lit;
                if (kitKept[k].box) items_repark(p->uid, kitKept[k].box);
                kitKept[k] = kitKept[--kitKeptCount];
                break;
            }
        if (p->body >= 0) thing_box(p, &bodies[p->body]);
    }
    /* its floor tiles and events where they were put; its anchor kept (a save has it) */
    kitTiles = (KitTile *)realloc(kitTiles, sizeof(KitTile) * (size_t)(kitTileCount + pn + 1));
    for (int i = 0; i < pn; i++) kitTiles[kitTileCount++] = (KitTile){ body, painted[i].tile, (int)floor(left - l + painted[i].kx + 0.5), (int)floor(top - t0 + painted[i].ky + 0.5), onFloor, 0 };
    for (int i = 0; i < en; i++) if (events[i]) events_kit_add(events[i], body, (int)floor((left - l + evAt[i][0] + tileW / 2.0) / tileW), (int)floor((top - t0 + evAt[i][1] + tileH / 2.0) / tileH), onFloor);
    KitAnchor *keep = NULL;
    for (int i = 0; i < kitAnchorCount; i++) if (kitAnchors[i].instanceId == body) keep = &kitAnchors[i];
    if (!keep)
    {
        cJSON *list = get(get(get(gameJson, "Project"), "Map"), "KitAnchors");
        if (!list) { list = cJSON_CreateArray(); cJSON_AddItemToObject(get(get(gameJson, "Project"), "Map"), "KitAnchors", list); }
        cJSON *e = cJSON_CreateObject();
        cJSON_AddNumberToObject(e, "InstanceId", body); cJSON_AddNumberToObject(e, "ObjectId", kitId);
        cJSON_AddItemToArray(list, e);
        kitAnchors = (KitAnchor *)realloc(kitAnchors, sizeof(KitAnchor) * (size_t)(kitAnchorCount + 1));
        keep = &kitAnchors[kitAnchorCount++];
        memset(keep, 0, sizeof *keep);
        keep->json = e; keep->instanceId = body; keep->objectId = kitId;
    }
    keep->gone = 0; keep->hp = hp; keep->hpSet = hpSet;
    cJSON_DeleteItemFromObject(keep->json, "KitGone");
    cJSON_DeleteItemFromObject(keep->json, "X"); cJSON_AddNumberToObject(keep->json, "X", ax);
    cJSON_DeleteItemFromObject(keep->json, "Y"); cJSON_AddNumberToObject(keep->json, "Y", ay);
    cJSON_DeleteItemFromObject(keep->json, "OffsetX"); cJSON_AddNumberToObject(keep->json, "OffsetX", aox);
    cJSON_DeleteItemFromObject(keep->json, "OffsetY"); cJSON_AddNumberToObject(keep->json, "OffsetY", aoy);
    cJSON_DeleteItemFromObject(keep->json, "Z"); cJSON_AddNumberToObject(keep->json, "Z", az);
    cJSON_DeleteItemFromObject(keep->json, "Facing"); cJSON_AddNumberToObject(keep->json, "Facing", facing);
    settle_all();
    { char line[200]; int len = snprintf(line, sizeof line, "Object Kit: body %d built at (%d,%d):", body, ax, ay);
      for (int i = 0; i < n && len < 180; i++) { Thing *p = thing_by_uid(made[i].uid); if (p) len += snprintf(line + len, sizeof line - (size_t)len, " (%d,%d +%d,%d f%d,%d)", p->x, p->y, p->offX, p->offY, p->fineX, p->fineY); }
      game_log(line); }
}

/* Every Custom object lying on the map without its body (put down, dropped from a pack): its body built round it. */
static void kit_build_loose(void);
void world_kit_settle(void) { kit_build_loose(); }
static void kit_build_loose(void)
{
    int dragged = gumps_dragged_map_thing();
    for (int i = 0; i < thingCount; i++)
        if (!things[i].gone && things[i].def && things[i].def->type == T_CUSTOM && !things[i].kitBody && things[i].uid != dragged)
            kit_build(things[i].uid);
}

/* ---------------- Things struck and broken (Attack Object) ---------------- */

/* Its hit points in play, starting from its own (Game_object::reduce_health). */
int world_thing_hp(int uid, int initial)
{
    Thing *t = thing_by_uid(uid);
    if (!t) return 0;
    if (!t->hpSet) { t->hp = initial; t->hpSet = 1; }
    return t->hp;
}

void world_thing_set_hp(int uid, int hp) { Thing *t = thing_by_uid(uid); if (t) { t->hp = hp; t->hpSet = 1; } }
int world_thing_z(int uid) { Thing *t = thing_by_uid(uid); return t ? t->z : 0; }
int world_thing_floor(int uid) { Thing *t = thing_by_uid(uid); return t ? floor_of(t->z) : 1; }
int world_thing_spent(int uid) { Thing *t = thing_by_uid(uid); return t && t->spent; }
int world_thing_belongs_to(int uid) { Thing *t = thing_by_uid(uid); return !t ? -1 : t->owner ? t->owner - 1 : num(t->placed, "BelongsToId", -1); }
void world_thing_set_belongs(int uid, int characterId) { Thing *t = thing_by_uid(uid); if (t) t->owner = characterId + 1; }

/* A window's glass broken where it is: its Broken picture from now on. */
void world_thing_break_glass(int uid, const Sprite *broken) { Thing *t = thing_by_uid(uid); if (t) { t->spent = 1; if (broken) t->lookOverride = broken; } }

void world_thing_center(int uid, double *px, double *py)
{
    Thing *t = thing_by_uid(uid);
    *px = t ? t->x * tileW + tileW / 2.0 : 0; *py = t ? t->y * tileH + tileH / 2.0 : 0;
}

/* Things on the map (not gone) whose cell middle is within a distance (pixels, the larger axis) of a point. */
int world_things_near(double px, double py, double reach, int *out, int max)
{
    int n = 0;
    for (int i = 0; i < thingCount && n < max; i++)
    {
        const Thing *t = &things[i];
        if (t->gone) continue;
        double x = t->x * tileW + tileW / 2.0, y = t->y * tileH + tileH / 2.0;
        if (fmax(fabs(x - px), fabs(y - py)) <= reach) out[n++] = t->uid;
    }
    return n;
}

/* A sprite played once at a cell (a blast), then gone. */
void world_effect_once(const Sprite *sprite, int cellX, int cellY)
{
    if (!sprite) return;
    int id = world_effect_start(sprite, -1, cellX, cellY);
    if (id >= 0) effects[id].until = lastMs + (uint32_t)(sprite->totalMs > 0 ? sprite->totalMs : 500);
}

/* The tile a floor shows at a cell (-1: none), as Change Tile sets it. */
int world_get_tile(int x, int y, int onFloor)
{
    if (x < 0 || y < 0 || x >= mapW || y >= mapH || onFloor < 1 || onFloor > MAX_FLOORS || !floors[onFloor]) return -1;
    return floors[onFloor][y * mapW + x];
}

/* ---------------- For the inventory windows (gumps.c) ---------------- */

/* A sprite scaled into a box on the screen (kept in proportion, centred). */
/* A picture see-through (0-255 opaque): Ultima 8's equip preview. */
void world_blit_alpha(uint32_t *pixels, const Picture *picture, int x, int y, int w, int h, int opacity) { screen = pixels; blitOpacity = opacity; blit_box(picture, x, y, w, h); blitOpacity = 255; }
void world_blit(uint32_t *pixels, const Picture *picture, int x, int y, int w, int h)
{
    screen = pixels;
    blit_box(picture, x, y, w, h);
}

/* How a carried thing looks: an object's own picture (lit, spent), a book's or container's (a locked container: its Locked picture). */
/* A carried thing's look (GameTestWindow.StateOf(InventoryItemInstance) + ObjectLooks.SpriteFor): as a placed one in the same
   state - lit or spent, how many (a bundle's picture), what it holds. */
const Sprite *world_item_look(int category, int itemId, int lit, int spent, int locked, int quantity, int liquid)
{
    if (category == 4)
    {
        const ObjectDef *d = def_of(itemId);
        if (!d) return NULL;
        Thing as;
        memset(&as, 0, sizeof as);
        as.def = d; as.lit = lit; as.spent = spent; as.quantity = quantity > 1 ? quantity : 1; as.liquid = liquid; as.facing = DIR_S;
        return look_of(&as);
    }
    if (category == 5 && itemId <= -1000) return body_look(-1000 - itemId, NULL, NULL); /* a body carried */
    cJSON *list = category == 5 ? get(get(get(gameJson, "Project"), "Containers"), "Containers") : get(get(gameJson, "Books"), "Books"), *o;
    cJSON_ArrayForEach(o, list)
        if (num(o, "Id", -2) == itemId)
        {
            /* locked: 1 locked, 2 magically locked, 4 open (Ultima 6 - Nuvie's chest frames; each look only when set, b845) */
            const Sprite *magicLook = (locked & 2) && category == 5 && str(o, "MagicLockedSpriteName")[0] ? sprite_find(str(o, "MagicLockedSpriteGroup"), str(o, "MagicLockedSpriteName")) : NULL;
            if (magicLook) return magicLook;
            const Sprite *lockedLook = (locked & 3) && category == 5 && str(o, "LockedSpriteName")[0] ? sprite_find(str(o, "LockedSpriteGroup"), str(o, "LockedSpriteName")) : NULL;
            if (lockedLook) return lockedLook;
            const Sprite *openLook = (locked & 4) && !(locked & 3) && category == 5 && str(o, "OpenSpriteName")[0] ? sprite_find(str(o, "OpenSpriteGroup"), str(o, "OpenSpriteName")) : NULL;
            return openLook ? openLook : sprite_find(str(o, "SpriteGroup"), str(o, "SpriteName"));
        }
    return NULL;
}

/* A thing on the map as it looks now. */
const Sprite *world_thing_sprite(int uid) { Thing *t = thing_by_uid(uid); return t ? look_of(t) : NULL; }

/* The map cell under a point on the screen, on the player's floor. */
void world_screen_cell(int sx, int sy, int *x, int *y, int *onFloor)
{
    double mx = sx + cameraX, my = sy + cameraY;
    if (u8View) { double a = mx - u8OriginX, b = 2 * my; mx = (a + b) / 2; my = (b - a) / 2; } /* Ultima 8: the diamond view back on the map (ToMap) */
    *x = (int)floor(mx / tileW); *y = (int)floor(my / tileH); *onFloor = floor_of(player.lift);
}

/* ---------------- Reach (GameTestWindow.Reach: Exult's Fast_pathfinder_client::is_grabable, paths.cc) ----------------
   1. Within 1 tile (8px unit) of the player, sizes counted (Game_object::distance): reachable.
   2. Else, for margins 1..5: a short A* walk by the player's footprint (a step rises or drops at most 1 lift, 8 ways, no
      cutting corners, at most 2x the distance (8..64 steps)) till the footprint touches the target box grown by the margin
      and is within 5 lifts of it.
   3. From there a straight 3D line (Zombie) to the target's nearest edge must not pass through anything solid that can't be
      moved. Walls, doors and windows reach up to the roof; you reach over a table. */

#define MAX_GRAB_DIST 5
typedef struct T3 { int x, y, z; } T3;
typedef struct Vol { int x, y, z, w, d, h; } Vol;
typedef struct ReachSolid { Body b; int table, movable, owner; } ReachSolid; /* owner: its thing's uid, or -(the actor + 2) */
static ReachSolid *reachSolids; static int reachSolidCount, reachSolidCap;

static int vol_has(const Vol *v, T3 t) { return t.x >= v->x && t.x < v->x + v->w && t.y >= v->y && t.y < v->y + v->d && t.z >= v->z && t.z < v->z + v->h; }
static T3 anchor_of(const Vol *v) { T3 t = { v->x + v->w - 1, v->y + v->d - 1, v->z }; return t; }
static int imax(int a, int b) { return a > b ? a : b; }
static int tile_distance(T3 a, T3 b) { return imax(imax(abs(b.x - a.x), abs(b.y - a.y)), abs(b.z - a.z)); }

static int reachOwner; /* whose the next solid is (ReachSolid.owner) */
static int u8_can_reach(const Vol *target, int rangeUnits, int owner, const Vol *stuckIn);
static int u8Landing;
static void add_reach_solid(const Body *b, int table, int movable)
{
    if (b->z <= -100000 || b->width <= 0 || b->depth <= 0) return;
    if (reachSolidCount >= reachSolidCap) { reachSolidCap = reachSolidCap * 2 + 64; reachSolids = (ReachSolid *)realloc(reachSolids, sizeof(ReachSolid) * (size_t)reachSolidCap); }
    ReachSolid *r = &reachSolids[reachSolidCount++];
    r->b = *b; r->table = table; r->movable = movable; r->owner = reachOwner;
}

/* ReachQuery's solids: the things' boxes (walls, doors and windows to the roof), the upper floors' slabs, the characters. */
static void reach_solids(void)
{
    reachSolidCount = 0;
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || t->body < 0) continue;
        int type = t->def ? t->def->type : -1;
        int wallLike = type == T_WALL || type == T_DOOR || type == T_WINDOW;
        for (int k = 0; k < t->bodyN; k++)
        {
            Body b = bodies[t->body + k];
            if (wallLike && b.height < 64) b.height = 64;
            reachOwner = t->uid;
            add_reach_solid(&b, type == T_TABLE, t->def ? t->def->portable : 1); /* IsMovable: an object if Portable; books and containers can always be moved */

        }
    }
    reachOwner = 0;
    for (int i = slabStart; i < slabEnd; i++) add_reach_solid(&bodies[i], 0, 0); /* a floor overhead: not reached through */
    for (int i = 0; i < npcCount; i++) if (!npcs[i].gone && npcs[i].body >= 0) { reachOwner = -(i + 1 + 2); add_reach_solid(&bodies[npcs[i].body], 0, 1); }
}

/* BlockingAt / ReachBlockerAt: the solid filling this tile and lift (forReach: not a table). -1: none. */
static int reach_blocker(T3 t, int forReach)
{
    for (int i = 0; i < reachSolidCount; i++)
    {
        const Body *b = &reachSolids[i].b;
        if (t.x >= b->left && t.x < b->left + b->width && t.y >= b->top && t.y < b->top + b->depth && t.z >= b->z && t.z < b->z + b->height)
        {
            if (forReach && reachSolids[i].table) continue;
            return i;
        }
    }
    return -1;
}

static int reach_at_goal(T3 tile, T3 goal, int bl, int bt, int bw, int bd, int aw, int ad)
{
    int dz = tile.z - goal.z;
    if (dz > 5 || dz < -5) return 0;
    int left = tile.x - aw + 1, top = tile.y - ad + 1;
    return left < bl + bw && bl < left + aw && top < bt + bd && bt < top + ad;
}

/* StepTo: the player's footprint (lower-right at this tile), 1 lift tall, rising or dropping at most 1 lift; -1 blocked.
   Remembered per tile for this question (each is asked several times: the diagonals' corners). */
#define STEP_MEMO 8192
typedef struct StepMemo { int x, y, z, lift, used; } StepMemo;
static StepMemo stepMemo[STEP_MEMO];
static int reach_step(int x, int y, int z, int aw, int ad)
{
    unsigned h = ((unsigned)(x * 73856093) ^ (unsigned)(y * 19349663) ^ (unsigned)(z * 83492791)) & (STEP_MEMO - 1);
    for (int probe = 0; probe < 16; probe++, h = (h + 1) & (STEP_MEMO - 1))
    {
        StepMemo *m = &stepMemo[h];
        if (m->used && m->x == x && m->y == y && m->z == z) return m->lift;
        if (!m->used) { m->used = 1; m->x = x; m->y = y; m->z = z; m->lift = try_step(x - aw + 1, y - ad + 1, aw, ad, z, 1); return m->lift; }
    }
    return try_step(x - aw + 1, y - ad + 1, aw, ad, z, 1);
}

/* path.cc Find_path (A*) with Fast_pathfinder_client's costs and limits: the steps (not the start) into out; -1 no path.
   The open list a binary heap ordered by total, then by when added (the Windows engine's priority queue). */
#define REACH_NODES 8192
typedef struct ReachNode { T3 at; int cost, parent, closed; } ReachNode;
typedef struct HeapEntry { int total; long order; int node; } HeapEntry;
static ReachNode reachNodes[REACH_NODES];
static HeapEntry reachHeap[REACH_NODES * 4];
static int reachHash[16384];
static unsigned reach_key(T3 t) { return ((unsigned)(t.x * 73856093) ^ (unsigned)(t.y * 19349663) ^ (unsigned)(t.z * 83492791)) & 16383u; }
static int reach_find(T3 t)
{
    for (unsigned h = reach_key(t);; h = (h + 1) & 16383u)
    {
        int i = reachHash[h];
        if (i < 0) return -1;
        if (reachNodes[i].at.x == t.x && reachNodes[i].at.y == t.y && reachNodes[i].at.z == t.z) return i;
    }
}
static int reach_add(T3 t, int *count)
{
    if (*count >= REACH_NODES) return -1;
    unsigned h = reach_key(t);
    while (reachHash[h] >= 0) h = (h + 1) & 16383u;
    reachHash[h] = *count;
    reachNodes[*count].at = t;
    return (*count)++;
}
static int heap_less(const HeapEntry *a, const HeapEntry *b) { return a->total < b->total || (a->total == b->total && a->order < b->order); }
static void heap_push(int *n, HeapEntry e)
{
    if (*n >= REACH_NODES * 4) return;
    int i = (*n)++;
    while (i > 0) { int p = (i - 1) / 2; if (!heap_less(&e, &reachHeap[p])) break; reachHeap[i] = reachHeap[p]; i = p; }
    reachHeap[i] = e;
}
static HeapEntry heap_pop(int *n)
{
    HeapEntry top = reachHeap[0], last = reachHeap[--(*n)];
    int i = 0;
    for (;;)
    {
        int c = 2 * i + 1;
        if (c >= *n) break;
        if (c + 1 < *n && heap_less(&reachHeap[c + 1], &reachHeap[c])) c++;
        if (!heap_less(&reachHeap[c], &last)) break;
        reachHeap[i] = reachHeap[c]; i = c;
    }
    if (*n > 0) reachHeap[i] = last;
    return top;
}

static int reach_path(T3 start, T3 goal, int bl, int bt, int bw, int bd, int aw, int ad, T3 *out, int max)
{
    int estimate0 = tile_distance(start, goal);
    int maxCost = 2 * estimate0; if (maxCost < 8) maxCost = 8; if (maxCost > 64) maxCost = 64; /* "Don't try too hard." */
    for (int i = 0; i < 16384; i++) reachHash[i] = -1;
    int count = 0, heapN = 0; long order = 0;
    int s = reach_add(start, &count);
    reachNodes[s].cost = 0; reachNodes[s].parent = -1; reachNodes[s].closed = 0;
    heap_push(&heapN, (HeapEntry){ estimate0, order++, s });
    while (heapN > 0)
    {
        HeapEntry e = heap_pop(&heapN);
        int cur = e.node;
        if (reachNodes[cur].closed) continue; /* a stale entry */
        reachNodes[cur].closed = 1;
        T3 c = reachNodes[cur].at;
        if (reach_at_goal(c, goal, bl, bt, bw, bd, aw, ad))
        {
            int n = 0;
            for (int k = cur; reachNodes[k].parent >= 0; k = reachNodes[k].parent) n++;
            if (n > max) return -1;
            int k = cur;
            for (int i = n - 1; i >= 0; i--) { out[i] = reachNodes[k].at; k = reachNodes[k].parent; }
            return n;
        }
        int costHere = reachNodes[cur].cost;
        for (int dy = -1; dy <= 1; dy++)
            for (int dx = -1; dx <= 1; dx++)
            {
                if (!dx && !dy) continue;
                int lift = reach_step(c.x + dx, c.y + dy, c.z, aw, ad);
                if (lift < 0) continue;
                if (dx && dy && (reach_step(c.x + dx, c.y, c.z, aw, ad) < 0 || reach_step(c.x, c.y + dy, c.z, aw, ad) < 0)) continue; /* no cutting a corner */
                T3 next = { c.x + dx, c.y + dy, lift };
                int newCost = costHere + 1, estimate = tile_distance(next, goal);
                if (newCost + estimate >= maxCost) continue; /* too far away */
                int k = reach_find(next);
                if (k >= 0 && reachNodes[k].cost <= newCost) continue;
                if (k < 0 && (k = reach_add(next, &count)) < 0) continue;
                reachNodes[k].cost = newCost; reachNodes[k].parent = cur; reachNodes[k].closed = 0;
                heap_push(&heapN, (HeapEntry){ newCost + estimate, order++, k });
            }
    }
    return -1;
}

/* paths.cc Get_closest_edge */
static void closest_edge(const Vol *from, const Vol *to, T3 *p1, T3 *p2)
{
    if (p2->x < p1->x) p1->x = from->x; else p2->x = to->x;
    if (p2->y < p1->y) p1->y = from->y; else p2->y = to->y;
    if (p2->z < p1->z) p2->z += to->h - 1;
    p1->z += from->h - 1;
}

/* Game_object::distance with both sizes counted, then Tile_coord::distance */
static int exult_distance(const Vol *a, const Vol *b)
{
    T3 t1 = anchor_of(a), t2 = anchor_of(b);
    int x1 = t1.x, y1 = t1.y, z1 = t1.z, x2 = t2.x, y2 = t2.y, z2 = t2.z;
    if (x2 > x1) x2 -= b->w - 1; else if (x2 < x1) x1 -= a->w - 1;
    if (y2 > y1) y2 -= b->d - 1; else if (y2 < y1) y1 -= a->d - 1;
    int dz = z1 - z2;
    if (dz < 0) { if (z1 + a->h > z2) z1 = z2; else z1 += a->h; }
    else if (dz > 0) { if (z2 + b->h > z1) z2 = z1; else z2 += b->h; }
    return imax(imax(abs(x2 - x1), abs(y2 - y1)), abs(z2 - z1));
}

/* Zombie.cc: a straight line through 3D tiles (not the start), stopping below ground. Returns how many. */
static int zombie_line(T3 from, T3 to, T3 *out, int max)
{
    int d[3] = { to.x - from.x, to.y - from.y, to.z - from.z };
    if (!d[0] && !d[1] && !d[2]) return 0;
    int a[3] = { abs(d[0]), abs(d[1]), abs(d[2]) }, dir[3] = { d[0] >= 0 ? 1 : -1, d[1] >= 0 ? 1 : -1, d[2] >= 0 ? 1 : -1 };
    int cur[3] = { from.x, from.y, from.z };
    int major, m1, m2;
    if (a[2] >= a[0] && a[2] >= a[1]) { major = 2; m1 = 0; m2 = 1; }
    else if (a[1] >= a[0] && a[1] >= a[2]) { major = 1; m1 = 0; m2 = 2; }
    else { major = 0; m1 = 1; m2 = 2; }
    int sum1 = 0, sum2 = 0, n = 0;
    for (int remaining = a[major]; remaining > 0 && n < max; remaining--)
    {
        sum1 += a[m1]; sum2 += a[m2];
        int step1 = sum1 / a[major], step2 = sum2 / a[major];
        sum1 %= a[major]; sum2 %= a[major];
        cur[major] += dir[major]; cur[m1] += dir[m1] * step1; cur[m2] += dir[m2] * step2;
        if (cur[2] < 0) break;
        out[n].x = cur[0]; out[n].y = cur[1]; out[n].z = cur[2]; n++;
    }
    return n;
}

/* Staying where it's put (IsReachable's stuckIn): what it's stuck in or on - solids over its footprint - doesn't stand in the way. */
static const Vol *reachStuckIn;

/* Fast_pathfinder_client::is_grabable_internal */
static int grabable_internal(const Vol *fromVol, T3 targetTile, const Vol *toVol, int bl, int bt, int bw, int bd)
{
    T3 fromTile = anchor_of(fromVol), src = fromTile, dst = targetTile;
    closest_edge(fromVol, toVol, &src, &dst);
    src = fromTile; src.z = fromVol->z; /* the walk starts from where the player really stands */
    static T3 path[128];
    int n = reach_path(src, dst, bl, bt, bw, bd, fromVol->w, fromVol->d, path, 128);
    if (n < 0) return 0;
    T3 t = fromTile;
    for (int i = 0; i < n; i++)
    {
        t = path[i];
        if (!(t.x == fromTile.x && t.y == fromTile.y && t.z == fromTile.z) && !reach_at_goal(t, dst, bl, bt, bw, bd, fromVol->w, fromVol->d) && reach_blocker(t, 0) >= 0) return 0; /* blocked */
    }
    if (!reach_at_goal(t, dst, bl, bt, bw, bd, fromVol->w, fromVol->d)) return 0;
    Vol moved = *fromVol;
    moved.x += t.x - src.x; moved.y += t.y - src.y; moved.z += t.z - src.z;
    dst = targetTile;
    closest_edge(&moved, toVol, &t, &dst);
    static T3 line[256];
    int m = zombie_line(t, dst, line, 256);
    if (m == 0) return 0; /* "if (zpath.get_num_steps() == 0) return false;" */
    for (int i = 0; i < m; i++)
    {
        if (vol_has(toVol, line[i]) || vol_has(fromVol, line[i]) || vol_has(&moved, line[i])) continue;
        int b = reach_blocker(line[i], 1);
        if (b >= 0 && !reachSolids[b].movable)
        {
            const Body *o = &reachSolids[b].b;
            const Vol *s = reachStuckIn;
            if (!(s && o->left < s->x + s->w && s->x < o->left + o->width && o->top < s->y + s->d && s->y < o->top + o->depth)) return 0;
        }
    }
    return 1;
}

static int grabable(Vol target, int isSpot)
{
    int l, t;
    player_foot(player.px, player.py, &l, &t);
    Vol from = { l, t, player.lift, player.sizeX, player.sizeY, player.sizeZ };
    Vol near = target;
    if (isSpot) { near.w = 1; near.d = 1; near.h = 0; }
    if (exult_distance(&from, &near) <= 1) return 1;
    reach_solids();
    memset(stepMemo, 0, sizeof stepMemo);
    /* the walk can't go further than 64 tiles: only the boxes round here are looked at for each step */
    stepWindowOn = 1; stepWindowL = from.x - 70; stepWindowT = from.y - 70; stepWindowR = from.x + 70; stepWindowB = from.y + 70; stepWindowN = 0;
    for (int i = 0; i < bodyCount; i++)
        if (bodies[i].left < stepWindowR && bodies[i].left + bodies[i].width > stepWindowL && bodies[i].top < stepWindowB && bodies[i].top + bodies[i].depth > stepWindowT)
        { if (stepWindowN >= stepWindowCap) { stepWindowCap = stepWindowCap * 2 + 256; stepWindow = (int *)realloc(stepWindow, sizeof(int) * (size_t)stepWindowCap); } stepWindow[stepWindowN++] = i; }
    int found = 0;
    for (int margin = 1; margin <= MAX_GRAB_DIST; margin++)
    {
        int bl = target.x - margin, bt = target.y - margin;
        int bw = isSpot ? 2 * margin : target.w + 2 * margin, bd = isSpot ? 2 * margin : target.d + 2 * margin;
        if (grabable_internal(&from, anchor_of(&target), &target, bl, bt, bw, bd)) { found = 1; break; }
    }
    stepWindowOn = 0;
    return found;
}

/* Is this thing on the map within the player's reach (its own box, solid or not)? */
/* A kite in the air: the lift it's at (flying), or back to normal (-1). */
void world_thing_set_flying(int uid, int lift)
{
    Thing *t = thing_by_uid(uid);
    if (!t) return;
    t->flying = lift >= 0 ? lift + 1 : 0;
    if (lift >= 0) t->z = lift;
    else settle_all();
}

void world_actor_joined(int actor, const Sprite *sprite, int frame)
{
    Actor *a = actor_of(actor);
    if (a) { a->joinedSprite = sprite; a->joinedFrame = frame; }
}

int world_reachable_thing(int uid)
{
    Thing *t = thing_by_uid(uid);
    if (!t) return 0;
    if (t->flying && abs(t->z - player.lift) >= LIFTS_PER_FLOOR) return 0; /* a kite up in the air: not from the ground */
    Body b;
    thing_box(t, &b);
    Vol v = { b.left, b.top, b.z, b.width > 0 ? b.width : 1, b.depth > 0 ? b.depth : 1, b.height > 0 ? b.height : 1 };
    if (u8View) return u8_can_reach(&v, 128, t->uid, t->staysPut ? &v : NULL); /* Ultima 8: Pentagram's reach - 128 and a clear line */
    reachStuckIn = t->staysPut ? &v : NULL;
    int reached = grabable(v, 0);
    reachStuckIn = NULL;
    return reached;
}

/* Is this spot (the middle of a cell, at a lift) within the player's reach (IsSpotReachable)? */
int world_reachable(int x, int y, int z)
{
    Vol v = { x * unitsX + unitsX / 2, y * unitsY + unitsY / 2, z, 1, 1, 1 };
    if (u8View) return u8Landing || u8_can_reach(&v, 128, 0, NULL); /* Ultima 8: Pentagram's reach; a thrown thing lands where it falls */
    return grabable(v, 1);
}


/* ---------------- Ultima 8's reach (U8GameWindow.U8Reach: Pentagram's Item::canReach) ----------------
   The gap between the two footprints, along each axis, at most 128 of Ultima 8's units (a map cell), and a clear line - feet to
   feet, middle to middle (from eye height when tall), or eye height to its top - through nothing solid but the target itself (and
   what a staying thing is stuck in). Talking: beside them (32). A thrown thing lands where it falls (u8Landing). */

static int u8Landing;
void world_u8_landing(int on) { u8Landing = on; }

static Vol player_vol(void)
{
    int l, t;
    player_foot(player.px, player.py, &l, &t);
    Vol v = { l, t, player.lift, player.sizeX, player.sizeY, player.sizeZ };
    return v;
}

static int u8_line_of_sight(const Vol *me, const Vol *target, int owner, const Vol *stuckIn)
{
    reach_solids();
    int meX = me->x + me->w / 2, meY = me->y + me->d / 2, toX = target->x + target->w / 2, toY = target->y + target->d / 2;
    int eye = me->h > 2 ? me->z + me->h - 1 : me->z;
    T3 lines[3][2] = {
        { { meX, meY, me->z }, { toX, toY, target->z } },
        { { meX, meY, eye }, { toX, toY, target->z + target->h / 2 } },
        { { meX, meY, eye }, { toX, toY, target->z + (target->h - 1 > 0 ? target->h - 1 : 0) } } };
    static T3 line[512];
    for (int k = 0; k < 3; k++)
    {
        int n = zombie_line(lines[k][0], lines[k][1], line, 512), clear = 1;
        for (int i = 0; i < n && clear; i++)
        {
            if (vol_has(target, line[i]) || vol_has(me, line[i])) continue;
            int b = reach_blocker(line[i], 0);
            if (b < 0) continue;
            if (owner && reachSolids[b].owner == owner) continue;
            const Body *o = &reachSolids[b].b;
            if (stuckIn && o->left < stuckIn->x + stuckIn->w && stuckIn->x < o->left + o->width && o->top < stuckIn->y + stuckIn->d && stuckIn->y < o->top + o->depth) continue;
            clear = 0;
        }
        if (clear) return 1;
    }
    return 0;
}

/* CanReachU8: within so many of Ultima 8's units (the footprints' gap) and a clear line. */
static int u8_can_reach(const Vol *target, int rangeUnits, int owner, const Vol *stuckIn)
{
    Vol me = player_vol();
    double unitsPerFoot = 8.0 * 128 / (tileW > 0 ? tileW : 1);
    int range = (int)floor(rangeUnits / unitsPerFoot);
    int gapX = imax(0, imax(target->x - (me.x + me.w), me.x - (target->x + target->w)));
    int gapY = imax(0, imax(target->y - (me.y + me.d), me.y - (target->y + target->d)));
    if (gapX > range || gapY > range) return 0;
    return u8_line_of_sight(&me, target, owner, stuckIn);
}

static Vol actor_vol(const Actor *a)
{
    int l, t;
    foot_at(a, a->px, a->py, &l, &t);
    Vol v = { l, t, a->lift, a->sizeX, a->sizeY, a->sizeZ };
    return v;
}

/* IsBesideU8: talking to someone - you stand beside them (and can see them). */
int world_u8_beside(int actor)
{
    const Actor *a = actor_of(actor);
    if (!a || actor == 0) return 1;
    Vol v = actor_vol(a);
    return u8_can_reach(&v, 32, -(actor + 2), NULL);
}

/* Handing something to a party member: only within reach (128). */
int world_u8_reaches_actor(int actor)
{
    const Actor *a = actor_of(actor);
    if (!a || actor == 0 || u8Landing) return 1;
    Vol v = actor_vol(a);
    return u8_can_reach(&v, 128, -(actor + 2), NULL);
}

/* TryThrowU8's tests: a cell's middle within the throw range (Ultima 8's units) and a clear path. 1 yes, 0 too far, -1 in the way. */
int world_u8_can_throw_to(int cellX, int cellY, int rangeUnits)
{
    Vol spot = { cellX * unitsX + unitsX / 2, cellY * unitsY + unitsY / 2, player.lift, 1, 1, 1 }, me = player_vol();
    double unitsPerFoot = 8.0 * 128 / (tileW > 0 ? tileW : 1);
    int range = (int)floor(rangeUnits / unitsPerFoot);
    if (imax(0, imax(spot.x - (me.x + me.w), me.x - (spot.x + spot.w))) > range || imax(0, imax(spot.y - (me.y + me.d), me.y - (spot.y + spot.d))) > range) return 0;
    return u8_line_of_sight(&me, &spot, 0, NULL) ? 1 : -1;
}

/* The canvas (the screen plus the camera) and back: a thrown thing's landing point is kept on it. */
void world_camera_now(double *x, double *y) { *x = cameraX; *y = cameraY; }
void world_screen_to_map(double sx, double sy, double *mx, double *my)
{
    double cx = sx + cameraX, cy = sy + cameraY;
    if (u8View) { double a = cx - u8OriginX, b = 2 * cy; *mx = (a + b) / 2; *my = (b - a) / 2; return; }
    *mx = cx; *my = cy;
}
void world_map_to_screen(double mx, double my, double *sx, double *sy)
{
    if (u8View) { *sx = u8_sx(mx, my) - cameraX; *sy = u8_sy(mx, my) - cameraY; return; }
    *sx = mx - cameraX; *sy = my - cameraY;
}

/* A picture by its middle at a map point raised by some pixels (a thrown thing in the air). */
void world_draw_center(uint32_t *pixels, const Picture *pic, double mx, double my, double rise)
{
    if (!pic) return;
    double sx, sy;
    world_map_to_screen(mx - rise, my - rise, &sx, &sy);
    screen = pixels;
    blit_box(pic, (int)floor(sx - pic->width / 2.0), (int)floor(sy - pic->height / 2.0), pic->width, pic->height);
}
/* A stack on the map grows (a stackable thing dropped on it). */
void world_thing_add_quantity(int uid, int n) { Thing *t = thing_by_uid(uid); if (t) t->quantity += n; }
int world_thing_quantity(int uid) { Thing *t = thing_by_uid(uid); return t ? t->quantity : 0; }

/* The thing of that kind on exactly that cell (not gone), or 0. */
/* Things on it (b1104): a placed object on the cell x, y that puts this thing on a free spot - its uid after it did, 0 none. */
int world_spot_put_at(int x, int y, int objectId)
{
    for (int i = thingCount - 1; i >= 0; i--)
    {
        const Thing *t = &things[i];
        if (!t->gone && t->category == 4 && t->x == x && t->y == y && world_spot_put(t->uid, objectId)) return t->uid;
    }
    return 0;
}

int world_thing_at_cell(int category, int itemId, int x, int y, int except)
{
    for (int i = thingCount - 1; i >= 0; i--)
    {
        const Thing *t = &things[i];
        if (!t->gone && t->uid != except && t->category == category && (itemId < 0 || t->itemId == itemId) && t->x == x && t->y == y) return t->uid;
    }
    return 0;
}

/* Let go of by hand (drag.cc drop_on_map): its picture's top-left on the screen - the cell under its middle, and the 8-pixel offset that keeps it exactly where it was shown. */
static int grabable(Vol target, int isSpot);

/* drag.cc drop_at_lift (TryResolveMapPlacement): where it came to rest - its own tile (the lower right of its footprint) at the
   lift it lies on - must be in reach, except when it's just lower than the player, so it can fall down. Not Ultima 8 (its own
   reach and throwing). */
static int drop_spot_reachable(Thing *t)
{
    if (u8View) return 1;
    Body b;
    thing_box(t, &b);
    int hidden = t->body >= 0 ? bodies[t->body].z : 0;
    if (t->body >= 0) bodies[t->body].z = -100000; /* not in its own way */
    Vol spot = { b.left + (b.width > 0 ? b.width : 1) - 1, b.top + (b.depth > 0 ? b.depth : 1) - 1, t->z, 1, 1, 1 };
    int ok = grabable(spot, 1);
    if (!ok && player.lift > t->z) { spot.z = player.lift; ok = grabable(spot, 1); }
    if (t->body >= 0) bodies[t->body].z = hidden;
    return ok;
}

int world_thing_drop_at(int uid, int sx, int sy, int onFloor)
{
    Thing *t = thing_by_uid(uid);
    if (!t) return 0;
    int wasX = t->x, wasY = t->y, wasOffX = t->offX, wasOffY = t->offY, wasZ = t->z, wasFloor = t->homeFloor;
    const Picture *p = sprite_picture_at(look_of(t), 0);
    int qw = p ? (p->width + UNIT - 1) / UNIT * UNIT : tileW, qh = p ? (p->height + UNIT - 1) / UNIT * UNIT : tileH;
    double left = sx + cameraX, top = sy + cameraY;
    if (u8View && p)
    {
        /* Ultima 8 (U8GameWindow.Interaction): the ghost's bottom-middle is the nearest corner of the cell it lands on - back on the
           map, where the engine's own placement would have put its top-left */
        double a = left + p->width / 2.0 - u8OriginX, b = 2 * (top + p->height);
        double mx = (a + b) / 2, my = (b - a) / 2;
        left = mx - tileW / 2.0 - p->width / 2.0; top = my - p->height;
    }
    int cx = (int)floor((left + qw / 2.0) / tileW), cy = (int)floor((top + qh / 2.0) / tileH);
    cx = cx < 0 ? 0 : cx >= mapW ? mapW - 1 : cx; cy = cy < 0 ? 0 : cy >= mapH ? mapH - 1 : cy;
    double defaultLeft = cx * tileW + (tileW - qw) / 2.0, defaultTop = (cy + 1) * tileH - qh;
    world_thing_move(uid, cx, cy, onFloor);
    t = thing_by_uid(uid);
    t->offX = (int)floor((left - defaultLeft) / UNIT + 0.5); t->offY = (int)floor((top - defaultTop) / UNIT + 0.5);
    Body b;
    thing_box(t, &b);
    if (t->body >= 0) bodies[t->body].z = -100000;
    t->z = standing_lift(b.left, b.top, b.width, b.depth, onFloor);
    if (t->body >= 0) { if (bodies[t->body].width || t->solid) thing_box(t, &bodies[t->body]); }
    if (!drop_spot_reachable(t))
    {
        /* out of reach (behind a wall): back where it was */
        world_thing_move(uid, wasX, wasY, wasFloor);
        t = thing_by_uid(uid);
        t->offX = wasOffX; t->offY = wasOffY; t->z = wasZ;
        if (t->body >= 0) { if (bodies[t->body].width || t->solid) thing_box(t, &bodies[t->body]); }
        return 0;
    }
    settle_all();
    return 1;
}

/* ---------------- Saving (GameSaveData.Map): the map as it is now ---------------- */

static void set_num(cJSON *o, const char *k, double v) { if (get(o, k)) cJSON_ReplaceItemInObject(o, k, cJSON_CreateNumber(v)); else cJSON_AddNumberToObject(o, k, v); }
static void set_bool(cJSON *o, const char *k, int v) { if (get(o, k)) cJSON_ReplaceItemInObject(o, k, cJSON_CreateBool(v)); else cJSON_AddBoolToObject(o, k, v); }
static void set_item(cJSON *o, const char *k, cJSON *v) { if (get(o, k)) cJSON_ReplaceItemInObject(o, k, v); else cJSON_AddItemToObject(o, k, v); }

/* A thing's entry in the save's map: its Map Editor entry with where it is and what state it's in now. extra: what it holds (items.c / dolls.c). */
static cJSON *thing_json(const Thing *t, int instanceId, cJSON *(*extra)(int uid, cJSON *entry))
{
    cJSON *e = t->placed ? cJSON_Duplicate(t->placed, 1) : cJSON_CreateObject();
    set_num(e, "InstanceId", instanceId);
    if (t->category == 4)
    {
        set_num(e, "ObjectId", t->itemId);
        set_num(e, "Quantity", t->quantity);
        set_num(e, "ContainerInstanceId", -1);
        set_bool(e, "StartsOpen", t->open);
        if (t->def && t->def->type == T_DOOR) set_bool(e, "IsLockedRuntime", t->locked);
        if (t->def && t->def->type == T_LIGHT) { set_bool(e, "IsLitRuntime", t->lit); set_bool(e, "StartsLit", t->lit); }
        set_bool(e, "IsSpentRuntime", t->spent);
        if (t->def && t->def->type == T_TRAP) set_bool(e, "TrapSprungRuntime", t->sprung);
        if (t->def && (t->def->type == T_WINDOW || t->def->type == T_LEVER || t->def->type == T_BEDROLL || t->def->type == T_VEHICLE)) set_bool(e, "IsOpenRuntime", t->open);
        if (t->def && t->def->type == T_PLANT) { set_num(e, "StartStage", t->stage); set_num(e, "FrameRuntime", t->stage); set_num(e, "GrowMinutesRuntime", t->grow); }
        if (t->def && t->def->type == T_LIQUID) { set_num(e, "LiquidIdRuntime", t->liquid); set_num(e, "StartsFullOfId", t->liquid); }
        if (t->def && t->def->type == T_KEYCHAIN) set_num(e, "FrameRuntime", t->fixedFrame > 0 ? t->fixedFrame - 1 : 0);
        set_num(e, "BurnLeftRuntime", t->burnLeft);
        set_num(e, "HitPointsRuntime", t->hpSet ? t->hp : -1);
    }
    else { set_num(e, "Category", t->category); set_num(e, "ItemId", t->itemId); }
    set_num(e, "X", t->x); set_num(e, "Y", t->y); set_num(e, "Z", t->z);
    set_num(e, "OffsetX", t->offX); set_num(e, "OffsetY", t->offY); set_num(e, "Facing", t->facing);
    set_bool(e, "HangsOnWall", t->hangs); set_bool(e, "StaysPut", t->staysPut); set_bool(e, "LiesUnder", t->liesUnder);
    if (t->owner) set_num(e, "BelongsToId", t->owner - 1);
    if (extra) extra(t->uid, e);
    return e;
}

/* The map now: its tiles (Change Tile), every thing where it is (picked up: gone; put down: there), every character where it stands
   (the dead lie in their bodies), and the main character's spot as the Start Position. runtime: the exact spot, facing, lift. */
void world_save(cJSON *map, cJSON *runtime, cJSON *(*extra)(int uid, cJSON *entry))
{
    /* tiles */
    int first = 1;
    cJSON *layer;
    cJSON_ArrayForEach(layer, get(map, "Layers"))
    {
        int f = first ? 1 : num(layer, "Floor", 1);
        if (!first && f <= 1 && !strcmp(str(layer, "Name"), "Overlay")) { if (overlay) set_item(layer, "TileIndices", cJSON_CreatePackedInts(overlay, mapW * mapH)); continue; } /* the overlay: its own tiles */
        first = 0;
        if (f < 1 || f > MAX_FLOORS || !floors[f]) continue;
        set_item(layer, "TileIndices", cJSON_CreatePackedInts(floors[f], mapW * mapH)); /* one block, printed as the array it is */
    }
    /* things */
    int top = 0;
    for (int i = 0; i < thingCount; i++) if (things[i].instanceId > top) top = things[i].instanceId;
    cJSON *objects = cJSON_CreateArray(), *items = cJSON_CreateArray(), *o;
    cJSON_ArrayForEach(o, get(map, "Objects")) if (num(o, "ContainerInstanceId", -1) >= 0) cJSON_AddItemToArray(objects, cJSON_Duplicate(o, 1)); /* inside a container: as it was */
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->spawned) continue;
        if (t->gone) continue;
        int id = t->instanceId > 0 ? t->instanceId : ++top;
        cJSON_AddItemToArray(t->category == 4 ? objects : items, thing_json(t, id, extra));
    }
    set_item(map, "Objects", objects);
    set_item(map, "Items", items);
    /* characters */
    cJSON *placed = cJSON_CreateArray();
    int placementId = 1;
    for (int i = 0; i < npcCount; i++)
    {
        const Actor *a = &npcs[i];
        if (a->gone) continue;
        cJSON *p = cJSON_CreateObject();
        cJSON_AddNumberToObject(p, "Id", placementId++);
        cJSON_AddNumberToObject(p, "CharacterId", a->characterId);
        cJSON_AddNumberToObject(p, "X", (int)floor(a->px / tileW)); cJSON_AddNumberToObject(p, "Y", (int)floor(a->py / tileH));
        cJSON_AddNumberToObject(p, "Floor", floor_of(a->lift < 0 ? 0 : a->lift));
        cJSON_AddNumberToObject(p, "Facing", u8View ? (a->facing + 1) & 7 : a->facing); /* Ultima 8: as the map has it (screen slots) - read back through WorldOfSlot, it faced one step round each load */
        /* exactly where it stands and how high (PlacedCharacter.PixelXRuntime..., as Windows): a loaded game puts it back there -
           not in its cell's middle (inside a wall beside it), nor dropped off an upper floor's edge */
        cJSON_AddNumberToObject(p, "PixelXRuntime", a->px); cJSON_AddNumberToObject(p, "PixelYRuntime", a->py);
        cJSON_AddNumberToObject(p, "LiftRuntime", a->lift);
        cJSON_AddItemToArray(placed, p);
    }
    set_item(map, "Characters", placed);
    /* the main character */
    set_num(map, "StartX", (int)floor(player.px / tileW)); set_num(map, "StartY", (int)floor(player.py / tileH));
    set_num(map, "StartFloor", floor_of(player.lift < 0 ? 0 : player.lift));
    cJSON_AddNumberToObject(runtime, "PlayerPixelX", player.px); cJSON_AddNumberToObject(runtime, "PlayerPixelY", player.py);
    cJSON_AddNumberToObject(runtime, "PlayerLift", player.lift); cJSON_AddNumberToObject(runtime, "PlayerFacing", player.facing);
}

/* A save's exact spot for the main character (the Start Position only knows the cell). */
void world_restore_player(cJSON *runtime)
{
    if (!cJSON_IsNumber(get(runtime, "PlayerPixelX"))) return;
    player.px = get(runtime, "PlayerPixelX")->valuedouble; player.py = get(runtime, "PlayerPixelY")->valuedouble;
    player.lift = num(runtime, "PlayerLift", player.lift); player.facing = num(runtime, "PlayerFacing", DIR_S) & 7;
    cameraX = cameraY = 0; camera_update(); /* a loaded game: a fresh window in the Windows engine, its camera from the corner */
}

cJSON *world_thing_placed(int uid) { Thing *t = thing_by_uid(uid); return t ? t->placed : NULL; }
int world_thing_count(void) { return thingCount; }
int world_thing_uid_at(int i) { return i >= 0 && i < thingCount && !things[i].gone ? things[i].uid : 0; }

const char *world_actor_name(int actor)
{
    cJSON *c;
    int id = world_actor_character(actor);
    cJSON_ArrayForEach(c, get(get(get(gameJson, "Project"), "Characters"), "Characters")) if (num(c, "Id", -2) == id) return str(c, "Name");
    return "Someone";
}

/* A new game (or a save loaded, as a new game is built from the project): everything of the last one forgotten. */
void world_reset(void)
{
    u6StepLeft = 0;
    dungeon_forget();
    for (int f = 0; f <= MAX_FLOORS; f++) { free(floors[f]); floors[f] = NULL; }
    free(walkable); free(water); free(liquid); liquid = NULL; free(underTile); water = NULL; walkable = NULL; underTile = NULL;
    puddleCount = 0; bleedingCount = 0;
    free(defs); defs = NULL; defCount = 0;
    free(things); things = NULL; thingCount = 0;
    free(bodies); bodies = NULL; bodyCount = 0; free(slabRow); slabRow = NULL;
    memset(&player, 0, sizeof player);
    free(npcs); npcs = NULL; npcCount = 0;
    nextUid = 1; thingCap = bodyCap = slabStart = slabEnd = 0;
    drawnCount = 0; seenCount = 0;
    free(walks); walks = NULL;
    memset(barks, 0, sizeof barks);
    free(seats); seats = NULL; free(heading); heading = NULL;
    memset(&pendingSit, 0, sizeof pendingSit);
    memset(thingBarks, 0, sizeof thingBarks);
    savedLookCount = 0;
    memset(effects, 0, sizeof effects);
    outlineActor = -1;
    cameraFollow = 0; cameraHeld = 0; keysHeld = 0;
    sheetCount = 0;
    gameJson = NULL;
}


/* ---------------- Characters added in play (Summon, Clone) and bodies ---------------- */

/* A character brought onto the map now: its own actor, standing at a cell of a floor. Its index (-1: couldn't). */
int world_add_actor(cJSON *character, int x, int y, int onFloor)
{
    if (!character || x < 0 || y < 0 || x >= mapW || y >= mapH) return -1;
    npcs = (Actor *)realloc(npcs, sizeof(Actor) * (size_t)(npcCount + 1));
    Actor *a = &npcs[npcCount];
    memset(a, 0, sizeof *a);
    read_actor_poses(character, get(get(gameJson, "Project"), "Poses"), a);
    a->facing = DIR_S;
    a->body = -1;
    if (bodyCount + 1 >= bodyCap) { bodyCap = bodyCap * 2 + 16; bodies = (Body *)realloc(bodies, sizeof(Body) * (size_t)bodyCap); }
    a->body = bodyCount;
    Body *b = &bodies[bodyCount++];
    memset(b, 0, sizeof *b); b->z = -100000;
    npcCount++;
    if (walks) { walks = (Walk *)realloc(walks, sizeof(Walk) * (size_t)(npcCount + 1)); memset(&walks[npcCount], 0, sizeof(Walk)); }
    if (seats)
    {
        seats = (Seat *)realloc(seats, sizeof(Seat) * (size_t)(npcCount + 2)); heading = (Seat *)realloc(heading, sizeof(Seat) * (size_t)(npcCount + 2));
        memset(&seats[npcCount], 0, sizeof(Seat) * 2); memset(&heading[npcCount], 0, sizeof(Seat) * 2);
    }
    a->gone = 1;
    world_actor_place(npcCount, x, y, onFloor);
    return npcCount;
}

/* The body a dead character lies in (0: none). */
int world_body_of(int characterId)
{
    for (int i = 0; i < thingCount; i++) if (!things[i].gone && things[i].category == 5 && things[i].itemId == -1000 - characterId) return things[i].uid;
    return 0;
}

/* ---------------- Stairs: a box a step (GameTestWindow.Mechanisms ObjectBodies) ---------------- */

static void stair_bodies(Thing *t, Body *out, int max, int *n)
{
    Body body;
    thing_box(t, &body);
    *n = 0;
    if (t->steps)
    {
        /* a designed staircase: every step its own piece, from the staircase's foot up to its top lift */
        int ax = t->x * unitsX + t->offX, ay = t->y * unitsY + t->offY;
        cJSON *step;
        cJSON_ArrayForEach(step, t->steps)
        {
            if (*n >= max) break;
            Body b = body;
            int top = num(step, "TopLift", 1);
            b.left = ax + num(step, "FootX", 0); b.top = ay + num(step, "FootY", 0);
            b.width = num(step, "SizeX", 1) > 1 ? num(step, "SizeX", 1) : 1; b.depth = num(step, "SizeY", 1) > 1 ? num(step, "SizeY", 1) : 1;
            if (flag(step, "IsLanding")) { b.z = body.z + (top - 1 > 0 ? top - 1 : 0); b.height = 1; } /* a landing: a floor slab, solid only in its top lift */
            else b.height = top > 1 ? top : 1;
            out[(*n)++] = b;
        }
        return;
    }
    if (t->def->stairsKind != 0 || body.height <= 1) return; /* a ladder, or too low: one box */
    int steps = body.height, alongY = t->def->risesToward == 0 || t->def->risesToward == 4, length = alongY ? body.depth : body.width;
    for (int i = 0; i < steps && *n < max; i++)
    {
        int from = length * i / steps, to = length * (i + 1) / steps;
        if (to <= from) continue; /* too short for its height: a step is missing */
        int start = t->def->risesToward == 0 ? body.top + body.depth - to : t->def->risesToward == 4 ? body.top + from
                  : t->def->risesToward == 6 ? body.left + body.width - to : body.left + from;
        Body b = body;
        if (alongY) { b.top = start; b.depth = to - from; } else { b.left = start; b.width = to - from; }
        b.height = i + 1;
        out[(*n)++] = b;
    }
}

/* ---------------- The state of things that work (GameTestWindow.Types) ---------------- */

int world_thing_open(int uid) { Thing *t = thing_by_uid(uid); return t && t->open; }
void world_thing_set_open(int uid, int open) { Thing *t = thing_by_uid(uid); if (t) t->open = open; }
int world_thing_lit(int uid) { Thing *t = thing_by_uid(uid); return t && t->lit; }
void world_thing_set_lit(int uid, int lit) { Thing *t = thing_by_uid(uid); if (t) t->lit = lit; }
void world_thing_set_spent(int uid, int spent) { Thing *t = thing_by_uid(uid); if (t) t->spent = spent; }
int world_thing_stage(int uid) { Thing *t = thing_by_uid(uid); return t ? t->stage : 0; }
int world_thing_stage_count(int uid) { Thing *t = thing_by_uid(uid); return t && t->def ? t->def->stageCount : 0; }
void world_thing_set_stage(int uid, int stage) { Thing *t = thing_by_uid(uid); if (t) { t->stage = stage; t->grow = 0; } }
double world_thing_grow(int uid, double minutes) { Thing *t = thing_by_uid(uid); if (!t) return 0; t->grow += minutes; return t->grow; }
void world_thing_set_grow(int uid, double minutes) { Thing *t = thing_by_uid(uid); if (t) t->grow = minutes; }
int world_thing_liquid(int uid) { Thing *t = thing_by_uid(uid); return t ? t->liquid : -1; }
void world_thing_set_liquid(int uid, int liquid) { Thing *t = thing_by_uid(uid); if (t) t->liquid = liquid; }
int world_thing_is_liquid(int uid) { Thing *t = thing_by_uid(uid); return t && t->def && t->def->type == T_LIQUID; }
void world_thing_set_frame(int uid, int frame) { Thing *t = thing_by_uid(uid); if (t) t->fixedFrame = frame >= 0 ? frame + 1 : 0; }
cJSON *world_thing_entry(int uid) { Thing *t = thing_by_uid(uid); return t ? t->placed : NULL; }
int world_thing_by_instance(int instanceId)
{
    for (int i = 0; i < thingCount; i++) if (!things[i].gone && things[i].category == 4 && things[i].instanceId == instanceId) return things[i].uid;
    return 0;
}

/* Every thing of a type on the map now (uids). */
int world_things_of_type(int type, int *out, int max)
{
    int n = 0;
    for (int i = 0; i < thingCount && n < max; i++) if (!things[i].gone && things[i].def && things[i].def->type == type) out[n++] = things[i].uid;
    return n;
}

/* A ladder's destination: there, on the floor at (or just under) its lift. */
void world_actor_place_lift(int actor, int x, int y, int lift)
{
    Actor *a = actor_of(actor);
    if (!a || x < 0 || y < 0 || x >= mapW || y >= mapH) return;
    world_actor_place(actor, x, y, floor_of(lift < 0 ? 0 : lift));
    int l, t;
    foot_at(a, a->px, a->py, &l, &t);
    const Body *here[512];
    int n = 0;
    { BODIES_OVER(i, l, t, a->sizeX, a->sizeY) { if (n >= 512) break; if (actor == 0 || i != a->body) here[n++] = &bodies[i]; } }
    a->lift = floor_below(here, n, lift + 1);
    if (a->body >= 0) bodies[a->body].z = a->lift;
    if (actor == 0) world_update(0, 0, 0); /* the camera follows by its dead zone (GameTestWindow.UpdateCamera), not centred */
}

/* The player's spot in 8-pixel units (a sextant's reading). */
void world_player_units(int *ux, int *uy) { *ux = (int)floor(player.px / UNIT); *uy = (int)floor(player.py / UNIT); }
void world_player_pixel(double *px, double *py) { *px = player.px; *py = player.py; }

/* BecomeObject: a placed object becomes another where it is, starting as that one starts (a plant at its first stage). */
void world_thing_become(int uid, int objectId)
{
    Thing *t = thing_by_uid(uid);
    const ObjectDef *d = def_of(objectId);
    if (!t || !d || t->category != 4) return;
    t->def = d; t->itemId = objectId;
    t->stage = 0; t->grow = 0; t->spent = 0; t->lookOverride = NULL; t->fixedFrame = 0;
    t->open = (d->type == T_DOOR && d->doorStartsOpen) || (d->type == T_WINDOW && d->winShutters && d->winStartsOpen) || (d->type == T_LEVER && d->leverKind != 2 && d->leverStartsOn);
    t->locked = d->type == T_DOOR && d->doorStartsLocked && !d->doorStartsOpen;
    t->lit = d->type == T_LIGHT && d->lightStartsLit;
    t->liquid = d->type == T_LIQUID ? d->liquidStart : -1;
    t->hpSet = 0;
    t->sizeX = d->sizeX > 0 ? d->sizeX : 1; t->sizeY = d->sizeY > 0 ? d->sizeY : 1;
    t->sizeZ = d->type == T_TRAP || (d->type == T_TILE && !d->solid) ? 0 : d->sizeZ;
    t->solid = d->solid; t->solidOffX = d->solidOffX; t->solidOffY = d->solidOffY;
    if (t->body >= 0) { if (t->solid) thing_box(t, &bodies[t->body]); else { bodies[t->body].width = bodies[t->body].depth = 0; bodies[t->body].z = -100000; } }
    else if (t->solid && !t->hangs && !t->staysPut) { ensure_bodies(1); t->body = bodyCount; t->bodyN = 1; thing_box(t, &bodies[bodyCount++]); }
    settle_all();
}

/* ---------------- Vehicles' needs (Barge_object: gather, step, turn, lift) ---------------- */

/* The ground cell: a tile there, walkable, water. */
void world_ground(int cx, int cy, int *tile, int *walk, int *wet)
{
    *tile = 0; *walk = 0; *wet = 0;
    if (cx < 0 || cy < 0 || cx >= mapW || cy >= mapH) return;
    *tile = floors[1] && floors[1][cy * mapW + cx] >= 0;
    *walk = walkable[cy * mapW + cx];
    *wet = water && water[cy * mapW + cx];
}

int world_units_x(void) { return unitsX; }
int world_units_y(void) { return unitsY; }
int world_thing_vehicle(int uid) { Thing *t = thing_by_uid(uid); return t && !t->gone ? t->vehicle : 0; }

/* Its box in 8px units and lifts (its footprint as placed, whether solid or not). */
void world_thing_box(int uid, int *l, int *tp, int *w, int *d, int *z, int *h)
{
    Thing *t = thing_by_uid(uid);
    Body b = { 0, 0, 0, 0, 0, 0 };
    if (t) thing_box(t, &b);
    *l = b.left; *tp = b.top; *w = b.width; *d = b.depth; *z = b.z; *h = b.height;
}

int world_thing_solid(int uid) { Thing *t = thing_by_uid(uid); return t && t->body >= 0 && bodies[t->body].width > 0; }
int world_thing_kind(int uid) { Thing *t = thing_by_uid(uid); return t && t->def ? t->def->type : -1; }

/* Every thing on the map now whose box overlaps this area (uids). */
/* The things underfoot that do something to who stands on them, or may (traps.c floor_kind): tile objects, traps, lights - looked for
   round every character every frame, so the rest are passed over before their boxes are worked out */
typedef struct FloorThing { int l, t, r, b, uid; } FloorThing;
static FloorThing *floorThings; static int floorThingCount, floorThingCap;
void world_floor_things_ready(void) /* once a frame, before the characters are gone through: where they all are, close together in memory */
{
    floorThingCount = 0;
    for (int i = 0; i < thingCount; i++)
    {
        const Thing *t = &things[i];
        if (t->gone || !t->def || (t->def->type != T_TILE && t->def->type != T_TRAP && t->def->type != T_LIGHT)) continue;
        if (t->def->type == T_TILE && t->body >= 0 && bodies[t->body].width > 0) continue; /* (world_thing_solid: only what's walked on) */
        if (floorThingCount == floorThingCap)
        {
            FloorThing *more = (FloorThing *)realloc(floorThings, sizeof(FloorThing) * (size_t)(floorThingCap ? floorThingCap * 2 : 128));
            if (!more) return;
            floorThings = more; floorThingCap = floorThingCap ? floorThingCap * 2 : 128;
        }
        Body b;
        thing_box(t, &b);
        if (t->bodyN > 1 && t->body >= 0) /* (or on its first body: the box round both, looked at closer by who asks) */
        {
            const Body *o = &bodies[t->body];
            int r = b.left + b.width > o->left + o->width ? b.left + b.width : o->left + o->width, e = b.top + b.depth > o->top + o->depth ? b.top + b.depth : o->top + o->depth;
            if (o->left < b.left) b.left = o->left;
            if (o->top < b.top) b.top = o->top;
            b.width = r - b.left; b.depth = e - b.top;
        }
        floorThings[floorThingCount++] = (FloorThing){ b.left, b.top, b.left + b.width, b.top + b.depth, t->uid };
    }
}
int world_floor_things_in(int l, int tp, int w, int d, int *out, int max)
{
    int n = 0;
    for (int i = 0; i < floorThingCount && n < max; i++)
    {
        const FloorThing *f = &floorThings[i];
        if (f->l < l + w && l < f->r && f->t < tp + d && tp < f->b) out[n++] = f->uid;
    }
    return n;
}

int world_things_in(int l, int tp, int w, int d, int *out, int max)
{
    int n = 0;
    for (int i = 0; i < thingCount && n < max; i++)
    {
        Thing *t = &things[i];
        if (t->gone) continue;
        Body b;
        thing_box(t, &b);
        if (overlaps(&b, l, tp, w, d) || (t->bodyN > 1 && t->body >= 0 && overlaps(&bodies[t->body], l, tp, w, d))) out[n++] = t->uid;
    }
    return n;
}

/* A character's footprint (8px units) and lift and height. */
void world_actor_foot(int actor, int *l, int *tp, int *w, int *d, int *lift, int *h)
{
    Actor *a = actor_of(actor);
    *l = *tp = *w = *d = *lift = *h = 0;
    if (!a || a->gone) return;
    foot_at(a, a->px, a->py, l, tp);
    *w = a->sizeX; *d = a->sizeY; *lift = a->lift; *h = a->sizeZ;
}

/* Something solid in this unit area between these lifts that isn't one of the given things or characters: its name (NULL: clear). */
const char *world_blocked(int l, int tp, int w, int d, int zFrom, int zTo, const int *uids, int nu, const int *actors, int na)
{
    static char name[96];
    for (int i = 0; i < thingCount; i++)
    {
        Thing *t = &things[i];
        if (t->gone || t->body < 0) continue;
        int mine = 0;
        for (int k = 0; k < nu && !mine; k++) mine = uids[k] == t->uid;
        if (mine) continue;
        for (int k = 0; k < (t->bodyN > 0 ? t->bodyN : 1); k++)
        {
            const Body *b = &bodies[t->body + k];
            if (b->width <= 0 || !overlaps(b, l, tp, w, d)) continue;
            if (b->z + b->height <= zFrom || b->z >= zTo) continue; /* under its floor, or over its top (a bridge) */
            snprintf(name, sizeof name, "%s", items_name(t->category, t->itemId));
            return name;
        }
    }
    for (int a = 0; a <= npcCount; a++)
    {
        int mine = 0;
        for (int k = 0; k < na && !mine; k++) mine = actors[k] == a;
        if (mine) continue;
        int al, at, aw, ad, lift, h;
        world_actor_foot(a, &al, &at, &aw, &ad, &lift, &h);
        if (!aw || al >= l + w || l >= al + aw || at >= tp + d || tp >= at + ad) continue;
        if (lift + h <= zFrom || lift >= zTo) continue;
        if (a == 0) return "you";
        snprintf(name, sizeof name, "%s", world_actor_name(a));
        return name;
    }
    return NULL;
}

static void refresh_bodies(Thing *t)
{
    if (t->body < 0) return;
    if (t->bodyN > 1)
    {
        Body steps[64];
        int n = 0;
        stair_bodies(t, steps, 64, &n);
        for (int k = 0; k < n && k < t->bodyN; k++) bodies[t->body + k] = steps[k];
        return;
    }
    if (bodies[t->body].width > 0 || t->solid) thing_box(t, &bodies[t->body]);
}

/* Moved by whole 8px units (its cell and the offset within it) and lifts. */
void world_shift_thing(int uid, int dx, int dy, int dz)
{
    Thing *t = thing_by_uid(uid);
    if (!t) return;
    int ux = t->x * unitsX + t->offX + dx, uy = t->y * unitsY + t->offY + dy;
    t->x = (int)floor(ux / (double)unitsX); t->y = (int)floor(uy / (double)unitsY);
    t->offX = ux - t->x * unitsX; t->offY = uy - t->y * unitsY;
    t->z += dz;
    t->homeFloor = floor_of(t->z < 0 ? 0 : t->z);
    refresh_bodies(t);
}

/* Turned a quarter (or more) about a point: facing on, its width and depth swapped if it has turned looks, its footprint's middle put at (cx, cy) units. */
void world_turn_thing(int uid, int quarters, double cx, double cy)
{
    Thing *t = thing_by_uid(uid);
    if (!t) return;
    if (t->def)
    {
        const ObjectDef *d = t->def;
        t->facing = (t->facing + quarters * 2) & 7;
        int turned = (d->turned[0] || d->turned[2] || d->turned[4] || d->turned[6]) && (t->facing == DIR_E || t->facing == DIR_W);
        t->sizeX = turned ? d->sizeY : d->sizeX; t->sizeY = turned ? d->sizeX : d->sizeY;
        if (t->sizeX < 1) t->sizeX = 1;
        if (t->sizeY < 1) t->sizeY = 1;
        t->solidOffX = turned ? d->solidOffY : d->solidOffX; t->solidOffY = turned ? d->solidOffX : d->solidOffY;
    }
    int left = (int)floor(cx - t->sizeX / 2.0 + 0.5), top = (int)floor(cy - t->sizeY / 2.0 + 0.5);
    int ux = left - (int)floor((unitsX - t->sizeX) / 2.0) - t->solidOffX, uy = top + t->sizeY - t->solidOffY - unitsY; /* FootprintAt the other way round */
    t->x = (int)floor(ux / (double)unitsX); t->y = (int)floor(uy / (double)unitsY);
    t->offX = ux - t->x * unitsX; t->offY = uy - t->y * unitsY;
    refresh_bodies(t);
}

/* A character moved with what it stands on (pixels and lifts): where it would get up to goes along. */
void world_shift_actor(int actor, double dx, double dy, int dz)
{
    Actor *a = actor_of(actor);
    if (!a || a->gone) return;
    if (actor > 0) world_walk_cancel(actor);
    a->px += dx; a->py += dy; a->lift += dz;
    seats_ready();
    if (seats[actor].uid) { seats[actor].fromX += dx; seats[actor].fromY += dy; seats[actor].fromLift += dz; }
    if (a->body >= 0 && !seats[actor].uid)
    {
        int l, t;
        foot_at(a, a->px, a->py, &l, &t);
        Body *b = &bodies[a->body]; b->left = l; b->top = t; b->z = a->lift;
    }
    if (actor == 0) world_update(0, 0, 0); /* the camera follows by its dead zone (GameTestWindow.UpdateCamera), not centred */
}

void world_actor_set_facing(int actor, int facing) { Actor *a = actor_of(actor); if (a) a->facing = facing & 7; }
int world_actor_facing_of(int actor) { Actor *a = actor_of(actor); return a ? a->facing : 0; }

static int index_of_actor(const Actor *a) { return a == &player ? 0 : (int)(a - npcs) + 1; }

/* Exult's is_roof for a character: anything solid over its head (inside a house). */
static int actor_under_roof(const Actor *a)
{
    int l, t;
    foot_at(a, a->px, a->py, &l, &t);
    BODIES_OVER(i, l, t, a->sizeX, a->sizeY)
        if (bodies[i].z >= a->lift + 4) return 1;
    return 0;
}

void world_set_key_check(int (*check)(int actor, int doorUid)) { holdsKey = check; }

/* Going to sleep: its own doors near it closed (if they can be) and locked (LockHouseDoorsForNight). */
void world_lock_own_doors(int actor, int cells)
{
    Actor *a = actor_of(actor);
    if (!a || !holdsKey) return;
    int ax = (int)floor(a->px / tileW), ay = (int)floor(a->py / tileH);
    for (int i = 0; i < thingCount; i++)
    {
        Thing *d = &things[i];
        if (d->gone || !d->def || d->def->type != T_DOOR || abs(d->x - ax) > cells || abs(d->y - ay) > cells || !holdsKey(actor, d->uid)) continue;
        if (d->open && !world_door_close(d->uid)) continue; /* someone in the doorway */
        if (!d->locked) { d->locked = 1; world_sound_at_thing(door_lock_sound(d), d->uid); }
    }
}

/* Whether a character is heading for a chair or bed it hasn't reached yet. */
int world_heading_to_seat(int actor) { seats_ready(); return actor >= 0 && actor <= npcCount && heading[actor].uid != 0; }

/* ---------------- Traps' state; a thing's facing; the camera ---------------- */

int world_trap_sprung(int uid) { Thing *t = thing_by_uid(uid); return t && t->sprung; }
void world_trap_set_sprung(int uid) { Thing *t = thing_by_uid(uid); if (t) t->sprung = 1; }
int world_thing_facing(int uid) { Thing *t = thing_by_uid(uid); return t ? t->facing : DIR_S; }
void world_thing_set_facing(int uid, int facing) { Thing *t = thing_by_uid(uid); if (t && facing >= 0 && facing < 8) t->facing = facing; }
void world_camera(double *x, double *y) { *x = floor(cameraX); *y = floor(cameraY); }

/* ---------------- Status outlines (Actor::paint: charmed, paralyzed, protected, cursed, poisoned) ---------------- */

static uint32_t status_colour(int characterId)
{
    if (vitals_dead(characterId) || vitals_has(characterId, 32)) return 0;
    if (vitals_has(characterId, 8)) return 0xFF78A0FCu;  /* charmed: light blue */
    if (vitals_has(characterId, 4)) return 0xFFC46CC4u;  /* paralyzed: purple */
    if (vitals_has(characterId, 64)) return 0xFFF8F8DCu; /* protected: pale white */
    if (vitals_has(characterId, 16)) return 0xFFF8F814u; /* cursed: yellow */
    if (vitals_has(characterId, 1)) return 0xFF10FC10u;  /* poisoned: green */
    return 0;
}

static void draw_status_outlines(uint32_t *pixels)
{
    if (is_u6()) return; /* Ultima 6: no outlines round characters (an Ultima 7 look) */
    for (int i = 0; i < drawnCount; i++)
    {
        const Drawn *d = &drawn[i];
        if (d->actor < 0) continue;
        if (d->actor == outlineActor && lastMs < outlineUntil) continue; /* the red hit outline instead, for its moment */
        Actor *a = actor_of(d->actor);
        uint32_t colour = a ? status_colour(a->characterId) : 0;
        if (!colour) continue;
        const Picture *p = d->picture;
        double s = fmin((double)d->w / p->width, (double)d->h / p->height);
        int dw = (int)(p->width * s + 0.5), dh = (int)(p->height * s + 0.5), ox = d->x + (d->w - dw) / 2, oy = d->y + (d->h - dh) / 2;
#define SOLID(x, y) ((x) >= 0 && (y) >= 0 && (x) < dw && (y) < dh && (p->pixels[(size_t)((y) * p->height / dh) * (size_t)p->width + (size_t)((x) * p->width / dw)] >> 24) > 127)
        for (int y = -1; y <= dh; y++)
            for (int x = -1; x <= dw; x++)
            {
                if (SOLID(x, y) || !(SOLID(x - 1, y) || SOLID(x + 1, y) || SOLID(x, y - 1) || SOLID(x, y + 1))) continue;
                int sx = ox + x, sy = oy + y;
                frame_dot(pixels, sx, sy, world_shade_colour(colour)); /* under the sky's light too */
            }
#undef SOLID
    }
}

/* ---------------- Bleeding (actors.cc reduce_health / bleed, npctime.cc Npc_bleed_timer) ---------------- */

static double puddleSweepMs;
static uint32_t bloodRng = 2718281828u;
static int blood_rnd(int n) { bloodRng ^= bloodRng << 13; bloodRng ^= bloodRng >> 17; bloodRng ^= bloodRng << 5; return n > 0 ? (int)(((uint64_t)bloodRng * (uint32_t)n) >> 32) : 0; }

static cJSON *character_json_of(int characterId)
{
    cJSON *c;
    cJSON_ArrayForEach(c, get(get(get(gameJson, "Project"), "Characters"), "Characters")) if (num(c, "Id", -2) == characterId) return c;
    return NULL;
}

static const Sprite *blood_of(int actor)
{
    Actor *a = actor_of(actor);
    if (!a) return NULL;
    cJSON *c;
    cJSON_ArrayForEach(c, get(get(get(gameJson, "Project"), "Characters"), "Characters"))
        if (num(c, "Id", -2) == a->characterId)
        {
            const char *name = str(c, "BloodSpriteName");
            const Sprite *s = name[0] ? sprite_find("Blood", name) : NULL;
            return s && s->frameCount ? s : NULL;
        }
    return NULL;
}

static void feet_unit(Actor *a, int *ux, int *uy) { *ux = (int)floor(a->px / UNIT); *uy = (int)floor((a->py + tileH / 2.0 - 1) / UNIT); }

/* Actor::bleed: the puddle on this tile grows, else a new small one. */
static void drop_puddle(const Sprite *blood, int ux, int uy, int lift, int hurts, int madeBy)
{
    int last = (blood->frameCount < 4 ? blood->frameCount : 4) - 1;
    for (int i = 0; i < puddleCount; i++)
        if (puddles[i].ux == ux && puddles[i].uy == uy && puddles[i].lift == lift && puddles[i].blood == blood)
        {
            if (puddles[i].frame < last) { puddles[i].frame++; puddles[i].mirrored = blood_rnd(2); }
            return;
        }
    int at = puddleCount;
    if (puddleCount >= PUDDLE_MAX) { at = puddleOldest; puddleOldest = (puddleOldest + 1) % PUDDLE_MAX; } /* full: the oldest goes */
    else puddleCount++;
    puddles[at] = (Puddle){ ux, uy, lift, blood_rnd(last + 1 < 2 ? last + 1 : 2), blood_rnd(2), hurts, madeBy, blood }; /* "Lets start with a smaller pool." */
}

/* Ultima 6 / Savage Empire / Martian Dreams: blood where someone died, under the body - a random frame of the Blood folder's one
   sprite (U6GameWindow.U6Blood.cs). It can be looked at, not taken or moved; gone once out of view. */
void world_death_blood(int actor)
{
    Actor *a = actor_of(actor);
    if (!is_u6() || !a) return;
    const Sprite *blood = sprite_find("Blood", "Blood");
    if (!blood || !blood->frameCount) return;
    int ux, uy;
    feet_unit(a, &ux, &uy);
    int at = puddleCount;
    if (puddleCount >= PUDDLE_MAX) { at = puddleOldest; puddleOldest = (puddleOldest + 1) % PUDDLE_MAX; }
    else puddleCount++;
    puddles[at] = (Puddle){ ux, uy, a->lift, blood_rnd(blood->frameCount), 0, 0, -1, blood, 1 };
}

/* A death's blood on this cell (Look). */
int world_death_blood_at(int cx, int cy)
{
    for (int i = 0; i < puddleCount; i++)
        if (puddles[i].death && (int)floor((puddles[i].ux * 8 + 4.0) / tileW) == cx && (int)floor((puddles[i].uy * 8 + 4.0) / tileH) == cy) return 1;
    return 0;
}

static void bleed(int actor)
{
    Actor *a = actor_of(actor);
    const Sprite *blood = blood_of(actor);
    if (!a || !blood) return;
    int ux, uy;
    feet_unit(a, &ux, &uy);
    drop_puddle(blood, ux, uy, a->lift, 0, -1);
}

/* Slime_actor::step: 1 step in 6 leaves a puddle where it stood (GameTestWindow.Joining UpdateTrails). */
static double trailCheckMs;
static void update_trails(double ms)
{
    for (int i = -1; i < npcCount; i++)
    {
        Actor *a = i < 0 ? &player : &npcs[i];
        if (a->trailHurtWait > 0) a->trailHurtWait -= ms;
    }
    if ((trailCheckMs += ms) < 100) return;
    trailCheckMs = 0;
    for (int i = 0; i < npcCount; i++)
    {
        Actor *a = &npcs[i];
        if (!a->trailKnown)
        {
            a->trailKnown = 1;
            cJSON *joining = get(character_json_of(a->characterId), "Joining");
            const char *name = joining ? str(joining, "TrailSpriteName") : "";
            const Sprite *s = name[0] ? sprite_find("Slime Trail", name) : NULL;
            a->trail = s && s->frameCount ? s : NULL;
            if (a->trail && flag(joining, "TrailHurts")) { a->trailHurts = num(joining, "TrailDamage", 1); if (a->trailHurts < 1) a->trailHurts = 1; }
        }
        if (!a->trail || a->gone || vitals_dead(a->characterId)) continue;
        int ux, uy;
        feet_unit(a, &ux, &uy);
        if (a->trailSeen)
        {
            int dx = abs(ux - a->trailUx), dy = abs(uy - a->trailUy), steps = dx > dy ? dx : dy;
            if (steps > 4) steps = 4;
            for (int s = 0; s < steps; s++)
                if (blood_rnd(6) == 0) { drop_puddle(a->trail, a->trailUx, a->trailUy, a->trailLift, a->trailHurts, a->characterId % COPY_STEP); break; }
        }
        a->trailSeen = 1; a->trailUx = ux; a->trailUy = uy; a->trailLift = a->lift;
    }
    int any = 0;
    for (int p = 0; p < puddleCount && !any; p++) any = puddles[p].hurts > 0;
    if (!any) return;
    /* Whoever stands on one that hurts, never its own kind: on stepping in, then each second. */
    for (int i = -1; i < npcCount; i++)
    {
        Actor *a = i < 0 ? &player : &npcs[i];
        if (a->gone || a->trailHurtWait > 0 || vitals_dead(a->characterId)) continue;
        double feetY = a->py + tileH / 2.0 - 1;
        for (int p = 0; p < puddleCount; p++)
        {
            Puddle *pd = &puddles[p];
            if (pd->hurts <= 0 || pd->lift != a->lift || pd->madeBy == a->characterId % COPY_STEP) continue;
            const Picture *pic = pd->frame < pd->blood->frameCount ? frame_picture(&pd->blood->frames[pd->frame]) : NULL;
            double halfW = pic && pic->width > 8 ? pic->width / 2.0 : 4, halfH = pic && pic->height > 8 ? pic->height / 2.0 : 4;
            if (fabs(a->px - (pd->ux * 8 + 4.0)) > halfW || fabs(feetY - (pd->uy * 8 + 4.0)) > halfH) continue;
            a->trailHurtWait = 1000;
            vitals_damage(a->characterId, pd->hurts, "a slime trail");
            break;
        }
    }
}

/* reduce_health: a blow of this much may start the character bleeding (rand() % 10 < damage, not with 2 puddles round it already). */
void world_maybe_bleed(int actor, int damage)
{
    if (is_u6()) return; /* Ultima 6 / Savage Empire / Martian Dreams: no bleeding from blows - only a death's blood (world_death_blood) */
    Actor *a = actor_of(actor);
    if (!a || !blood_of(actor) || vitals_dead(a->characterId)) return;
    int ux, uy, nearby = 0;
    feet_unit(a, &ux, &uy);
    for (int i = 0; i < puddleCount; i++) nearby += abs(puddles[i].ux - ux) <= 1 && abs(puddles[i].uy - uy) <= 1;
    if (blood_rnd(10) >= damage || nearby >= 2) return;
    for (int i = 0; i < bleedingCount; i++) if (bleeding[i].actor == actor) return;
    if (bleedingCount >= 32) return;
    int hp = 0;
    vitals_hp(a->characterId, &hp);
    bleeding[bleedingCount++] = (Bleeding){ actor, hp, 60000 + blood_rnd(120000), 500 + blood_rnd(500) };
    bleed(actor); /* drips at once */
}

/* Npc_bleed_timer: a drip every 0.5-1 s for 1-3 minutes - healing or dying stops it; far-off puddles are let go. */
void world_update_bleeding(double ms)
{
    update_trails(ms);
    for (int i = 0; i < bleedingCount; i++)
    {
        Bleeding *b = &bleeding[i];
        Actor *a = actor_of(b->actor);
        int hp = 0;
        if (a) vitals_hp(a->characterId, &hp);
        b->left -= ms;
        if (!a || a->gone || vitals_dead(a->characterId) || hp > b->lastHp || b->left <= 0) { bleeding[i--] = bleeding[--bleedingCount]; continue; }
        b->lastHp = hp;
        if ((b->next -= ms) > 0) continue;
        b->next = 500 + blood_rnd(500);
        bleed(b->actor);
    }
    if ((puddleSweepMs -= ms) > 0) return;
    puddleSweepMs = 2000;
    double cx = cameraX + viewX + viewW / 2.0, cy = cameraY + viewY + viewH / 2.0;
    for (int i = 0; i < puddleCount; i++) /* Ultima 6: a death's blood is gone once out of view */
        if (puddles[i].death && (fabs(puddles[i].ux * 8.0 - cx) > viewW / 2.0 + tileW || fabs(puddles[i].uy * 8.0 - cy) > viewH / 2.0 + tileH)) { puddles[i--] = puddles[--puddleCount]; puddleOldest = 0; }
    for (int i = 0; i < puddleCount; i++)
        if (fabs(puddles[i].ux * 8.0 - cx) > 2.5 * SCREEN_W || fabs(puddles[i].uy * 8.0 - cy) > 2.5 * SCREEN_H) { puddles[i--] = puddles[--puddleCount]; puddleOldest = 0; }
}

/* ---------------- Characters in each other's way (actors.cc Actor::move_aside, objs.cc swap_positions) ---------------- */

/* Puts a character straight onto a cell (Game_object::move) - its body too. */
static void put_on_cell(int actor, int x, int y)
{
    Actor *a = actor_of(actor);
    Walk *w = walk_of(actor);
    if (!a) return;
    a->px = cell_cx(x); a->py = cell_cy(y);
    int l, t;
    foot_at(a, a->px, a->py, &l, &t);
    if (a->body >= 0) bodies[a->body].z = -1000;
    a->lift = standing_lift(l, t, a->sizeX, a->sizeY, floor_of(a->lift));
    if (a->body >= 0) { Body *b = &bodies[a->body]; b->left = l; b->top = t; b->z = a->lift; }
    if (actor != 0 && w) { w->active = 0; a->walkingNow = 0; } /* thinks again from there */
}

/* Whether the character could stand on that cell now (on its floor). */
static int free_cell(int actor, int x, int y)
{
    Actor *a = actor_of(actor);
    if (x < 0 || y < 0 || x >= mapW || y >= mapH) return 0;
    int own = lift_own_body(a), lift, ok = can_stand_at(a, x, y, a->lift, &lift) && abs(lift - a->lift) <= 1;
    put_own_body(a, own);
    return ok;
}

/* Actor::move_aside: the blocker steps to a free cell at right angles to the walker's way (one side, then the other), else a free diagonal;
   with nowhere to go they swap places, if the same size. Fighting, walking, sitting, lying or down: it stays an obstacle.
   The player moves aside too, like Exult's avatar, but only while standing still and not in combat mode. */
static int move_aside(int blocker, int walker, int dx, int dy)
{
    Actor *b = actor_of(blocker), *wa = actor_of(walker);
    if (!b || !wa || b->gone || vitals_dead(b->characterId) || vitals_has(b->characterId, 2 | 4) || world_seated(blocker) || b->movement == 3) return 0; /* sitting, or stationary: an obstacle */
    if (blocker == 0 ? (keysHeld || world_walking(0) || combat_mode()) : (world_walking(blocker) || combat_busy(blocker))) return 0;
    int bx = (int)floor(b->px / tileW), by = (int)floor(b->py / tileH);
    const int ax[6] = { -dy, dy, 1, 1, -1, -1 }, ay[6] = { dx, -dx, 1, -1, 1, -1 };
    for (int i = 0; i < 6; i++)
    {
        int x = bx + ax[i], y = by + ay[i];
        if (!free_cell(blocker, x, y)) continue;
        if (blocker == 0) { put_on_cell(0, x, y); return 1; }
        Walk *w = walk_of(blocker);
        w->x[0] = bx; w->y[0] = by; w->x[1] = x; w->y[1] = y; w->ox[0] = w->oy[0] = w->ox[1] = w->oy[1] = 0; /* steps there, then carries on with what it was doing */
        w->count = 2; w->at = 0; w->active = 1; w->blocked = 0;
        return 1;
    }
    if (blocker == 0)
        for (int k = 0; k < 2; k++) /* a narrow way with no room beside (a one-wide stair): on along it, ahead of the walker - or back behind it */
        {
            int x = bx + (k ? -dx : dx), y = by + (k ? -dy : dy);
            if ((x == (int)floor(wa->px / tileW) && y == (int)floor(wa->py / tileH)) || !free_cell(0, x, y)) continue;
            put_on_cell(0, x, y);
            return 1;
        }
    if (b->sizeX != wa->sizeX || b->sizeY != wa->sizeY) return 0;
    int wx = (int)floor(wa->px / tileW), wy = (int)floor(wa->py / tileH);
    if (wx == bx && wy == by) return 0;
    put_on_cell(blocker, wx, wy);
    put_on_cell(walker, bx, by);
    if (walker != 0) { Walk *w = walk_of(walker); if (w) { w->active = 0; wa->walkingNow = 0; } } /* swapped: thinks again from its new place */
    return 1;
}

/* Actor::is_really_blocked: the character whose body takes up the walker's next footprint is asked to move aside. */
static int ask_aside(int walker, int l, int t, int dx, int dy)
{
    Actor *wa = actor_of(walker);
    if (!wa || (!dx && !dy)) return 0;
    Body next = { l, t, wa->sizeX, wa->sizeY, 0, 0 };
    for (int k = 0; k <= npcCount; k++)
    {
        Actor *o = actor_of(k);
        if (k == walker || !o || o->gone) continue;
        int ol, ot;
        foot_at(o, o->px, o->py, &ol, &ot);
        if (!overlaps(&next, ol, ot, o->sizeX, o->sizeY) || !(o->lift < wa->lift + wa->sizeZ && wa->lift < o->lift + o->sizeZ)) continue;
        return move_aside(k, walker, dx, dy);
    }
    return 0;
}

/* ---------------- What lies on a thing (GameTestWindow.Burst: ThingsOn, WeightOn) ---------------- */

static double item_weight(int category, int itemId)
{
    cJSON *list = category == 4 ? get(get(get(gameJson, "Project"), "Objects"), "Objects") : category == 5 ? containersJson : NULL, *d;
    cJSON_ArrayForEach(d, list) if (num(d, "Id", -2) == itemId) return cJSON_IsNumber(get(d, "Weight")) ? get(d, "Weight")->valuedouble : 0;
    return 0;
}

/* What rests on a placed thing, and on what rests on it (Item::getSurfaceWeight's list), without the thing itself; whoever stands on any of them. */
static void weight_above(Thing *t, unsigned char *seen, unsigned char *people, double *total)
{
    Body b; thing_box(t, &b);
    int top = b.z + b.height;
    for (int i = 0; i < thingCount; i++)
    {
        Thing *o = &things[i];
        if (o->gone || seen[i]) continue;
        Body ob; thing_box(o, &ob);
        if (ob.z != top || ob.left >= b.left + b.width || b.left >= ob.left + ob.width || ob.top >= b.top + b.depth || b.top >= ob.top + ob.depth) continue;
        seen[i] = 1;
        if (o->category == 4) *total += item_weight(4, o->itemId) * (o->quantity > 1 ? o->quantity : 1);
        else if (o->category == 5) *total += item_weight(5, o->itemId);
        weight_above(o, seen, people, total);
    }
    for (int i = 0; i <= npcCount && i < 4096; i++)
    {
        Actor *a = actor_of(i);
        if (!a || a->gone || people[i] || a->lift != top) continue;
        int l, tp; foot_at(a, a->px, a->py, &l, &tp);
        if (l >= b.left + b.width || b.left >= l + a->sizeX || tp >= b.top + b.depth || b.top >= tp + a->sizeY) continue;
        people[i] = 1;
        cJSON *ch = character_json_of(a->characterId);
        if (!ch || vitals_dead(a->characterId)) continue;
        cJSON *w = get(get(ch, "Body"), "Weight");
        *total += cJSON_IsNumber(w) ? w->valuedouble : 0;
    }
}

/* All that weighs on a placed thing: objects and containers on it, and whoever stands on it (their Body weight). */
double world_weight_on(int uid)
{
    Thing *t = thing_by_uid(uid);
    if (!t || t->gone) return 0;
    unsigned char *seen = (unsigned char *)calloc((size_t)thingCount + 1, 1), people[4097] = { 0 };
    double total = 0;
    if (!seen) return 0;
    seen[t - things] = 1;
    weight_above(t, seen, people, &total);
    free(seen);
    return total;
}

/* The character has art for this pose, facing the way it faces (WithArt). */
int world_has_pose(int actor, const char *pose) { const Actor *a = actor_of(actor); return a && pose_index(a, pose) >= 0; }

/* Item::ascend (Ultima 8's Move Platform): a placed thing one lift up or down, and everything and everyone on it goes with it.
   0: the ground - it sinks no further. */
int world_raise_platform(int uid, int dir)
{
    Thing *t = thing_by_uid(uid);
    if (!t || t->gone || t->z + dir < 0) return 0;
    unsigned char *seen = (unsigned char *)calloc((size_t)thingCount + 1, 1), people[4097] = { 0 };
    double ignore = 0;
    if (!seen) return 0;
    seen[t - things] = 1;
    weight_above(t, seen, people, &ignore);
    seen[t - things] = 1;
    for (int i = 0; i < thingCount; i++)
        if (seen[i])
        {
            Thing *o = &things[i];
            o->z += dir;
            if (o->body >= 0) for (int k = 0; k < o->bodyN; k++) bodies[o->body + k].z += dir;
        }
    for (int i = 0; i <= npcCount && i < 4096; i++)
    {
        if (!people[i]) continue;
        Actor *a = actor_of(i);
        if (!a) continue;
        a->lift += dir;
        if (i > 0 && a->body >= 0) bodies[a->body].z = a->lift;
    }
    free(seen);
    return 1;
}

/* ---------------- Ultima 8's water and lava (U8GameWindow.U8Liquids) ----------------
   At the ground over real water a character drowns - it sinks with a splash and is gone, body, belongings and all; over lava it
   burns (Fire, by its own rule). A thing that comes down in water sinks; in lava it burns away. What the map was made with in them
   stays. Splashes: the maker's sprite (else the locked group's first), scaled by size, else drops and a ring. */

typedef struct Sinking { int actor; double left; } Sinking;
static Sinking sinking[32]; static int sinkingCount;
static double lavaBurn[1024]; static unsigned char inLava[1024];
static double liquidCheckMs;
static int mapHasLiquid = -1, playerHidden;
typedef struct Splash { int used, lava; double x, y, size, left, total, since; const Sprite *sprite; double dvx[16], dvy[16], dvz[16]; int drops; } Splash;
static Splash splashes[16];

static cJSON *u8_settings_w(void) { return get(get(get(gameJson, "Project"), "Settings"), "Ultima8"); }

/* A splash (or lava's flare) there, as big as size; its sound (the big one from size 2 up). */
static void splash(double x, double y, double size, int lava)
{
    cJSON *s = u8_settings_w();
    int sound = lava ? num(s, "LavaSoundId", -1) : size >= 2 && num(s, "BigSplashSoundId", -1) >= 0 ? num(s, "BigSplashSoundId", -1) : num(s, "SplashSoundId", -1);
    if (sound >= 0) sound_play(sound);
    cJSON *link = get(s, lava ? "LavaSprite" : "SplashSprite");
    const Sprite *sp = str(link, "SpriteName")[0] ? sprite_find(str(link, "SpriteGroup"), str(link, "SpriteName")) : sprite_first_in_group(lava ? "Lava Flare" : "Water Splash");
    Splash *f = NULL;
    for (int i = 0; i < 16 && !f; i++) if (!splashes[i].used) f = &splashes[i];
    if (!f) f = &splashes[0];
    memset(f, 0, sizeof *f);
    f->used = 1; f->lava = lava; f->x = x; f->y = y; f->size = size;
    if (sp && sp->frameCount) { f->sprite = sp; f->total = sp->totalMs > 200 ? sp->totalMs : 200; }
    else
    {
        f->total = 700;
        f->drops = (int)floor(4 + 4 * size + 0.5); if (f->drops > 16) f->drops = 16;
        for (int i = 0; i < f->drops; i++)
        {
            double angle = (rand() % 6283) / 1000.0, speed = 10 + (rand() % 20) * sqrt(size);
            f->dvx[i] = cos(angle) * speed; f->dvy[i] = sin(angle) * speed * 0.5; f->dvz[i] = 40 + (rand() % 40) * sqrt(size);
        }
    }
    f->left = f->total;
}

static void draw_splashes(uint32_t *pixels)
{
    for (int i = 0; i < 16; i++)
    {
        Splash *f = &splashes[i];
        if (!f->used) continue;
        if (f->sprite)
        {
            const Picture *p = sprite_picture_at(f->sprite, (uint32_t)(f->total - f->left));
            if (!p) continue;
            int qw = (p->width + UNIT - 1) / UNIT * UNIT, qh = (p->height + UNIT - 1) / UNIT * UNIT, w = (int)(qw * f->size), h = (int)(qh * f->size), sx, sy;
            u8_box(P_CHAR, f->x - w / 2.0, f->y + h / 2.0 - tileH / 2.0 + tileH / 2.0 - h, w, h, &sx, &sy);
            screen = pixels;
            blit_box(p, sx, sy, w, h);
            continue;
        }
        double t = (f->total - f->left) / 1000.0, grow = 1 + 2 * t, fade = f->left / f->total;
        uint32_t c = f->lava ? 0xFFFF7814u : 0xFFAAD2FFu;
        double rw = 8 * f->size * grow, rh = 4 * f->size * grow, cx, cy;
        world_map_to_screen(f->x, f->y, &cx, &cy);
        if (fade > 0.3) for (int k = 0; k < 48; k++) { double a = k * 6.2832 / 48; frame_dot(pixels, (int)(cx + cos(a) * rw / 2), (int)(cy + sin(a) * rh / 2), c); }
        for (int d = 0; d < f->drops; d++)
        {
            double up = fmax(0, f->dvz[d] * t - 120 * t * t), dx, dy;
            world_map_to_screen(f->x + f->dvx[d] * t - up, f->y + f->dvy[d] * t - up, &dx, &dy);
            if (fade > 0.2) frame_fill(pixels, (int)dx, (int)dy, 2, 2, c);
        }
    }
}

/* Safe in it: dead, immortal, already sinking; the player levitating, driving, jumping, hanging, falling, seated; a flier, a sea creature, one seated. */
static int liquid_safe(int a)
{
    Actor *ac = actor_of(a);
    int id = ac ? ac->characterId : -1;
    if (!ac || id < 0 || vitals_dead(id) || vitals_immortal(id)) return 1;
    for (int i = 0; i < sinkingCount; i++) if (sinking[i].actor == a) return 1;
    if (a == 0) return player.levitateMs > 0 || vehicles_driving() || u8Jump.on || u8Hang || (u8VisLift >= 0 && u8VisLift > player.lift) || world_seated(0);
    return ac->movement == 2 /* flies */ || ac->levitateMs > 0 || ac->movement == 1 /* sea */ || world_seated(a);
}

/* StartDrowning: a splash, the Drown pose if it has one, and soon it is gone. */
static void start_drowning(int a)
{
    Actor *ac = actor_of(a);
    splash(ac->px, ac->py, 2.5, 0);
    int p = pose_index(ac, "Drown"), ms = p >= 0 ? (pose_ms(ac, p) > 400 ? pose_ms(ac, p) : 400) : 300;
    if (p >= 0) { ac->shownPose = -2; show_pose(ac, p, 0); }
    if (a == 0) { u8StunMs = ms + 100; u8_drop_arrows(); world_walk_cancel(0); }
    else { world_walk_cancel(a); schedules_wait_at_least(a, ms + 1000); }
    if (sinkingCount < 32) sinking[sinkingCount++] = (Sinking){ a, ms };
}

/* What the map starts with in water or lava stays (only what comes down in it later is lost). */
static void note_kept_in_liquid(void)
{
    mapHasLiquid = 0;
    if (!liquid) return;
    for (int i = 0; i < mapW * mapH; i++) if (liquid[i]) { mapHasLiquid = 1; break; }
    if (!mapHasLiquid) return;
    for (int i = 0; i < thingCount; i++)
    {
        Body b; thing_box(&things[i], &b);
        things[i].keptInLiquid = b.z <= 0 && liquid_under(b.left, b.top, b.width > 0 ? b.width : 1, b.depth > 0 ? b.depth : 1);
    }
}

/* Each frame: splashes, the sinking, then five times a second who's in water or lava, and the things in them. */
void world_u8_liquids(double ms)
{
    if (!u8View) return;
    for (int i = 0; i < 16; i++) if (splashes[i].used && (splashes[i].left -= ms) <= 0) splashes[i].used = 0;
    for (int i = 0; i < sinkingCount; i++)
        if ((sinking[i].left -= ms) <= 0)
        {
            int a = sinking[i].actor;
            sinking[i--] = sinking[--sinkingCount];
            Actor *ac = actor_of(a);
            if (ac && !vitals_dead(ac->characterId)) { vitals_vanish(ac->characterId); if (a == 0) playerHidden = 1; }
        }
    if (playerHidden && !vitals_dead(player.characterId)) playerHidden = 0; /* raised by an event */
    if (mapHasLiquid < 0) note_kept_in_liquid();
    if (!mapHasLiquid || (liquidCheckMs += ms) < 200) return;
    double seconds = liquidCheckMs / 1000.0;
    liquidCheckMs = 0;
    cJSON *s = u8_settings_w();
    double every = (cJSON_IsNumber(get(s, "LavaEverySeconds")) ? get(s, "LavaEverySeconds")->valuedouble : 0.5) * 1000;
    if (every < 100) every = 100;
    int lavaDamage = num(s, "LavaDamage", 10);
    for (int a = 0; a <= npcCount && a < 1024; a++)
    {
        Actor *ac = actor_of(a);
        if (!ac || ac->gone || ac->lift > 0 || liquid_safe(a)) { inLava[a] = 0; continue; }
        int l, t; foot_at(ac, ac->px, ac->py, &l, &t);
        int q = liquid_under(l, t, ac->sizeX, ac->sizeY);
        if (q == 1) { start_drowning(a); continue; }
        if (q != 2) { inLava[a] = 0; continue; }
        /* lava: it burns, as often as System Settings > Ultima 8 says, by its own rule for Fire */
        int first = !inLava[a];
        double burned = (first ? 0 : lavaBurn[a]) + seconds * 1000;
        if (first) splash(ac->px, ac->py, 2, 1);
        inLava[a] = 1;
        while (burned >= every || first)
        {
            if (!first) burned -= every;
            first = 0;
            int damage = vitals_after_response(ac->characterId, lavaDamage > 1 ? lavaDamage : 1, 1);
            if (damage > 0) { vitals_hit_type(1); vitals_damage_allowed(ac->characterId, damage, "burned in lava"); vitals_hit_type(0); }
            if (vitals_dead(ac->characterId)) break;
            int p = pose_index(ac, "Burn");
            if (p >= 0) show_pose(ac, p, ac->walkingNow);
        }
        lavaBurn[a] = burned;
    }
    /* things in them: sunk or burnt away (never what the map was made with, a wall set's piece, a flying kite, what's being dragged) */
    int gone = 0, dragged = gumps_dragged_map_thing();
    for (int i = 0; i < thingCount; i++)
    {
        Thing *th = &things[i];
        if (th->gone || th->keptInLiquid || th->wallSetPiece || th->flying || th->uid == dragged || th->z > 0) continue;
        Body b; thing_box(th, &b);
        int q = liquid_under(b.left, b.top, b.width > 0 ? b.width : 1, b.depth > 0 ? b.depth : 1);
        if (!q) continue;
        double weight = th->category == 4 ? item_weight(4, th->itemId) : th->category == 5 ? item_weight(5, th->itemId) : 1;
        double size = sqrt(fmax(1, b.width * b.depth * (b.height > 1 ? b.height : 1))) / 2.0 + weight / 40.0;
        size = size < 0.5 ? 0.5 : size > 4 ? 4 : size;
        splash((b.left + b.width / 2.0) * UNIT, (b.top + b.depth / 2.0) * UNIT, size, q == 2);
        if (th->category == 5) { Item *box = items_parked(th->uid, th->category, th->itemId, th->quantity); if (box) gumps_close_container(box); }
        world_thing_remove(th->uid);
        gone = 1;
    }
    if (gone) settle_all();
}

int world_u8_player_hidden(void) { return playerHidden; }
void world_u8_new_map(void) { mapHasLiquid = -1; sinkingCount = 0; memset(inLava, 0, sizeof inLava); for (int i = 0; i < 16; i++) splashes[i].used = 0; playerHidden = 0; }

/* GravityProcess::actorFallStoppedU8 for any character but the main one: 80 units or more (10 lifts) hurts, (height - 72) / 4;
   104 or more (13 lifts) kills; the Land pose, if it has it. */
static void character_fell(int a, int fromLift, int toLift)
{
    Actor *ac = actor_of(a);
    int height = (fromLift - toLift) * U8_UNITS_PER_LIFT, id = ac->characterId;
    if (height >= 80)
    {
        int damage = vitals_after_response(id, height < 104 ? ((height - 72) / 4 > 1 ? (height - 72) / 4 : 1) : 100000, 12);
        if (damage > 0) { vitals_hit_type(12); vitals_damage_allowed(id, damage, "a fall"); vitals_hit_type(0); }
    }
    int p = pose_index(ac, "Land");
    if (!vitals_dead(id) && !vitals_incapacitated(id) && p >= 0) { ac->shownPose = -2; show_pose(ac, p, 0); schedules_wait_at_least(a, pose_ms(ac, p)); }
}

/* Map_chunk::gravity for everyone else: what they stood on is gone, they fall onto what's left under them (not fliers, the seated,
   those climbing after the player). */
static void u8_gravity(void)
{
    for (int a = 1; a <= npcCount; a++)
    {
        Actor *ac = actor_of(a);
        if (!ac || ac->gone || vitals_dead(ac->characterId) || ac->movement == 2 || ac->levitateMs > 0 || world_seated(a) || u8_leaping(a)) continue;
        int l, t; foot_at(ac, ac->px, ac->py, &l, &t);
        static const Body *under[1024];
        int n = 0;
        { BODIES_OVER(i, l, t, ac->sizeX, ac->sizeY) { if (n >= 1024) break; if (i != ac->body) under[n++] = &bodies[i]; } }
        int ground = floor_below(under, n, ac->lift);
        if (ground >= ac->lift) continue;
        int from = ac->lift;
        world_walk_cancel(a);
        ac->lift = ground;
        if (ac->body >= 0) bodies[ac->body].z = ground;
        if (from - ground > 1) character_fell(a, from, ground);
    }
}

/* ---------------- Ultima 8: the party climbing after the player (U8GameWindow.U8Party) ----------------
   Where the player climbed a ledge, jumped up or down or dropped off one, a member left below (or above) walks to the same spot,
   waits till the player has moved off the top, and climbs (jumps, climbs down) the same way - no fall hurts them doing it. */

typedef struct Leap { double fromX, fromY, toX, toY; int fromLift, toLift; } Leap;
static Leap leaps[8]; static int leapCount;
typedef struct Leaping { int actor, leap, startLift; double startX, startY, t, duration; } Leaping;
static Leaping leapingNow[16]; static int leapingCount;
static int lastGroundOn, lastGroundLift; static double lastGroundX, lastGroundY;

/* NoteLeap: a change of level a walker can't make (2 lifts or more) - kept, the last few. */
void u8_note_leap(double fromX, double fromY, int fromLift, double toX, double toY, int toLift)
{
    if (abs(toLift - fromLift) < 2) return;
    if (leapCount == 8) { memmove(leaps, leaps + 1, sizeof leaps[0] * 7); leapCount = 7; }
    leaps[leapCount++] = (Leap){ fromX, fromY, toX, toY, fromLift, toLift };
}

/* NoteDropLanded: walked off a ledge and landed - a leap down from where it last stood. */
void u8_note_drop_landed(void) { if (lastGroundOn) u8_note_leap(lastGroundX, lastGroundY, lastGroundLift, player.px, player.py, player.lift); }

int u8_leaping(int actor) { for (int i = 0; i < leapingCount; i++) if (leapingNow[i].actor == actor) return 1; return 0; }

/* FollowByLeap: a follower of the player on another level - to the foot (or top) of where the player went, then up or down the same way. 1: seen to. */
int world_u8_follow_by_leap(int a)
{
    Actor *f = actor_of(a);
    if (!f || u8_leaping(a)) return 1;
    if (f->movement == 2 || f->levitateMs > 0) return 0;
    int at = f->lift, goal = player.lift;
    if (abs(at - goal) <= 1) return 0;
    int way = goal > at ? 1 : -1, li = -1;
    for (int i = leapCount - 1; i >= 0 && li < 0; i--) if (abs(leaps[i].fromLift - at) <= 1 && (leaps[i].toLift > leaps[i].fromLift ? 1 : -1) == way) li = i;
    if (li < 0) return 0;
    Leap *l = &leaps[li];
    int fromCellX = (int)floor(l->fromX / tileW), fromCellY = (int)floor(l->fromY / tileH);
    if (!(fabs(f->px - l->fromX) <= tileW * 0.75 && fabs(f->py - l->fromY) <= tileH * 0.75))
    {
        if (!world_walking(a)) world_walk_to(a, fromCellX, fromCellY, 0, 0);
        return 1;
    }
    /* at the foot: it waits till the player and the others are off the top, then goes */
    int toCellX = (int)floor(l->toX / tileW), toCellY = (int)floor(l->toY / tileH), px = (int)floor(player.px / tileW), py = (int)floor(player.py / tileH);
    if (imax(abs(px - toCellX), abs(py - toCellY)) <= 1) { world_walk_cancel(a); return 1; }
    for (int i = 0; i < leapingCount; i++) if (leapingNow[i].leap == li) { world_walk_cancel(a); return 1; }
    for (int k = 1; k <= npcCount; k++)
    {
        Actor *m = actor_of(k);
        if (k == a || !m || m->gone || abs(m->lift - l->toLift) > 1) continue;
        if ((int)floor(m->px / tileW) == toCellX && (int)floor(m->py / tileH) == toCellY) { world_walk_cancel(a); return 1; }
    }
    world_walk_cancel(a);
    if (leapingCount >= 16) return 1;
    int rise = l->toLift - at;
    const char *pose = rise > 0 ? (pose_index(f, "Climb") >= 0 ? "Climb" : "Jump Up") : "Jump";
    double seconds = rise > 0 ? 0.5 + rise * 0.05 : 0.45;
    int p = pose_index(f, pose);
    if (p >= 0 && pose_ms(f, p) / 1000.0 > seconds) seconds = pose_ms(f, p) / 1000.0;
    leapingNow[leapingCount++] = (Leaping){ a, li, at, f->px, f->py, 0, seconds };
    double dx = l->toX - f->px, dy = l->toY - f->py;
    world_set_pose(a, pose, fabs(dx) > fabs(dy) ? (dx > 0 ? DIR_E : DIR_W) : (dy > 0 ? DIR_S : DIR_N));
    return 1;
}

/* UpdateLeaps and TrackLastGround: each frame. */
static void u8_party_update(double seconds)
{
    if (!u8Jump.on && u8FallFrom < 0 && u8VisLift < 0) { lastGroundOn = 1; lastGroundX = player.px; lastGroundY = player.py; lastGroundLift = player.lift; }
    for (int i = 0; i < leapingCount; i++)
    {
        Leaping *g = &leapingNow[i];
        Actor *m = actor_of(g->actor);
        if (!m || m->gone || vitals_dead(m->characterId)) { leapingNow[i--] = leapingNow[--leapingCount]; continue; }
        const Leap *l = &leaps[g->leap];
        g->t = fmin(g->duration, g->t + seconds);
        double s = g->t / g->duration, arc = l->toLift > g->startLift ? 1 : 0.5;
        m->px = g->startX + (l->toX - g->startX) * s; m->py = g->startY + (l->toY - g->startY) * s;
        m->lift = (int)floor(g->startLift + (l->toLift - g->startLift) * s + arc * 4 * s * (1 - s) + 0.5);
        if (g->t >= g->duration) { m->lift = l->toLift; world_set_pose(g->actor, "Idle", -1); leapingNow[i--] = leapingNow[--leapingCount]; }
        if (m->body >= 0) { int bl, bt; foot_at(m, m->px, m->py, &bl, &bt); bodies[m->body].left = bl; bodies[m->body].top = bt; bodies[m->body].z = m->lift; }
    }
}

/* Where a character was drawn in the last frame (Ultima 8's talk floats over its head); 0: not drawn. */
int world_actor_drawn_rect(int actor, int *x, int *y, int *w, int *h) { return drawn_rect_of(actor, 0, x, y, w, h); }
/* The pose a character shows now is this one. */
int world_actor_pose_is(int actor, const char *pose) { const Actor *a = actor_of(actor); return a && a->shownPose >= 0 && !strcmp(a->poses[a->shownPose].name, pose); }

/* ---------------- Crusader in an Ultima 8 project: kneeling, rolling, side-stepping (U8GameWindow.U8Crusader) ---------------- */

static int u8Kneel;
static unsigned shotOverSeed;

int u8_kneeling(void) { return u8Kneel; }

/* Kneel: down (the Kneel pose), or up (Stand Up, then standing). */
void u8_kneel(int down)
{
    u8Kneel = down;
    if (down) { int p = pose_index(&player, "Kneel"); if (p >= 0) show_pose(&player, p, 0); else u8_rest_pose(); return; }
    int p = pose_index(&player, "Stand Up");
    if (p >= 0) { player.shownPose = -2; show_pose(&player, p, 0); combat_pose_back(0, pose_ms(&player, p)); }
    else u8_rest_pose();
}

/* The Kneel key: not in the air, seated, knocked out, or driving. */
void world_u8_toggle_kneel(void)
{
    if (u8Jump.on || world_seated(0) || vitals_incapacitated(player.characterId) || vehicles_driving()) return;
    u8_kneel(!u8Kneel);
}

int u8_player_dodging(void) { return u8Jump.on && u8Jump.dodge; }

/* A shot that would hit the player: rolling, it misses; kneeling, it flies over 1 time in 2. */
int u8_player_dodges_shot(void)
{
    if (u8_player_dodging()) return 1;
    if (!u8Kneel) return 0;
    shotOverSeed = shotOverSeed * 1103515245u + 12345u;
    return (shotOverSeed >> 16) & 1;
}

/* StartDodge: a roll (2 cells) or a side-step (1 cell) to the left or right of the way the player faces; it keeps facing that way. */
void world_u8_dodge(int roll, int left)
{
    if (!u8View || u8Jump.on || world_seated(0) || vitals_incapacitated(player.characterId) || u8_stunned() || u8Hang || vehicles_driving()) return;
    u8Kneel = 0;
    world_walk_cancel(0);
    memset(&u8Step, 0, sizeof u8Step);
    int dx, dy, l, t;
    vector_of((player.facing + (left ? 6 : 2)) & 7, &dx, &dy);
    double len = sqrt((double)(dx * dx + dy * dy)), cells = roll ? 2 : 1;
    double toX = player.px + dx / len * cells * tileW, toY = player.py + dy / len * cells * tileH, lastX = player.px, lastY = player.py;
    for (int i = 1; i <= 8; i++)
    {
        double s = i / 8.0, x = player.px + (toX - player.px) * s, y = player.py + (toY - player.py) * s;
        if (x < 0 || y < 0 || x >= mapW * tileW || y >= mapH * tileH) break;
        player_foot(x, y, &l, &t);
        if (fly_room(l, t, player.sizeX, player.sizeY, player.lift, player.sizeZ) < 0 && fly_room(l, t, player.sizeX, player.sizeY, player.lift + 1, player.sizeZ) < 0) break;
        lastX = x; lastY = y;
    }
    player_foot(lastX, lastY, &l, &t);
    int landLift = standing_lift(l, t, player.sizeX, player.sizeY, floor_of(player.lift));
    if (landLift > player.lift + 1) landLift = player.lift;
    const char *pose = roll ? (left ? "Roll Left" : "Roll Right") : (left ? "Side Step Left" : "Side Step Right");
    int p = pose_index(&player, pose);
    double seconds = p >= 0 ? fmax(0.25, pose_ms(&player, p) / 1000.0) : roll ? 0.55 : 0.3;
    memset(&u8Jump, 0, sizeof u8Jump);
    u8Jump.on = 1; u8Jump.fromX = player.px; u8Jump.fromY = player.py; u8Jump.toX = lastX; u8Jump.toY = lastY;
    u8Jump.duration = seconds; u8Jump.fromLift = player.lift; u8Jump.toLift = landLift; u8Jump.arc = 0; u8Jump.dodge = roll; u8Jump.quiet = 1;
    if (p < 0 && roll) p = pose_index(&player, "Jump");
    if (p >= 0) { player.shownPose = -2; show_pose(&player, p, 0); } else u8_rest_pose();
}

/* ---------------- Crusader's control (U8GameWindow.U8Crusader SwapControlTo): who is the player ----------------
   The player (actor 0) and the character at this actor change places: the one controlled from now on is actor 0 (no solid box of
   its own), the one left stands where it stood as a character on the map (with the box). What the player was doing stops. */
int world_u8_swap(int k)
{
    Actor *t = actor_of(k);
    if (!t || k == 0) return 0;
    world_walk_cancel(0); world_walk_cancel(k);
    int body = t->body;
    Actor keep = player;
    player = *t;
    *t = keep;
    player.body = -1; player.gone = 0; player.walkingNow = 0; player.shownPose = -1;
    t->body = body; t->gone = 0; t->walkingNow = 0;
    if (body >= 0)
    {
        int l, tp; foot_at(t, t->px, t->py, &l, &tp);
        bodies[body].left = l; bodies[body].top = tp; bodies[body].width = t->sizeX; bodies[body].depth = t->sizeY; bodies[body].z = t->lift; bodies[body].height = t->sizeZ;
    }
    memset(&u8Jump, 0, sizeof u8Jump); memset(&u8Step, 0, sizeof u8Step);
    u8FallFrom = -1; u8VisLift = -1; u8Hang = 0; u8Kneel = 0; u8WasMoving = 0;
    cameraFollow = 0;
    return 1;
}

/* WhyCannotControl's "in mid-air": a jump, hanging, falling. */
int world_u8_in_air(void) { return u8Jump.on || u8Hang || u8FallFrom >= 0; }

/* ---------------- Things that fly and bounce (GameTestWindow.Burst: Pentagram's Item::hurl, GravityProcess's bounce) ----------------
   A real thing in the air, drawn on its own, which comes down, bounces, turns back from walls and is put on the map where it stops -
   an ordinary thing from then on. Bursting on death (Character Editor > Health): its pieces are thrown out round it; the body stays. */

#define HURL_GRAVITY 520.0
#define HURL_BOUNCE_KEEPS 0.5
#define HURL_FRICTION_KEEPS 0.6
#define HURL_MOST_BOUNCES 3
typedef struct Hurled { int used, floor, bounces; Item *gift; const Sprite *look; double x, y, vx, vy, vz, height; } Hurled;
static Hurled hurled[32];

/* HurlThing: a thing into the air from a point (map pixels, at a lift), with its speeds (pixels a second). 0: nothing to draw. */
int world_hurl(Item *gift, double x, double y, int lift, double vx, double vy, double vz)
{
    const Sprite *look = gift ? world_item_look(items_category(gift), items_item_id(gift), 0, 0, 0, items_quantity(gift), -1) : NULL;
    if (!look || !look->frameCount) { if (gift) items_free(gift); return 0; }
    Hurled *h = NULL;
    for (int i = 0; i < 32 && !h; i++) if (!hurled[i].used) h = &hurled[i];
    if (!h) { items_free(gift); return 0; }
    *h = (Hurled){ 1, floor_of(lift), 0, gift, look, x, y, vx, vy, vz, lift * (double)LIFT_SHIFT };
    return 1;
}

/* LandHurled: put on the map where it stopped (its cell). */
static void land_hurled(Hurled *h)
{
    h->used = 0;
    int x = (int)floor(h->x / tileW), y = (int)floor(h->y / tileH);
    x = x < 0 ? 0 : x >= mapW ? mapW - 1 : x; y = y < 0 ? 0 : y >= mapH ? mapH - 1 : y;
    int uid = world_thing_put(items_category(h->gift), items_item_id(h->gift), items_quantity(h->gift), x, y, h->floor);
    if (uid >= 0) items_park(uid, h->gift); else items_free(h->gift);
    h->gift = NULL;
}

/* UpdateHurled: on through the air; it bounces off the ground and turns back from what is solid; stopped, it's put down there. */
void world_hurled_update(double ms)
{
    double seconds = ms / 1000.0 < 0.1 ? ms / 1000.0 : 0.1;
    for (int i = 0; i < 32; i++)
    {
        Hurled *h = &hurled[i];
        if (!h->used) continue;
        double groundPx = base_lift(h->floor) * (double)LIFT_SHIFT, nx = h->x + h->vx * seconds, ny = h->y + h->vy * seconds;
        int liftNow = (int)floor(h->height / LIFT_SHIFT + 0.5), ux = (int)floor(nx / UNIT), uy = (int)floor(ny / UNIT), blocked = nx < 0 || ny < 0 || nx >= mapW * tileW || ny >= mapH * tileH;
        for (int b = 0; b < bodyCount && !blocked; b++)
        {
            const Body *o = &bodies[b];
            int isActor = 0;
            for (int k = 0; k < npcCount && !isActor; k++) if (npcs[k].body == b) isActor = 1;
            if (!isActor && overlaps(o, ux, uy, 1, 1) && liftNow >= o->z && liftNow < o->z + o->height) blocked = 1;
        }
        if (blocked) { h->vx = -h->vx * HURL_FRICTION_KEEPS; h->vy = -h->vy * HURL_FRICTION_KEEPS; } /* a wall: back the other way */
        else { h->x = nx; h->y = ny; }
        h->vz -= HURL_GRAVITY * seconds;
        h->height += h->vz * seconds;
        if (h->height <= groundPx)
        {
            h->height = groundPx;
            h->bounces++;
            h->vz = -h->vz * HURL_BOUNCE_KEEPS;
            h->vx *= HURL_FRICTION_KEEPS; h->vy *= HURL_FRICTION_KEEPS;
            if (h->bounces >= HURL_MOST_BOUNCES || h->vz < 30) land_hurled(h);
        }
    }
}

static void draw_hurled(uint32_t *pixels)
{
    for (int i = 0; i < 32; i++)
    {
        const Hurled *h = &hurled[i];
        if (!h->used) continue;
        const Picture *p = sprite_picture_at(h->look, lastMs);
        if (p) world_draw_center(pixels, p, h->x, h->y, h->height);
    }
}

/* BurstOnDeath (Actor::dieU8's explode): its Death Pieces thrown out round where it fell. */
void world_burst_on_death(int characterId, int actor)
{
    Actor *a = actor_of(actor);
    cJSON *ch = character_json_of(characterId), *piece;
    if (!a || !ch) return;
    cJSON_ArrayForEach(piece, get(ch, "DeathPieces"))
    {
        int id = num(piece, "ObjectId", -1), count = num(piece, "Count", 1);
        if (id < 0) continue;
        for (int n = 0; n < (count > 1 ? count : 1); n++)
        {
            Item *gifts[100];
            int g = items_make_gifts(CAT_OBJECT, id, 1, gifts, 100);
            for (int k = 0; k < g; k++)
            {
                double angle = (rand() % 62832) / 10000.0, speed = 40 + rand() % 90;
                world_hurl(gifts[k], a->px, a->py, a->lift, cos(angle) * speed, sin(angle) * speed, 110 + rand() % 100);
            }
        }
    }
}

void world_hurled_reset(void) { for (int i = 0; i < 32; i++) if (hurled[i].used) { items_free(hurled[i].gift); hurled[i].used = 0; } }
