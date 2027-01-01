#include "events.h"
#include "u6.h"
#include "u8.h"
#include "save.h"
#include "magic.h"
#include "shop.h"
#include "vehicles.h"
#include "video.h"
#include "books.h"
#include "gumps.h"
#include "prompt.h"
#include "commands.h"
#include "dialog.h"
#include "world.h"
#include "items.h"
#include "script.h"
#include <ctype.h>
#include "lighting.h"
#include "schedules.h"
#include "sound.h"
#include "use.h"
#include "weather.h"
#include "conditions.h"
#include "screen.h"
#include "vitals.h"
#include "combat.h"
#include "dolls.h"
#include <math.h>
#include "../third_party/cJSON.h"
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

double sc_strtod(const char *text, char **end);

/* ---------------- What the game holds ---------------- */

typedef struct Cmd { int type, indent; cJSON *params; } Cmd;
typedef struct List { Cmd *cmds; int count; } List;

typedef struct Page { List list; cJSON *cond; int fired, met; } Page;

/* Something with event pages: a map event, or a character (its Talk commands too). */
typedef struct Owner
{
    const char *name;
    int isMapEvent, x, y, floor;
    int characterId;
    int itemCategory, itemId;   /* a container's or book's own pages (By Pickup / Drop Item) */
    Page *pages; int pageCount;
    List talk;
    int eventId;                /* a map event's Id */
    int kitBody;                /* part of an Object Kit's body (its InstanceId; 0 none): its variables are the copy's own */
    cJSON *data;                /* the character's (or item's) own data */
} Owner;

static Owner *owners; static int ownerCount;
static int is_global_variable(const char *name);
static char nextScope[24]; /* the scope the next run starts with (an Object Kit copy's event) */
static int fire_pages(Owner *o, int just, int activator, int byStepping);
static Owner *event_at(int x, int y, int floor);

typedef struct VarDef { int id, type; const char *name; } VarDef;
static VarDef *varDefs; static int varDefCount;

static cJSON *playerCharacter; /* the main player's character (its stats) */
static cJSON *statsJson, *currenciesJson, *objectsJson;

/* ---------------- The game clock (GameClock: Exult's) ---------------- */

#define TICKS_PER_MINUTE 25   /* Exult: 25 ticks a game minute */
#define STD_DELAY_MS 200      /* a tick every standard delay (x the time rate): a game minute every 5 seconds */

static int clockDay, clockHour = 6, clockMinute, clockTicks, timeRate = 1;
static int ambientPlaying = -2; /* the map's ambient sound playing (-2: nothing decided yet) */
static int ambientDawn = -1, ambientDay = -1, ambientDusk = -1, ambientNight = -1;
static double dawnHour = 5, dayHour = 7, duskHour = 19, nightHour = 21;

/* The map's ambient sound (Edit > Map Ambient Sounds): the one for this part of the day loops, giving way to the next when its hour comes. */
static int zone_ambient(int sound);
static void update_ambient(void)
{
    if (combat_silences_ambient()) { if (ambientPlaying != -3) { sound_stop_owner(OWNER_AMBIENT); ambientPlaying = -3; } return; } /* combat music in its place */
    double h = clockHour + clockMinute / 60.0;
    int sound = h >= dawnHour && h < dayHour ? ambientDawn : h >= dayHour && h < duskHour ? ambientDay : h >= duskHour && h < nightHour ? ambientDusk : ambientNight;
    sound = zone_ambient(sound); /* Zones.AmbientZoneAt: in a Cave (or a zone with a sound of its own), its ambient instead of the world's */
    if (sound == ambientPlaying) return;
    ambientPlaying = sound;
    sound_stop_owner(OWNER_AMBIENT);
    if (sound >= 0) sound_play_ex(sound, -1, 1, OWNER_AMBIENT, 1);
}
static double clockMs;

/* Returns how many hours went by (Exult re-schedules everyone on the hour). */
static int clock_advance(double ms)
{
    int hours = 0;
    clockMs += ms;
    while (clockMs >= STD_DELAY_MS)
    {
        clockMs -= STD_DELAY_MS;
        clockTicks += timeRate;
        clockMinute += clockTicks / TICKS_PER_MINUTE;
        clockTicks %= TICKS_PER_MINUTE;
        while (clockMinute >= 60) { clockMinute -= 60; if (++clockHour >= 24) { clockHour -= 24; clockDay++; } hours++; }
    }
    return hours;
}

/* Lights burn down by the game clock. */
static long burnedTo = -1;
static void burn_lights(void)
{
    long now = (long)clockDay * 1440 + clockHour * 60 + clockMinute;
    if (burnedTo < 0) burnedTo = now;
    if (now <= burnedTo) return;
    world_burn_lights((double)(now - burnedTo));
    items_burn_lights((double)(now - burnedTo));
    burnedTo = now;
}

/* Time passes at once (Set Time, resting). */
static int clock_advance_minutes(int minutes)
{
    int hours = 0;
    clockMinute += minutes > 0 ? minutes : 0;
    while (clockMinute >= 60) { clockMinute -= 60; if (++clockHour >= 24) { clockHour -= 24; clockDay++; } hours++; }
    return hours;
}

static long total_minutes(void) { return (long)clockDay * 1440 + clockHour * 60 + clockMinute; }

int events_hour(void) { return clockHour; }
int events_minute(void) { return clockMinute; }

/* Common Events (System Settings): a named list of commands, run from anywhere with Call Common Event. */
typedef struct Common { int id; const char *name; cJSON *parameters; List list; } Common;
static Common *commons; static int commonCount;

/* How many times each reply was picked (a reply's Cycle). */
typedef struct Picked { const Cmd *showText; int replyId, count; } Picked;
static Picked *picked; static int pickedCount, pickedCap;

static cJSON *get(cJSON *o, const char *k) { return o ? cJSON_GetObjectItem(o, k) : NULL; }
static int num(cJSON *o, const char *k, int fallback) { cJSON *v = get(o, k); return cJSON_IsNumber(v) ? v->valueint : fallback; }
static double dbl(cJSON *o, const char *k) { cJSON *v = get(o, k); return cJSON_IsNumber(v) ? v->valuedouble : 0; }
static int flag(cJSON *o, const char *k) { return cJSON_IsTrue(get(o, k)); }
static const char *str(cJSON *o, const char *k) { const char *s = cJSON_GetStringValue(get(o, k)); return s ? s : ""; }

/* A zone's Purpose is this word (any case, spaces round it ignored). */
static int zone_is(cJSON *zone, const char *word)
{
    const char *purpose = str(zone, "Purpose");
    while (*purpose == ' ') purpose++;
    size_t n = strlen(word);
    for (size_t i = 0; i < n; i++) if ((purpose[i] | 32) != (word[i] | 32)) return 0;
    while (purpose[n] == ' ') n++;
    return !purpose[n];
}

static int zone_covers(cJSON *zone, int x, int y, int onFloor)
{
    int zx = num(zone, "X", 0), zy = num(zone, "Y", 0);
    return num(zone, "Floor", 1) == onFloor && x >= zx && y >= zy && x < zx + num(zone, "Width", 1) && y < zy + num(zone, "Height", 1);
}

int events_zone_here(const char *purpose, int x, int y, int onFloor)
{
    cJSON *zone;
    cJSON_ArrayForEach(zone, get(get(get((cJSON *)world_json(), "Project"), "Map"), "Zones"))
        if (zone_covers(zone, x, y, onFloor) && zone_is(zone, purpose)) return 1;
    return 0;
}

/* The darkness of the Cave where the light is judged (the darkest there, 0-1; Map Editor > Zones > Darkness, 1 when not set). */
double events_eye_cave_darkness(void)
{
    int px, py, pf;
    world_eye_cell(&px, &py, &pf);
    double dark = -1;
    cJSON *zone;
    cJSON_ArrayForEach(zone, get(get(get((cJSON *)world_json(), "Project"), "Map"), "Zones"))
        if (zone_covers(zone, px, py, pf) && zone_is(zone, "Cave"))
        {
            cJSON *d = get(zone, "Darkness");
            double v = cJSON_IsNumber(d) ? d->valuedouble : 1.0;
            if (v < 0) v = 0;
            if (v > 1) v = 1;
            if (v > dark) dark = v;
        }
    return dark < 0 ? 1.0 : dark;
}

int events_player_in_cave(void)
{
    int px, py, pf;
    world_actor_cell(0, &px, &py, &pf);
    return events_zone_here("Cave", px, py, pf);
}

/* The light's Cave: where whoever the view follows is (Camera Follows), else the player. */
int events_eye_in_cave(void)
{
    int px, py, pf;
    world_eye_cell(&px, &py, &pf);
    return events_zone_here("Cave", px, py, pf);
}

/* Zones.AmbientZoneAt: the zone the main character is in with a sound of its own, or a Cave - its ambient (-1 quiet); else the world's. Zones inside zones: the smallest, with a sound of its own before a silent one. */
static int zone_ambient(int sound)
{
    int px, py, pf;
    world_actor_cell(0, &px, &py, &pf);
    cJSON *zone, *best = NULL;
    int bestSilent = 0, bestArea = 0;
    cJSON_ArrayForEach(zone, get(get(get((cJSON *)world_json(), "Project"), "Map"), "Zones"))
    {
        if (!zone_covers(zone, px, py, pf)) continue;
        int own = num(zone, "AmbientSoundId", -1) >= 0;
        if (!own && !zone_is(zone, "Cave")) continue;
        int area = num(zone, "Width", 1) * num(zone, "Height", 1), silent = !own;
        if (!best || silent < bestSilent || (silent == bestSilent && area < bestArea)) { best = zone; bestSilent = silent; bestArea = area; }
    }
    return best ? num(best, "AmbientSoundId", -1) : sound;
}
static const char *param(const Cmd *c, const char *k) { return str(c->params, k); }

/* ---------------- Variables and switches (one store by name, as the engine's) ---------------- */

static double get_var(const char *name) { return script_get_number(name); }
static void set_var(const char *name, double value) { script_set_number(name, value); }

static int parse_number(const char *s, double *out)
{
    char *end;
    while (*s == ' ') s++;
    double v = sc_strtod(s, &end);
    if (end == s) return 0;
    while (*end == ' ') end++;
    if (*end) return 0;
    *out = v;
    return 1;
}

/* bool.TryParse: "True" / "False", any case. */
static int parse_bool(const char *s, int *out)
{
    char t[8]; int n = 0;
    while (*s == ' ') s++;
    for (; *s && n < 7; s++) t[n++] = (char)(*s >= 'A' && *s <= 'Z' ? *s + 32 : *s);
    while (n && t[n - 1] == ' ') n--;
    t[n] = 0;
    if (strcmp(t, "true") == 0) { *out = 1; return 1; }
    if (strcmp(t, "false") == 0) { *out = 0; return 1; }
    *out = 0;
    return 0;
}

/* ---------------- Reading the game ---------------- */

static List read_list(cJSON *array)
{
    List l = { NULL, 0 };
    int n = cJSON_GetArraySize(array);
    if (n <= 0) return l;
    l.cmds = (Cmd *)calloc((size_t)n, sizeof(Cmd));
    cJSON *c;
    cJSON_ArrayForEach(c, array)
    {
        Cmd *cmd = &l.cmds[l.count++];
        cmd->type = num(c, "Type", -1); cmd->indent = num(c, "IndentLevel", 0); cmd->params = get(c, "Parameters");
    }
    return l;
}

static void read_pages(Owner *o, cJSON *pages)
{
    o->pageCount = cJSON_GetArraySize(pages);
    o->pages = (Page *)calloc((size_t)(o->pageCount > 0 ? o->pageCount : 1), sizeof(Page));
    int i = 0;
    cJSON *p;
    cJSON_ArrayForEach(p, pages) { o->pages[i].cond = get(p, "Conditions"); o->pages[i].list = read_list(get(p, "Commands")); i++; }
}

void events_load(void)
{
    cJSON *root = (cJSON *)world_json(), *project = get(root, "Project"), *map = get(project, "Map");
    cJSON *events = get(map, "Events"), *characters = get(get(project, "Characters"), "Characters"), *e;
    cJSON *containers = get(get(project, "Containers"), "Containers"), *books = get(get(root, "Books"), "Books");
    owners = (Owner *)calloc((size_t)(cJSON_GetArraySize(events) + cJSON_GetArraySize(characters) + cJSON_GetArraySize(containers) + cJSON_GetArraySize(books) + 1), sizeof(Owner));
    cJSON_ArrayForEach(e, events)
    {
        Owner *o = &owners[ownerCount++];
        o->name = str(e, "Name"); o->isMapEvent = 1; o->eventId = num(e, "Id", 0); o->data = e; o->kitBody = num(e, "KitBodyId", 0);
        o->x = num(e, "X", 0); o->y = num(e, "Y", 0); o->floor = num(e, "Floor", 1);
        o->characterId = -1;
        read_pages(o, get(e, "EventPages"));
        if (flag(e, "KitGone")) o->pageCount = 0; /* its Object Kit broken or lifted (a game saved since) - as if gone */
    }
    cJSON_ArrayForEach(e, characters)
    {
        Owner *o = &owners[ownerCount++];
        o->name = str(e, "Name"); o->characterId = num(e, "Id", -1); o->data = e;
        read_pages(o, get(e, "EventPages"));
        o->talk = read_list(get(e, "TalkCommands"));
        if (flag(e, "IsTestPlayer")) playerCharacter = e;
    }
    cJSON *objectList = get(get(project, "Objects"), "Objects");
    owners = (Owner *)realloc(owners, sizeof(Owner) * (size_t)(ownerCount + cJSON_GetArraySize(containers) + cJSON_GetArraySize(books) + cJSON_GetArraySize(objectList) + 1));
    cJSON_ArrayForEach(e, objectList)
    {
        if (!cJSON_GetArraySize(get(e, "EventPages"))) continue;
        Owner *o = &owners[ownerCount++];
        memset(o, 0, sizeof *o);
        o->name = str(e, "Name"); o->characterId = -1; o->data = e;
        o->itemCategory = CAT_OBJECT; o->itemId = num(e, "Id", -1);
        read_pages(o, get(e, "EventPages"));
    }
    for (int pass = 0; pass < 2; pass++)
        for (cJSON *source = pass == 0 ? containers : books; source; source = NULL)
        cJSON_ArrayForEach(e, source)
        {
            Owner *o = &owners[ownerCount++];
            memset(o, 0, sizeof *o);
            o->name = str(e, "Name"); o->characterId = -1;
            o->itemCategory = pass == 0 ? CAT_CONTAINER : CAT_BOOK; o->itemId = num(e, "Id", -1);
            read_pages(o, get(e, "EventPages"));
        }
    items_load();
    lighting_load();
    cJSON *common = get(get(project, "Settings"), "CommonEvents");
    commons = (Common *)calloc((size_t)cJSON_GetArraySize(common) + 1, sizeof(Common));
    cJSON_ArrayForEach(e, common) commons[commonCount++] = (Common){ num(e, "Id", -1), str(e, "Name"), get(e, "Parameters"), read_list(get(e, "Commands")) };
    statsJson = get(get(project, "Stats"), "Stats");
    cJSON *clock = get(get(project, "Settings"), "Clock");
    clockHour = num(clock, "StartHour", 6); if (clockHour < 0) clockHour = 0; if (clockHour > 23) clockHour = 23;
    timeRate = num(clock, "TimeRate", 1); if (timeRate < 1) timeRate = 1;
    cJSON *ambient = get(map, "Ambient"), *dn = get(get(project, "Settings"), "DayNight");
    ambientDawn = num(ambient, "DawnSoundId", -1); ambientDay = num(ambient, "DaySoundId", -1);
    ambientDusk = num(ambient, "DuskSoundId", -1); ambientNight = num(ambient, "NightSoundId", -1);
    dawnHour = num(dn, "DawnStartHour", 5); dayHour = num(dn, "DayStartHour", 7); duskHour = num(dn, "DuskStartHour", 19); nightHour = num(dn, "NightStartHour", 21);
    currenciesJson = get(get(project, "Currencies"), "Currencies");
    objectsJson = get(get(project, "Objects"), "Objects");
    cJSON *defs = get(get(project, "Variables"), "Variables");
    varDefs = (VarDef *)calloc((size_t)(cJSON_GetArraySize(defs) + 1), sizeof(VarDef));
    cJSON_ArrayForEach(e, defs) varDefs[varDefCount++] = (VarDef){ num(e, "Id", -1), num(e, "Type", 0), str(e, "Name") };
    script_scope_globals(is_global_variable);
    /* System Settings > Conversations: the replies under the main character, as Exult. */
    cJSON *conversation = get(get(project, "Settings"), "Conversation");
    dialog_set_replies_apart(flag(conversation, "RepliesUnderMainCharacter"), world_actor_face(0));
}

/* ---------------- Conditions (BookEventConditionEvaluator) ---------------- */

enum { T_ALWAYS = 0, T_HAVING = 7, T_NOT_HAVING = 8, T_ENTER = 9, T_STAY = 10, T_EXIT = 11 };
enum { CMP_EQ, CMP_NE, CMP_GT, CMP_GE, CMP_LT, CMP_LE };

static int compare_numbers(double a, double b, int op)
{
    switch (op)
    {
        case CMP_EQ: return a == b; case CMP_NE: return a != b; case CMP_GT: return a > b;
        case CMP_GE: return a >= b; case CMP_LT: return a < b; case CMP_LE: return a <= b;
    }
    return 0;
}

/* What the engine's condition context holds for a variable: "True"/"False" for a Boolean, else the number as invariant text. */
static void variable_text(int id, char *out, size_t size)
{
    for (int i = 0; i < varDefCount; i++)
        if (varDefs[i].id == id)
        {
            double v = get_var(varDefs[i].name);
            if (varDefs[i].type == 4) snprintf(out, size, "%s", v != 0 ? "True" : "False");
            else if (v == (double)(long)v && v < 1e15 && v > -1e15) snprintf(out, size, "%ld", (long)v);
            else snprintf(out, size, "%.15g", v);
            return;
        }
    snprintf(out, size, "0");
}

static int one_variable_condition(cJSON *entry)
{
    char actual[64];
    variable_text(num(entry, "VariableId", -1), actual, sizeof actual);
    const char *wanted = str(entry, "Value");
    int op = num(entry, "Comparison", 0), mode = num(entry, "Mode", 0);
    if (mode == 1) /* String: ordinal */
    {
        int c = strcmp(actual, wanted);
        return compare_numbers(c, 0, op);
    }
    if (mode == 2) /* Boolean */
    {
        int a, b;
        parse_bool(actual, &a); parse_bool(wanted, &b);
        return op == CMP_NE ? a != b : a == b;
    }
    double a = 0, b = 0;
    if (!parse_number(actual, &a)) a = 0; /* "True" doesn't read as a number: 0, as double.TryParse */
    if (!parse_number(wanted, &b)) b = 0;
    return compare_numbers(a, b, op);
}

static int variable_conditions(cJSON *entries)
{
    int n = cJSON_GetArraySize(entries);
    if (n == 0) return 1;
    int result = one_variable_condition(cJSON_GetArrayItem(entries, 0));
    for (int i = 1; i < n; i++)
    {
        int next = one_variable_condition(cJSON_GetArrayItem(entries, i));
        result = num(cJSON_GetArrayItem(entries, i - 1), "NextOperator", 0) == 0 ? result && next : result || next;
    }
    return result;
}

static int player_stat(int statId)
{
    char key[16];
    snprintf(key, sizeof key, "%d", statId);
    const char *text = str(get(playerCharacter, "StatValues"), key);
    double v;
    return text[0] && parse_number(text, &v) && v == (double)(int)v ? (int)v : 0;
}

static int one_stat(cJSON *entry)
{
    if (!flag(entry, "IsActive")) return 1;
    return compare_numbers(player_stat(num(entry, "StatId", 0)), num(entry, "Value", 0), num(entry, "Comparison", 0));
}

static int warned[256];
/* Play Animation not waited for: it plays on by itself till its time is up. */
typedef struct EffectTimer { int used, id; double ms; int minutes; long fromMinute; } EffectTimer;
#define MAX_EFFECT_TIMERS 16
static EffectTimer effectTimers[MAX_EFFECT_TIMERS];
static void unlock_door(int uid, cJSON *door, const char *record);
static uint32_t screenNow;
static const char *evaluatingName = ""; /* whose event's conditions are being looked at ("this event's page N") */
static int lastResult = 1;             /* whether the last command that can fail worked */

static void log_once(int key, const char *text)
{
    if (key < 0 || key >= 256 || warned[key]) return;
    warned[key] = 1;
    game_log(text);
}

/* trigger: the page's own trigger met (TriggerActuallyOccurred); just: what happened. */
static int sub_condition(cJSON *sub, int just)
{
    int raw;
    switch (num(sub, "Type", 0))
    {
        case 0: raw = one_variable_condition(get(sub, "InACondition")); break;
        case 1: raw = 0 == flag(sub, "EventCompletedExpectedState"); break;
        case 2: raw = one_stat(get(sub, "StatCondition")); break;
        case 3: raw = flag(get(sub, "CombineItemSlot1"), "IsSelf") && flag(get(sub, "CombineItemSlot2"), "IsSelf"); break;
        case 4: raw = 0; break;                    /* no item dropped on it */
        case 5: raw = 1; break;                    /* the distance the engine assumes: 0 <= 32 */
        case 6: raw = 1; break;                    /* Always */
        case 8: raw = just == 2; break;            /* By Use Item */
        case 11: raw = 0; break;                   /* By After Read Item: only a book's own pages are ever read */
        /* By Trade / Drop / Destroy / Pickup / Having / Not Having (EvaluateTriggerTypeSubCondition): that just happened,
           and no other thing chosen as its target (a map event isn't a book) */
        case 7: case 9: case 10: case 12: case 13: case 14:
        {
            static const int HAPPENED[15] = { [7] = 1, [9] = 3, [10] = 4, [12] = 6, [13] = 7, [14] = 8 };
            cJSON *target = get(sub, "TriggerItemReference");
            raw = (!target || cJSON_IsNull(target)) && just == HAPPENED[num(sub, "Type", 0)];
            break;
        }
        case 15: raw = conditions_test(get(sub, "Game"), evaluatingName); break;
        default: raw = 0; break;
    }
    return flag(sub, "Invert") ? !raw : raw;
}

static int complex_conditions(cJSON *groups, int just)
{
    cJSON *g;
    cJSON_ArrayForEach(g, groups)
    {
        cJSON *subs = get(g, "SubConditions");
        int n = cJSON_GetArraySize(subs);
        if (n == 0) continue;
        int result = sub_condition(cJSON_GetArrayItem(subs, 0), just);
        for (int i = 1; i < n; i++)
        {
            int next = sub_condition(cJSON_GetArrayItem(subs, i), just);
            switch (num(cJSON_GetArrayItem(subs, i - 1), "NextOperator", 0))
            {
                case 1: result = result || next; break;
                case 2: result = result ^ next; break;
                default: result = result && next; break;
            }
        }
        if (!result) return 0;
    }
    return 1;
}

static int conditions_met(cJSON *c, int just, int timesSoFar, int triggerOverride)
{
    int result = 1, trigger = num(c, "TriggerConditionBased", 0);
    if (trigger != T_ALWAYS) result &= triggerOverride >= 0 ? triggerOverride : trigger == just;
    if (flag(c, "ConditionInACondition")) result &= variable_conditions(get(c, "VariableConditions"));
    if (flag(c, "ConditionEventTriggerCompleted")) result &= 0 == flag(c, "EventCompletedExpectedState");
    if (flag(c, "ConditionStatCondition")) { cJSON *s; cJSON_ArrayForEach(s, get(c, "StatConditions")) result &= one_stat(s); }
    if (flag(c, "ConditionCombineItem")) result &= flag(get(c, "CombineItemSlot1"), "IsSelf") && flag(get(c, "CombineItemSlot2"), "IsSelf");
    if (flag(c, "ConditionDropToSelf")) result &= 0;
    if (flag(c, "ConditionDistance")) result &= 0 <= dbl(c, "DistanceValue");
    if (flag(c, "ConditionComplex")) result &= complex_conditions(get(c, "ComplexConditions"), just);
    switch (num(c, "CycleCondition", 0))
    {
        case 0: result &= timesSoFar == 0; break;
        case 1: result &= timesSoFar < num(c, "CycleSpecificTimes", 0); break;
        case 2: /* Until Condition Met: it keeps going while its Until conditions aren't all met yet */
            if (cJSON_GetArraySize(get(c, "UntilConditions")) > 0) result &= !conditions_all(get(c, "UntilConditions"), evaluatingName);
            break;
        default: break;
    }
    return result;
}

/* ---------------- Running commands ---------------- */

enum { W_NONE, W_TIMER, W_CHOICE, W_READ, W_WALK, W_ACTION, W_UNTIL, W_YIELD, W_SCREEN, W_DOLL, W_PICK, W_SNIFF };
enum { A_PICKUP = 1, A_DROP, A_SIT, A_POSE, A_OPEN_DOOR, A_PICKLOCK, A_TAKE, A_EFFECT, A_ATTACK_THING };

typedef struct Loop { const Cmd *opener; int count, total; } Loop;

/* A command list being run - the event's own, or a Common Event it called (Root: the event's own). */
typedef struct CallFrame
{
    const List *list;
    int pc;
    int returns[16][2], returnCount;
    Loop loops[16]; int loopCount;
} CallFrame;

#define MAX_CALL_DEPTH 40

typedef struct Run
{
    int used;
    const List *list;
    int pc;
    Loop loops[16]; int loopCount;
    CallFrame *callers; int depth;       /* the lists that called Common Events, innermost last */
    char owner[48];                  /* whose event it is (self switches): "event:3", "char:2", "global" */
    char scope[24];                  /* an Object Kit copy's event: "kitN" - its variables are the copy's own (script_scope) */
    int ownerUid;                    /* an object's placed copy whose event it is (Sleep On Bed "Under") */
    int selfX, selfY;                /* where that copy was last seen (Self_X, Self_Y: even just destroyed) */
    int effect;                      /* Play Animation running */
    double screenMs, screenTotal; int cameraBack; double camFromX, camFromY, camToX, camToY; int camera; /* Fade Screen / Move Camera running */
    const Cmd *untilCmd; double untilWaited, untilTimeout; /* Wait Until */
    int activator, byStepping;   /* whoever set it off (an actor; -1 = the player), and whether by walking over it */
    int returns[16][2], returnCount;
    int waiting; double timerMs;
    int walker, goalX, goalY, goalFloor, tries, best, beside; /* Walk To Location; beside: up to a thing */
    long waitFromMinute; int waitMinutes;  /* Wait in game minutes / hours: from when, how long */
    int act, stage, thing, actX, actY, category, itemId, quantity, atSpot; double stageMs; /* Pickup / Drop Item */
    int cinema;
    /* a Show Text with replies waiting: where it is, where its branches end */
    int choiceAt, afterBranches, choicePinned[DIALOG_MAX_REPLIES], choiceIds[DIALOG_MAX_REPLIES], choiceCount;
    void *doll;                      /* the paperdoll whose part's (or object's) event this is: "this paperdoll" */
    int answerToken;                 /* waiting for a paperdoll's answer (Open Paperdoll, Show Error) */
    void (*finished)(void);          /* told when it's over (events_run_commands_then) */
    /* Pets (GameTestWindow.Pets): follows the main character again after its walk / action (-1: no); Order On A Target; Sniff And Lead */
    int petFollowAfter, pet, petPicked, petOrder; GumpsPick petPick;
    const Cmd *sniffCmd; double sniffAll, sniffThink, sniffGiveUp, sniffWaitCells; int sniffWaiting, sniffKeepFollowing;
} Run;

#define MAX_RUNS 32
static Run runs[MAX_RUNS];

/* Who hears a paperdoll's answer: a run waiting for it, and / or a variable for it. */
typedef struct Answer { int used; Run *run; char variable[64]; } Answer;
static Answer answers[64];
static int executingDepth; /* a command being carried out now (an event set off from inside another) */
static void *dollContext, *lastDoll; /* the paperdoll events started now belong to; the last one (commands after a box is read) */
static int new_answer(Run *r, const char *variable)
{
    for (int i = 0; i < 64; i++)
        if (!answers[i].used) { answers[i].used = 1; answers[i].run = r; snprintf(answers[i].variable, sizeof answers[i].variable, "%s", variable); return i + 1; }
    return 0;
}
static int door_or_container(Run *r, double ms, int *ok);

/* Characters an event moved, whose event is still going: they stay where it left them (no schedule) till it's over. */
static int heldBy[256]; /* per actor: the run's number + 1, 0 = free */

static void hold(Run *r, int actor) { if (actor > 0 && actor < 256) heldBy[actor] = (int)(r - runs) + 1; }

/* ReleaseHeldBy: everyone the run held goes back to their schedule. */
static void release_held(Run *r)
{
    for (int a = 1; a < 256; a++) if (heldBy[a] == (int)(r - runs) + 1) { heldBy[a] = 0; schedules_let_go(a); }
}

int events_actor_held(int actor) { return actor > 0 && actor < 256 && heldBy[actor]; }

/* Carrying out an event's command (walking there, picking up): its schedule waits. */
int events_actor_busy(int actor)
{
    for (int i = 0; i < MAX_RUNS; i++) if (runs[i].used && (runs[i].waiting == W_WALK || runs[i].waiting == W_ACTION) && runs[i].walker == actor) return 1;
    return 0;
}

static int savingForbidden, combatForbidden, keysForbidden, controlsLocked, quitRequested;
static double quakeMs, quakeFlipMs; static int quakeDown; /* an Earthquake throwing the party (C_Earthquake) */

/* Each 0.6 s of a quake the party falls or gets up; when it's over they stand. */
static void update_quake(double ms)
{
    if (quakeMs <= 0) return;
    quakeMs -= ms;
    int over = quakeMs <= 0;
    if (!over && (quakeFlipMs -= ms) > 0) return;
    quakeFlipMs = 600;
    quakeDown = over ? 0 : !quakeDown;
    for (int a = 0; a < world_actor_count(); a++)
    {
        if (a > 0 && (!items_in_party(world_actor_character(a)) || world_actor_gone(a) || vitals_dead(world_actor_character(a)))) continue;
        if (a > 0) world_walk_cancel(a);
        world_set_pose(a, over ? "Idle" : quakeDown ? "Fall" : "Stand up", -1);
    }
}

int events_cinema(void)
{
    if (controlsLocked) return 1; /* Allow Controls > Forbidden: as in Cinema Mode */
    if (quakeMs > 0) return 1; /* an Earthquake throwing the party: no walking */
    for (int i = 0; i < MAX_RUNS; i++) if (runs[i].used && runs[i].cinema) return 1;
    return 0;
}

int events_saving_forbidden(void) { return savingForbidden; }
int events_combat_forbidden(void) { return combatForbidden; }
int events_keys_forbidden(void) { return keysForbidden; }
int events_quit_requested(void) { return quitRequested; }

static void continue_run(Run *r);

static int find_else_or_end(const List *l, int at)
{
    int indent = l->cmds[at].indent;
    for (int j = at + 1; j < l->count; j++)
        if (l->cmds[j].indent == indent && (l->cmds[j].type == C_Else || l->cmds[j].type == C_EndBranch)) return j;
    return l->count - 1;
}

static int find_end_branch(const List *l, int at)
{
    int indent = l->cmds[at].indent;
    for (int j = at + 1; j < l->count; j++)
        if (l->cmds[j].indent == indent && l->cmds[j].type == C_EndBranch) return j;
    return l->count - 1;
}

static int find_end_choices(const List *l, int showText)
{
    int indent = l->cmds[showText].indent;
    if (showText + 1 >= l->count || l->cmds[showText + 1].type != C_WhenChoice || l->cmds[showText + 1].indent != indent) return -1;
    for (int j = showText + 1; j < l->count; j++)
    {
        if (l->cmds[j].indent < indent) return -1;
        if (l->cmds[j].indent == indent && l->cmds[j].type == C_EndChoices) return j;
    }
    return -1;
}

static int find_when(const List *l, int showText, int id)
{
    int end = find_end_choices(l, showText);
    if (end < 0) return -1;
    char key[16];
    snprintf(key, sizeof key, "%d", id);
    for (int j = showText + 1; j < end; j++)
        if (l->cmds[j].indent == l->cmds[showText].indent && l->cmds[j].type == C_WhenChoice && strcmp(param(&l->cmds[j], "ChoiceId"), key) == 0) return j;
    return -1;
}

static int find_branch_end(const List *l, int when)
{
    for (int j = when + 1; j < l->count; j++)
        if (l->cmds[j].indent == l->cmds[when].indent && (l->cmds[j].type == C_WhenChoice || l->cmds[j].type == C_EndChoices)) return j;
    return l->count;
}

static int find_end_choices_from(const List *l, int from)
{
    for (int j = from + 1; j < l->count; j++)
        if (l->cmds[j].indent == l->cmds[from].indent && l->cmds[j].type == C_EndChoices) return j;
    return l->count - 1;
}

static int branch_true(const Cmd *c)
{
    if (c->type == C_ConditionalBranchSwitch)
    {
        int expected;
        parse_bool(param(c, "Value"), &expected);
        return (get_var(param(c, "SwitchName")) != 0) == expected;
    }
    if (c->type == C_AdvancedIf)
    {
        cJSON *condition = cJSON_Parse(param(c, "Condition"));
        int result = conditions_test(condition, evaluatingName);
        cJSON_Delete(condition);
        return result;
    }
    double actual = get_var(param(c, "VariableName")), target = 0;
    parse_number(param(c, "Value"), &target);
    const char *op = param(c, "Comparison");
    while (*op == ' ') op++;
    if (strncmp(op, "==", 2) == 0) return actual == target;
    if (strncmp(op, ">=", 2) == 0) return actual >= target;
    if (strncmp(op, "<=", 2) == 0) return actual <= target;
    if (strncmp(op, "!=", 2) == 0) return actual != target;
    if (op[0] == '>') return actual > target;
    if (op[0] == '<') return actual < target;
    return actual == target;
}

static Run *functionRun; /* whose event a formula is worked out for (below) */

/* "Player", "Activator" (whoever set it off; the player when nobody), or a character's id: the actor (-1 when not here). */
static int eventsActor = -1;
int events_actor(void) { return eventsActor; }
static int actor_for(const Run *r, const char *who)
{
    if (strcmp(who, "Player") == 0) return 0;
    if (strcmp(who, "SpellCaster") == 0 || strcmp(who, "SpellTarget") == 0)
    {
        /* a Common Event cast as a spell: its caster / target (Cast Spell filled the variables with their character numbers) */
        int id = (int)floor(get_var(who) + 0.5);
        return id >= 0 ? world_actor_by_character(id) : -1;
    }
    if (!who[0] || strcmp(who, "Activator") == 0) return r->activator >= 0 ? r->activator : 0;
    return world_actor_by_character(atoi(who));
}

/* A Show Text's box (BuildMessage); 0 when it isn't shown (no words and no replies, narration for a character walking past, a speaker out of sight). */
static int build_box(const Run *r, const Cmd *c, DialogBox *box, int withReplies)
{
    memset(box, 0, sizeof *box);
    box->text = param(c, "Text");
    box->title = param(c, "Title");
    if (!box->text[0] && !box->title[0] && !withReplies) return 0;
    const char *key = param(c, "SpeakerId");
    int speaker = -1, onMap = -1;
    if (!key[0]) { if (r->byStepping) return 0; }
    else if (strcmp(key, "Self") == 0) { speaker = r->activator >= 0 ? r->activator : 0; onMap = r->activator; }
    else if (strcmp(key, "Player") == 0 || atoi(key) == world_actor_character(0)) speaker = 0;
    else if (strcmp(key, "SpellCaster") == 0 || strcmp(key, "SpellTarget") == 0)
    {
        speaker = onMap = actor_for(r, key);
        if (speaker < 0) return 0;
        if (speaker == 0) onMap = -1;
    }
    else
    {
        speaker = onMap = world_actor_by_character(atoi(key));
        if (speaker < 0) { game_log("A speaker isn't on this map - their line isn't shown."); return 0; }
    }
    if (onMap > 0 && !world_actor_in_sight(onMap)) return 0; /* not in sight: their line isn't shown */
    box->face = speaker >= 0 && !u6_is_u5() ? world_actor_face(speaker) : NULL; /* Ultima 5: no portraits in talk */
    if (strchr(box->text, '{')) /* Ultima 5 and 6: {variables} and {formulas} in its words ("You find {FoundName}."); 7 and 8: {Self_X}, {Self_Y} (ScriptExpression.FillSelf) */
    {
        static char *words[8]; static int next; /* (dialog_queue copies them) */
        size_t size = strlen(box->text) + 1200;
        int k = next++ & 7;
        free(words[k]);
        if ((words[k] = (char *)malloc(size)) != NULL)
        {
            functionRun = (Run *)r; /* whose event these words are: its Self_X, Self_Y */
            u6_scene_words_into(box->text, words[k], size, !u6_on());
            box->text = words[k];
        }
    }
    box->speakerPlus1 = speaker >= 0 ? world_actor_character(speaker) + 1 : 0; /* who speaks (Ultima 6: their name and portrait in the panel) */
    const char *frame = "", *bg = param(c, "Background");
    int dim = 0;
    if (get(c->params, "Frame")) { frame = param(c, "Frame"); dim = strcmp(param(c, "Dim"), "True") == 0; }
    else if (strcmp(bg, "Dim") == 0) { frame = "None"; dim = 1; }
    else if (strcmp(bg, "Transparent") == 0) frame = "None";
    box->frame = sprite_dialog_frame(frame);
    box->dim = dim;
    const char *pos = param(c, "Position");
    box->position = strcmp(pos, "Top") == 0 ? 0 : strcmp(pos, "Middle") == 0 ? 1 : 2;
    box->faceRight = strcmp(param(c, "FaceSide"), "Right") == 0;
    box->wordsFont = magic_language_font(param(c, "LanguageId")[0] ? atoi(param(c, "LanguageId")) : -1); /* a language not understood: its font */
    return 1;
}

static Picked *picked_of(const Cmd *showText, int id)
{
    for (int i = 0; i < pickedCount; i++) if (picked[i].showText == showText && picked[i].replyId == id) return &picked[i];
    if (pickedCount == pickedCap) { pickedCap = pickedCap ? pickedCap * 2 : 32; picked = (Picked *)realloc(picked, sizeof(Picked) * (size_t)pickedCap); }
    picked[pickedCount] = (Picked){ showText, id, 0 };
    return &picked[pickedCount++];
}

static void end_run(Run *r)
{
    void (*finished)(void) = r->finished;
    r->used = 0; r->cinema = 0; free(r->callers); r->callers = NULL; r->depth = 0; release_held(r);
    r->finished = NULL;
    if (finished) finished(); /* whoever started it hears it's over (Ultima 6's title menu: its Introduction, Create New Character) */
}

/* A video the event waits on has ended (or couldn't be played): it goes on. */
static void video_done(int ok, void *context) { events_doll_answered((int)(intptr_t)context, ok); }

static Value value_of_text(const char *f);

/* Input Number / Input Text / Select Item answered: the variables set, the event waiting goes on. */
typedef struct Asking { int token, numbers; char variable[64], idVariable[64]; } Asking;
static Asking asking;

static void prompt_done(int ok, const char *text, int id, void *context)
{
    (void)context;
    if (ok && asking.variable[0])
    {
        if (asking.numbers) script_set_number(asking.variable, sc_strtod(text, NULL));
        else script_set(asking.variable, value_text(text));
    }
    if (asking.idVariable[0]) script_set_number(asking.idVariable, ok ? id : -1);
    if (!ok && asking.variable[0] && asking.idVariable[0]) script_set(asking.variable, value_text("")); /* Select Item cancelled: "" and -1 */
    events_doll_answered(asking.token, ok);
}

/* ---------------- Change Map ---------------- */

typedef struct Arrival { int on, x, y, floor; double ms; } Arrival;
static Arrival arrival;      /* a Change Map in this world, fading: where the party goes when the screen is dark */
typedef struct WorldTrip { int on, world, hasSpot, x, y, floor; double ms; } WorldTrip;
static WorldTrip worldTrip;  /* to another world: 1 fading out, 2 main goes now */

static int world_exists(int id)
{
    cJSON *w;
    cJSON_ArrayForEach(w, get(get((cJSON *)world_json(), "Project"), "Worlds")) if (num(w, "Id", -1) == id) return 1;
    return save_has_world(id); /* the starting world, left behind */
}

/* The main character there, the party beside them (Change Map in this world). */
static void arrive_at(int x, int y, int floorOf)
{
    world_actor_place(0, x, y, floorOf);
    world_camera_hold(0, 0, 0); world_camera_follow(0);
    int n = 0;
    for (int a = 1; a < world_actor_count(); a++)
    {
        if (world_actor_gone(a) || !items_in_party(world_actor_character(a)) || vitals_dead(world_actor_character(a))) continue;
        int sx = x + n % 3 - 1, sy = y + 1 + n / 3;
        if (sx < 0 || sy < 0 || sx >= world_map_w() || sy >= world_map_h()) { sx = x; sy = y; }
        world_actor_place(a, sx, sy, floorOf);
        n++;
    }
    events_player_moved();
}

void events_trip_to(int world, int hasSpot, int x, int y, int floorOf) { worldTrip = (WorldTrip){ 2, world, hasSpot, x, y, floorOf, 0 }; }
int events_world_trip(int *world, int *hasSpot, int *x, int *y, int *floorOf)
{
    if (worldTrip.on != 2) return 0;
    *world = worldTrip.world; *hasSpot = worldTrip.hasSpot; *x = worldTrip.x; *y = worldTrip.y; *floorOf = worldTrip.floor;
    memset(&worldTrip, 0, sizeof worldTrip);
    return 1;
}

/* ---------------- Formulas in commands ---------------- */

/* A command's formula box: its value (a box set to "Words": the words as typed). Errors go to Game.log; the value is then 0. */
static Value formula(const Cmd *c, const char *key)
{
    char mode[64];
    snprintf(mode, sizeof mode, "%sMode", key);
    if (strcmp(param(c, mode), "Words") == 0) return value_text(param(c, key));
    Value v;
    char error[200];
    if (!script_eval(param(c, key), &v, error, sizeof error))
    {
        char line[320];
        snprintf(line, sizeof line, "Script error in %s: %s", c->type >= 0 && c->type < C_COUNT ? COMMAND_NAMES[c->type] : "a formula", error);
        game_log(line);
        return value_number(0);
    }
    return v;
}

static double formula_number(const Cmd *c, const char *key) { return value_number_of(formula(c, key)); }
/* Ultima 6's commands read their formulas through this (u6.c): the command being run. */
static const Cmd *u6Cmd;
static double u6_formula(const char *key) { return u6Cmd ? formula_number(u6Cmd, key) : 0; }
const char *u6_formula_text(const char *key) { return u6Cmd ? value_text_of(formula(u6Cmd, key)) : ""; } /* a formula's words (Type Text's Start) */

static Value value_of_text(const char *f)
{
    Value v;
    char error[200];
    if (!script_eval(f, &v, error, sizeof error))
    {
        char line[320];
        snprintf(line, sizeof line, "Script error in Formula: %s", error);
        game_log(line);
        return value_number(0);
    }
    return v;
}

/* While / Wait Until: its formula, or a game condition (Advance IF's list, ScriptRuntime.Condition). */
static int condition_of(const Cmd *c)
{
    if (strcmp(param(c, "Mode"), "Game") == 0)
    {
        cJSON *condition = cJSON_Parse(param(c, "Condition"));
        int result = condition ? conditions_test(condition, evaluatingName) : 0;
        cJSON_Delete(condition);
        return result;
    }
    return value_truth(formula(c, "Formula"));
}

/* Sets a variable if a name was given (an optional counter left empty is skipped). */
static void set_named(const char *name, Value v)
{
    const char *t = name;
    while (*t == ' ') t++;
    if (*t) script_set(name, v);
}

static void reply_chosen(void *context, int id)
{
    Run *r = (Run *)context;
    if (!r->used || r->waiting != W_CHOICE) return;
    const List *l = r->list;
    picked_of(&l->cmds[r->choiceAt], id)->count++;
    r->waiting = W_NONE;
    int when = find_when(l, r->choiceAt, id);
    if (when < 0) { r->pc = r->afterBranches; continue_run(r); return; }
    for (int i = 0; i < r->choiceCount; i++)
        if (r->choiceIds[i] == id && r->choicePinned[i] && r->returnCount < 16)
        {
            /* Pinned: when its branch runs out, back to the same box. */
            r->returns[r->returnCount][0] = find_branch_end(l, when);
            r->returns[r->returnCount++][1] = r->choiceAt;
        }
    r->pc = when + 1;
    continue_run(r);
}

static void read_done(void *context)
{
    Run *r = (Run *)context;
    if (!r->used || r->waiting != W_READ) return;
    r->waiting = W_NONE;
    continue_run(r);
}

/* A Show Text with replies: 1 when it waits for the player's pick. */
static int ask_choice(Run *r, int at)
{
    const List *l = r->list;
    const Cmd *c = &l->cmds[at];
    int end = find_end_choices(l, at);
    r->afterBranches = end >= 0 ? end + 1 : at + 1;
    cJSON *choices = cJSON_Parse(param(c, "Choices")), *ch;
    DialogBox box;
    int n = 0;
    r->choiceCount = 0;
    const char *texts[DIALOG_MAX_REPLIES];
    cJSON_ArrayForEach(ch, choices)
    {
        if (n >= DIALOG_MAX_REPLIES) break;
        int id = num(ch, "Id", 0);
        cJSON *cond = get(ch, "Condition");
        if (cJSON_IsObject(cond))
        {
            int t = num(cond, "TriggerConditionBased", 0);
            cJSON *ref = get(cond, "TriggerItemReference");
            int has = cJSON_IsObject(ref) && num(ref, "ItemId", -1) >= 0 && items_party_has(num(ref, "Category", -1), num(ref, "ItemId", -1));
            int override = t == T_HAVING ? has : t == T_NOT_HAVING ? !has : -1;
            if (!conditions_met(cond, T_ALWAYS, picked_of(c, id)->count, override)) continue;
        }
        texts[n] = str(ch, "Text");
        r->choiceIds[n] = id;
        r->choicePinned[n] = flag(ch, "Pinned");
        n++;
    }
    r->choiceCount = n;
    if (n == 0)
    {
        /* nothing to answer: just the box */
        if (build_box(r, c, &box, 0)) dialog_queue(&box);
        cJSON_Delete(choices);
        return 0;
    }
    if (!build_box(r, c, &box, 1)) { cJSON_Delete(choices); return 0; } /* the speaker isn't in sight: no conversation */
    box.replyCount = n;
    for (int i = 0; i < n; i++) { box.replyIds[i] = r->choiceIds[i]; box.replies[i] = texts[i]; }
    box.chosen = reply_chosen;
    box.context = r;
    r->choiceAt = at;
    r->waiting = W_CHOICE;
    dialog_queue(&box); /* copies the words: the JSON can go */
    cJSON_Delete(choices);
    return 1;
}

/* "Object:61:27" / "Item:Container:6": the parts. */
static int sscanf_like(const char *thing, char *kind, char *cat, int *a1, int *a2)
{
    const char *p = strchr(thing, ':');
    if (!p) return 0;
    snprintf(kind, 16, "%.*s", (int)(p - thing), thing);
    const char *q = strchr(p + 1, ':');
    if (!q) return 0;
    snprintf(cat, 16, "%.*s", (int)(q - p - 1), p + 1);
    *a1 = atoi(p + 1); *a2 = atoi(q + 1);
    return 1;
}

static int category_of(const char *name)
{
    return strcmp(name, "Object") == 0 ? CAT_OBJECT : strcmp(name, "Container") == 0 ? CAT_CONTAINER : strcmp(name, "Book") == 0 ? CAT_BOOK : -1;
}

/* ---- GameTestWindow.Toughness's helpers ---- */
static cJSON *character_data(int characterId);

/* DamageType by its name (Normal 0 ...). */
static int damage_type_of(const char *name)
{
    static const char *T[] = { "Normal", "Fire", "Magic", "Lightning", "Ethereal", "Sonic", "Freezing", "Blade", "Blunt", "Undead", "Slayer", "Pierce", "Falling" };
    for (int i = 0; i < 13; i++) if (!strcmp(T[i], name)) return i;
    return 0;
}

/* A character's own rule for a damage type that isn't Normal (Character Editor > Health). */
static int has_damage_rule(int characterId, int type)
{
    cJSON *rr;
    cJSON_ArrayForEach(rr, get(character_data(characterId), "DamageResponses")) if (num(rr, "Type", 0) == type && num(rr, "Response", 0) != 0) return 1;
    return 0;
}

/* A character's Exp stat (what killing it is worth). */
static int exp_of(int characterId)
{
    cJSON *s, *values = get(character_data(characterId), "StatValues");
    cJSON_ArrayForEach(s, statsJson)
        if (num(s, "Kind", 0) == 9) { char key[16]; snprintf(key, sizeof key, "%d", num(s, "Id", -1)); const char *v = cJSON_GetStringValue(get(values, key)); return v ? atoi(v) : 0; }
    return 0;
}

/* Changeling: looks like something else and waits, until an enemy comes near or it is hurt. */
typedef struct Changeling { int actor, hpAtStart; double cells; int attacks; } Changeling;
static Changeling changelings[16]; static int changelingCount;

static void update_changelings(void)
{
    for (int i = 0; i < changelingCount; )
    {
        Changeling *ch = &changelings[i];
        int id = world_actor_character(ch->actor), hp = 0, foe = -1;
        if (world_actor_gone(ch->actor) || vitals_dead(id)) { changelings[i] = changelings[--changelingCount]; continue; }
        vitals_hp(id, &hp);
        double best = 1e18, x, y, ox, oy;
        world_actor_pixel(ch->actor, &x, &y);
        int f0, cx0, cy0; world_actor_cell(ch->actor, &cx0, &cy0, &f0);
        for (int a = 0; a < world_actor_count(); a++)
        {
            int oid = world_actor_character(a), ox_, oy_, f;
            if (a == ch->actor || oid < 0 || world_actor_gone(a) || vitals_dead(oid) || !combat_enemies(a, ch->actor)) continue;
            world_actor_cell(a, &ox_, &oy_, &f);
            if (f != f0) continue;
            world_actor_pixel(a, &ox, &oy);
            double apart = fmax(fabs(ox - x) / world_tile_w(), fabs(oy - y) / world_tile_h());
            if (apart <= ch->cells && apart < best) { best = apart; foe = a; }
        }
        if (foe < 0 && hp >= ch->hpAtStart) { i++; continue; } /* still waiting */
        world_change_look(ch->actor, -1); /* itself again */
        world_set_pose(ch->actor, "Idle", -1);
        if (ch->attacks) combat_start(ch->actor, foe >= 0 ? foe : 0);
        changelings[i] = changelings[--changelingCount];
    }
}

static int things_in_area(int cx, int cy, int cf, int cells, int category, int itemId, int onlyLit, int *uids, int *counts, int max);

/* For the conditions (conditions.c): how many placed things of a kind (itemId below 0: any) round someone; an enemy near them. */
int events_objects_around(int characterId, int cells, int category, int itemId, int onlyLit)
{
    int a = world_actor_by_character(characterId), x, y, f;
    if (a < 0) return 0;
    world_actor_cell(a, &x, &y, &f);
    static int uids[512], counts[512];
    int n = things_in_area(x, y, f, cells < 0 ? 0 : cells, category, itemId, onlyLit, uids, counts, 512), total = 0;
    for (int i = 0; i < n; i++) total += counts[i];
    return total;
}

int events_enemy_near(int characterId, double cells)
{
    int me = world_actor_by_character(characterId), mf, mx, my;
    if (me < 0) return 0;
    world_actor_cell(me, &mx, &my, &mf);
    double x, y, ox, oy;
    world_actor_pixel(me, &x, &y);
    for (int a = 0; a < world_actor_count(); a++)
    {
        int id = world_actor_character(a), ax, ay, f;
        if (a == me || id < 0 || world_actor_gone(a) || vitals_dead(id) || !combat_enemies(a, me)) continue;
        world_actor_cell(a, &ax, &ay, &f);
        if (f != mf) continue;
        world_actor_pixel(a, &ox, &oy);
        if (fmax(fabs(ox - x) / world_tile_w(), fabs(oy - y) / world_tile_h()) <= cells) return 1;
    }
    return 0;
}

/* The middle of an area command: a spot, this object, or Who. */
static int area_centre(const Run *r, const Cmd *c, int *x, int *y, int *f)
{
    const char *around = param(c, "Around");
    if (!strcmp(around, "A spot (below)"))
    {
        if (!param(c, "X")[0] || !param(c, "Y")[0]) return 0;
        *x = atoi(param(c, "X")); *y = atoi(param(c, "Y")); *f = param(c, "Floor")[0] ? atoi(param(c, "Floor")) : 1;
        return 1;
    }
    if (!strcmp(around, "This object"))
    {
        if (r->ownerUid <= 0) return 0;
        int ox, oy, z; world_thing_spot(r->ownerUid, x, y, &ox, &oy, &z);
        *f = world_floor_of_lift(z);
        return 1;
    }
    int who = actor_for(r, param(c, "Who"));
    if (who < 0) return 0;
    world_actor_cell(who, x, y, f);
    return 1;
}

/* Placed things within so many cells on the floor: of one kind (itemId below 0: any), lit ones only if asked; each with its count. */
static int things_in_area(int cx, int cy, int cf, int cells, int category, int itemId, int onlyLit, int *uids, int *counts, int max)
{
    int n = 0, total = world_thing_count();
    for (int i = 0; i < total && n < max; i++)
    {
        int uid = world_thing_uid_at(i);
        if (!uid || !world_thing_there(uid)) continue;
        int cat, id, q, x, y, inst, ox, oy, z;
        world_thing_info(uid, &cat, &id, &q, &x, &y, &inst);
        if (abs(x - cx) > cells || abs(y - cy) > cells) continue;
        world_thing_spot(uid, &x, &y, &ox, &oy, &z);
        if (world_floor_of_lift(z) != cf) continue;
        if (itemId >= 0 && (cat != category || id != itemId)) continue;
        if (onlyLit && (cat != CAT_OBJECT || !world_light_lit(uid))) continue; /* only objects burn */
        uids[n] = uid; counts[n] = cat == CAT_OBJECT && q > 1 ? q : 1; n++;
    }
    return n;
}

static void start_walk(Run *r, int actor, int x, int y, int beside)
{
    r->walker = actor; r->goalX = x; r->goalY = y; r->goalFloor = 0; r->beside = beside;
    r->tries = 0; r->best = 1 << 30; r->timerMs = 0;
    r->stage = 0;
}

static void cancel_actions_of(Run *self, int actor);
static void pet_target_chosen(void *context, const GumpsPick *pick);
static int scent_at(Run *r, const Cmd *c, int sniffer, int *gx, int *gy);

/* BeginScriptAction: whatever they were doing for an earlier command is cancelled. */
static void begin_action(Run *r, int actor, int kind)
{
    cancel_actions_of(r, actor);
    r->act = kind; r->walker = actor; r->stage = 0; r->stageMs = -1;
    r->waiting = W_ACTION;
}

/* ---------------- Magic weapons and armor (Engine/MagicItems.cs, GameTestWindow.MagicItems.cs) ---------------- */

static double magicCheckMs;
static const char *SLOT_NAME[15] = { "Head", "Neck", "Body", "Arms", "Gloves", "Belt", "Back", "Legs", "Feet", "RightHand", "LeftHand", "Ring1", "Ring2", "Backpack", "Pouch" };
static cJSON *stat_by_id(int id);
static int stat_int(int characterId, cJSON *stat);
static void set_stat_int(int characterId, cJSON *stat, int value, const char *cause);
static cJSON *project_json(void);

/* A common event run with this character as the one who set it off (On Equip / On Unequip). */
static void run_common_on(int commonId, int characterId)
{
    cJSON *common;
    cJSON_ArrayForEach(common, get(get(project_json(), "Settings"), "CommonEvents"))
        if (num(common, "Id", -2) == commonId) { int a = world_actor_by_character(characterId); events_run_commands(get(common, "Commands"), a > 0 ? a : -1); return; }
}

static cJSON *own_array(cJSON *data, const char *key)
{
    cJSON *a = get(data, key);
    if (cJSON_IsArray(a)) return a;
    if (a) cJSON_DeleteItemFromObject(data, key);
    return cJSON_AddArrayToObject(data, key);
}

/* MagicItems.Reconcile: worn-item stat bonuses made / taken back exactly, On Equip / On Unequip run - kept on the character (saved with it). */
static void magic_reconcile(int characterId)
{
    cJSON *data = character_data(characterId);
    if (!data) return;
    Item *worn[64];
    int n = items_worn(characterId, worn, 64);
    static int wi[256], ws[256], wa[256];
    int wc = 0;
    for (int i = 0; i < n; i++)
    {
        int kinds[48], stats[48], amounts[48], b = items_bonuses(worn[i], kinds, stats, amounts, 48), inst = items_instance_id(worn[i]);
        for (int j = 0; j < b; j++)
        {
            if (kinds[j] != MB_STAT || stats[j] < 0) continue;
            int k;
            for (k = 0; k < wc; k++) if (wi[k] == inst && ws[k] == stats[j]) break;
            if (k == wc) { if (wc >= 256) continue; wi[wc] = inst; ws[wc] = stats[j]; wa[wc++] = 0; }
            wa[k] += amounts[j];
        }
    }
    cJSON *applied = get(data, "MagicAppliedRuntime");
    int count = cJSON_IsArray(applied) ? cJSON_GetArraySize(applied) : 0;
    for (int i = count - 1; i >= 0; i--) /* taken back: what came off, or changed */
    {
        cJSON *a = cJSON_GetArrayItem(applied, i);
        int inst = num(a, "InstanceId", -1), st = num(a, "StatId", -1), amount = num(a, "Amount", 0), wanted = num(a, "Wanted", 0), keep = 0;
        for (int k = 0; k < wc && !keep; k++) keep = wi[k] == inst && ws[k] == st && wa[k] == wanted;
        if (keep) continue;
        cJSON *stat = stat_by_id(st);
        if (amount && stat && num(stat, "Type", 0) == 0) set_stat_int(characterId, stat, stat_int(characterId, stat) - amount, "a cursed item");
        cJSON_DeleteItemFromArray(applied, i);
    }
    for (int k = 0; k < wc; k++) /* made: what went on */
    {
        if (!wa[k]) continue;
        int there = 0;
        cJSON *a;
        cJSON_ArrayForEach(a, applied) if (num(a, "InstanceId", -1) == wi[k] && num(a, "StatId", -1) == ws[k]) there = 1;
        cJSON *stat = stat_by_id(ws[k]);
        if (there || !stat || num(stat, "Type", 0) != 0) continue;
        int before = stat_int(characterId, stat);
        set_stat_int(characterId, stat, before + wa[k], "a cursed item");
        applied = own_array(data, "MagicAppliedRuntime");
        cJSON *rec = cJSON_CreateObject();
        cJSON_AddNumberToObject(rec, "InstanceId", wi[k]); cJSON_AddNumberToObject(rec, "StatId", ws[k]);
        cJSON_AddNumberToObject(rec, "Amount", stat_int(characterId, stat) - before); cJSON_AddNumberToObject(rec, "Wanted", wa[k]);
        cJSON_AddItemToArray(applied, rec);
    }
    if (cJSON_IsArray(applied) && cJSON_GetArraySize(applied) == 0) cJSON_DeleteItemFromObject(data, "MagicAppliedRuntime");

    /* On Equip / On Unequip */
    cJSON *seen = get(data, "MagicWornRuntime");
    count = cJSON_IsArray(seen) ? cJSON_GetArraySize(seen) : 0;
    for (int i = count - 1; i >= 0; i--)
    {
        cJSON *s = cJSON_GetArrayItem(seen, i);
        int inst = num(s, "InstanceId", -1), obj = num(s, "ObjectId", -1), still = 0;
        for (int w = 0; w < n && !still; w++) still = items_instance_id(worn[w]) == inst;
        if (still) continue;
        cJSON_DeleteItemFromArray(seen, i);
        int ev = items_magic_event(obj, 1);
        if (ev >= 0) run_common_on(ev, characterId);
    }
    for (int w = 0; w < n; w++)
    {
        int inst = items_instance_id(worn[w]), obj = items_item_id(worn[w]), on = items_magic_event(obj, 0), off = items_magic_event(obj, 1), known = 0;
        if (on < 0 && off < 0) continue;
        seen = get(data, "MagicWornRuntime");
        count = cJSON_IsArray(seen) ? cJSON_GetArraySize(seen) : 0;
        for (int i = count - 1; i >= 0; i--)
        {
            cJSON *s = cJSON_GetArrayItem(seen, i);
            if (num(s, "InstanceId", -1) != inst) continue;
            if (num(s, "ObjectId", -1) == obj) known = 1; else cJSON_DeleteItemFromArray(seen, i);
        }
        if (known) continue;
        seen = own_array(data, "MagicWornRuntime");
        cJSON *rec = cJSON_CreateObject();
        cJSON_AddNumberToObject(rec, "InstanceId", inst); cJSON_AddNumberToObject(rec, "ObjectId", obj);
        cJSON_AddItemToArray(seen, rec);
        if (on >= 0) run_common_on(on, characterId);
    }
    seen = get(data, "MagicWornRuntime");
    if (cJSON_IsArray(seen) && cJSON_GetArraySize(seen) == 0) cJSON_DeleteItemFromObject(data, "MagicWornRuntime");
}

/* The items a magic command works on: of an item kind, in a slot, or everything worn or held. */
static int magic_targets(const Cmd *c, int characterId, Item **out, int max)
{
    Item *worn[64];
    int n = items_worn(characterId, worn, 64), m = 0;
    const char *which = param(c, "Which");
    if (!strncmp(which, "Everything", 10)) { for (int i = 0; i < n && m < max; i++) out[m++] = worn[i]; return m; }
    if (!strncmp(which, "What is in the slot", 19))
    {
        for (int s = 0; s < 15; s++)
            if (!strcmp(param(c, "Slot"), SLOT_NAME[s])) { Item *it = items_in_slot(characterId, s); if (it && items_category(it) == CAT_OBJECT && m < max) out[m++] = it; }
        return m;
    }
    int category = category_of(param(c, "Category")), itemId = param(c, "ItemId")[0] ? atoi(param(c, "ItemId")) : -1;
    for (int i = 0; i < n && m < max; i++) if (items_category(worn[i]) == category && items_item_id(worn[i]) == itemId) out[m++] = worn[i];
    return m;
}

/* A bonus kind as the command names it (MagicBonusKind), and its stat (by name in the Stat Editor) for a stat bonus; -1 when there's no such stat. */
static int magic_kind_of(const Cmd *c, int *statId)
{
    const char *kind = param(c, "Kind");
    *statId = -1;
    if (!strncmp(kind, "Stat", 4))
    {
        char want[96]; snprintf(want, sizeof want, "%s", param(c, "StatName"));
        char *w = want; while (*w == ' ') w++;
        size_t wl = strlen(w); while (wl && w[wl - 1] == ' ') w[--wl] = 0;
        cJSON *s;
        cJSON_ArrayForEach(s, statsJson)
        {
            const char *name = str(s, "Name");
            while (*name == ' ') name++;
            size_t nl = strlen(name); while (nl && name[nl - 1] == ' ') nl--;
            if (nl != wl) continue;
            size_t i = 0; while (i < nl && tolower((unsigned char)name[i]) == tolower((unsigned char)w[i])) i++;
            if (i == nl) { *statId = num(s, "Id", -1); return MB_STAT; }
        }
        return -1;
    }
    if (!strcmp(kind, "Defense")) return MB_DEFENSE;
    if (!strcmp(kind, "Damage")) return MB_DAMAGE;
    if (!strcmp(kind, "Reach")) return MB_REACH;
    if (!strcmp(kind, "Light")) return MB_LIGHT;
    return -1;
}

/* SayCommandLine: a line of a command said by someone - their own line for it if the command has one - in a box, or over their head when they're out of sight. */
static void say_line(Run *r, const Cmd *c, const char *lineKey, int speakerActor)
{
    char key[96];
    int character = speakerActor >= 0 ? world_actor_character(speakerActor) : -1;
    if (speakerActor == 0) snprintf(key, sizeof key, "Line_%s_Player", lineKey);
    else snprintf(key, sizeof key, "Line_%s_%d", lineKey, character);
    const char *text = speakerActor >= 0 && get(c->params, key) ? param(c, key) : param(c, lineKey);
    const char *t = text;
    while (*t == ' ' || *t == '\t' || *t == '\n') t++;
    if (!*t) return;
    char id[16];
    snprintf(id, sizeof id, "%d", character);
    cJSON *params = cJSON_CreateObject();
    cJSON_AddStringToObject(params, "Text", text);
    cJSON_AddStringToObject(params, "SpeakerId", speakerActor < 0 ? "" : speakerActor == 0 ? "Player" : id);
    Cmd line = { C_ShowText, 0, params };
    DialogBox box;
    int byStepping = r->byStepping;
    r->byStepping = 0;
    if (build_box(r, &line, &box, 0)) dialog_queue(&box);
    else if (speakerActor >= 0) world_bark(speakerActor, text, 3000); /* no box for them: the words over their head */
    r->byStepping = byStepping;
    cJSON_Delete(params);
}

/* PutDownAt: at someone's feet (or a cell), resting on whatever is there, on their floor. */
static void put_down(Item *item, int atActor, int x, int y)
{
    int ax, ay, f;
    world_actor_cell(atActor, &ax, &ay, &f);
    if (x < 0) { x = ax; y = ay; }
    int uid = world_thing_put(items_category(item), items_item_id(item), items_quantity(item), x, y, f);
    if (uid >= 0) { int lit, spent; double burn; items_light_state(item, &lit, &spent, &burn); world_set_light_state(uid, lit, spent, burn); items_park(uid, item); }
    else items_free(item);
}

/* Give Item: from the giver (what they carry, if they must have it) or out of nowhere, to the receiver - the party helps carry; nobody can: at the receiver's feet. */
static void give_item(Run *r, const Cmd *c)
{
    int giver = actor_for(r, param(c, "Giver")), receiver = actor_for(r, param(c, "Receiver"));
    int category = category_of(param(c, "Category")), itemId = atoi(param(c, "ItemId"));
    if (giver < 0 || receiver < 0 || giver == receiver || category < 0) return;
    int quantity = atoi(param(c, "Quantity"));
    if (quantity < 1) quantity = 1;
    if (quantity > 100) quantity = 100;
    Item *gifts[100];
    int n = 0;
    if (strcmp(param(c, "MustHave"), "True") == 0)
    {
        if (!items_take(world_actor_character(giver), category, itemId, quantity, gifts, 100, &n)) { lastResult = 0; say_line(r, c, "NotHaveText", giver); return; }
    }
    else n = items_make_gifts(category, itemId, quantity, gifts, 100);
    int receiverId = world_actor_character(receiver);
    int partyHelps = items_in_party(receiverId);
    lastResult = 1;
    int saidCant = 0, saidNobody = 0, spoken[64], spokenCount = 0;
    for (int g = 0; g < n; g++)
    {
        if (items_give_to(receiverId, gifts[g])) continue;
        int taken = 0;
        if (partyHelps)
            for (int a = 0; a < world_actor_count() && !taken; a++)
            {
                int id = world_actor_character(a);
                if (a == receiver || !items_in_party(id) || !items_give_to(id, gifts[g])) continue;
                int said = 0;
                for (int k = 0; k < spokenCount; k++) if (spoken[k] == a) said = 1;
                if (!said && spokenCount < 64) { spoken[spokenCount++] = a; say_line(r, c, "PartyTryText", a); } /* "I shall carry it." */
                taken = 1;
            }
        if (taken) continue;
        if (partyHelps && !saidNobody) { say_line(r, c, "NobodyText", giver); saidNobody = 1; }
        if (!partyHelps && !saidCant) { say_line(r, c, "CantCarryText", giver); saidCant = 1; }
        put_down(gifts[g], receiver, -1, -1);
    }
}

/* "Player", "Self" / "Activator", a character's id, or its name (ScriptCharacter). */
static int script_actor(const Run *r, Value who)
{
    const char *t = value_text_of(who);
    while (*t == ' ') t++;
    if (!*t || !strcmp(t, "Self") || !strcmp(t, "self") || !strcmp(t, "Activator")) return r && r->activator >= 0 ? r->activator : 0;
    if (!strcmp(t, "Player") || !strcmp(t, "player")) return 0;
    double id;
    if (value_try_number(who, &id)) return world_actor_by_character((int)id);
    for (int i = 0; i < ownerCount; i++)
        if (!owners[i].isMapEvent && owners[i].itemCategory == 0)
        {
            const char *a = owners[i].name, *b = t;
            while (*a && *b && ((*a | 32) == (*b | 32))) { a++; b++; }
            if (!*a && !*b) return world_actor_by_character(owners[i].characterId);
        }
    return -1;
}

static cJSON *character_data(int characterId)
{
    for (int i = 0; i < ownerCount; i++) if (!owners[i].isMapEvent && owners[i].itemCategory == 0 && owners[i].characterId == characterId) return owners[i].data;
    return NULL;
}

/* A stat by its kind (Hits 6, Strength 1...), or by name; NULL when none. */
/* ---------------- Change Stat, Reset Stat, Train ---------------- */

static cJSON *project_json(void) { return get((cJSON *)world_json(), "Project"); }

static cJSON *stat_by_id(int id)
{
    cJSON *s;
    cJSON_ArrayForEach(s, statsJson) if (num(s, "Id", -2) == id) return s;
    return NULL;
}

static const char *stat_text(int characterId, cJSON *stat)
{
    char key[16];
    snprintf(key, sizeof key, "%d", num(stat, "Id", -1));
    const char *v = cJSON_GetStringValue(get(get(character_data(characterId), "StatValues"), key));
    return v ? v : "";
}

static void set_stat_text(int characterId, cJSON *stat, const char *value)
{
    cJSON *values = get(character_data(characterId), "StatValues");
    if (!values) return;
    char key[16];
    snprintf(key, sizeof key, "%d", num(stat, "Id", -1));
    if (get(values, key)) cJSON_ReplaceItemInObject(values, key, cJSON_CreateString(value));
    else cJSON_AddStringToObject(values, key, value);
}

static int stat_int(int characterId, cJSON *stat)
{
    char *end;
    const char *v = stat_text(characterId, stat);
    long n = strtol(v, &end, 10);
    return *v && !*end ? (int)n : 0;
}

/* SetIntStat: never below 0; Hits going down is a hurt (the flash; at 0 a knock-out or death); more experience may level up. */
static void set_stat_int(int characterId, cJSON *stat, int value, const char *cause)
{
    if (value < 0) value = 0;
    int old = stat_int(characterId, stat), kind = num(stat, "Kind", 0);
    if (kind == 6 && value < old) { vitals_damage_allowed(characterId, old - value, cause); return; }
    char text[16];
    snprintf(text, sizeof text, "%d", value);
    set_stat_text(characterId, stat, text);
    if (kind == 9) { int actor = world_actor_by_character(characterId); if (actor >= 0) combat_gain_experience(actor, 0); } /* CheckLevel */
}

typedef struct StatChange { int characterId, delta; cJSON *stat; char before[128], after[128]; long until; } StatChange;
static StatChange statChanges[128]; static int statChangeCount;

static void add_stat_change(int characterId, cJSON *stat, int delta, const char *before, const char *after, long until)
{
    if (statChangeCount >= 128) return;
    StatChange *s = &statChanges[statChangeCount++];
    s->characterId = characterId; s->stat = stat; s->delta = delta; s->until = until;
    snprintf(s->before, sizeof s->before, "%s", before ? before : "");
    snprintf(s->after, sizeof s->after, "%s", after ? after : "");
}

/* A Change Stat taken back: an Integer stat moves back by what it moved; a String stat goes back if nothing changed it since. */
static void take_back(int i)
{
    StatChange s = statChanges[i];
    memmove(&statChanges[i], &statChanges[i + 1], sizeof(StatChange) * (size_t)(statChangeCount - i - 1));
    statChangeCount--;
    if (vitals_dead(s.characterId)) return;
    if (num(s.stat, "Type", 0) == 1) { if (!strcmp(stat_text(s.characterId, s.stat), s.after)) set_stat_text(s.characterId, s.stat, s.before); return; }
    set_stat_int(s.characterId, s.stat, stat_int(s.characterId, s.stat) - s.delta, "a change of stats wearing off");
}

static void expire_stat_changes(void)
{
    long now = total_minutes();
    for (int i = statChangeCount - 1; i >= 0; i--) if (statChanges[i].until >= 0 && now >= statChanges[i].until) take_back(i);
}

/* Everyone in the party, as actors (the main character first). */
static int party_actors(int *out, int max)
{
    int n = 0;
    for (int a = 0; a < world_actor_count() && n < max; a++)
        if (!world_actor_gone(a) && (a == 0 || items_in_party(world_actor_character(a)))) out[n++] = a;
    return n;
}

/* TakeFromParty: this many of an object out of what the party carries, whoever has them. */
static void party_take(int objectId, int quantity)
{
    int party[32], n = party_actors(party, 32);
    for (int i = 0; i < n && quantity > 0; i++)
    {
        int id = world_actor_character(party[i]), have = items_count_any(id, CAT_OBJECT, objectId);
        int take = have < quantity ? have : quantity;
        if (take <= 0) continue;
        Item *out[100]; int got = 0;
        if (items_take(id, CAT_OBJECT, objectId, take, out, 100, &got)) { for (int k = 0; k < got; k++) items_free(out[k]); quantity -= take; }
    }
}

/* The Money objects of a currency. */
static int money_objects(int currencyId, int *out, int max)
{
    int n = 0;
    cJSON *o;
    cJSON_ArrayForEach(o, get(get(project_json(), "Objects"), "Objects"))
        if (num(o, "Type", -1) == 6 && num(get(o, "Money"), "CurrencyId", -2) == currencyId && n < max) out[n++] = num(o, "Id", -1);
    return n;
}

/* Ultima 7's trainers: training points (else "thou dost need more experience"), then the price, then the gains. */
static void train(Run *r, const Cmd *c)
{
    int trainee = actor_for(r, param(c, "Trainee")), id = trainee >= 0 ? world_actor_character(trainee) : -1;
    const char *who = param(c, "Trainer");
    int trainer = who[0] ? actor_for(r, who) : -1;
    if (id < 0 || vitals_dead(id)) { lastResult = 0; return; }
    int points = atoi(param(c, "Points")), price = atoi(param(c, "Price"));
    if (points < 0) points = 0;
    if (price < 0) price = 0;
    cJSON *pointsStat = NULL, *s;
    cJSON_ArrayForEach(s, statsJson) if (num(s, "Kind", 0) == 10) pointsStat = s;
    char line[200];
    if (points > 0 && (!pointsStat || stat_int(id, pointsStat) < points))
    {
        snprintf(line, sizeof line, "%s hasn't enough training points (%d of %d).", str(character_data(id), "Name"), pointsStat ? stat_int(id, pointsStat) : 0, points);
        game_log(line);
        say_line(r, c, "NoExperienceText", trainer);
        lastResult = 0;
        return;
    }
    int ids[32], n = param(c, "CurrencyId")[0] ? money_objects(atoi(param(c, "CurrencyId")), ids, 32) : 0, have = 0;
    for (int i = 0; i < n; i++) have += items_party_count_any(CAT_OBJECT, ids[i]);
    if (price > 0 && have < price)
    {
        snprintf(line, sizeof line, "The party hasn't enough money (%d of %d).", have, price);
        game_log(line);
        say_line(r, c, "NoMoneyText", trainer);
        lastResult = 0;
        return;
    }
    int owed = price;
    for (int i = 0; i < n && owed > 0; i++)
    {
        int count = items_party_count_any(CAT_OBJECT, ids[i]), take = count < owed ? count : owed;
        if (take > 0) { party_take(ids[i], take); owed -= take; }
    }
    if (pointsStat && points > 0) { char t[16]; snprintf(t, sizeof t, "%d", stat_int(id, pointsStat) - points); set_stat_text(id, pointsStat, t); }
    cJSON *p;
    snprintf(line, sizeof line, "%s trains:", str(character_data(id), "Name"));
    cJSON_ArrayForEach(p, c->params)
    {
        if (strncmp(p->string, "Gain_", 5)) continue;
        cJSON *stat = stat_by_id(atoi(p->string + 5));
        int gain = atoi(cJSON_GetStringValue(p) ? cJSON_GetStringValue(p) : "0");
        if (!stat || num(stat, "Type", 0) != 0 || gain <= 0) continue;
        char t[16];
        snprintf(t, sizeof t, "%d", stat_int(id, stat) + gain);
        set_stat_text(id, stat, t);
        size_t len = strlen(line);
        snprintf(line + len, sizeof line - len, " %s +%d", str(stat, "Name"), gain);
    }
    game_log(line);
    say_line(r, c, "Description", trainer);
    char key[32];
    snprintf(key, sizeof key, "trained:%d", world_character_source(id));
    conditions_record(key);
}

/* Exchange Currency: the party's money of one currency into another, by the rate (and the changer's cut). */
static int exchange_currency(int fromId, int toId, const char *amount)
{
    cJSON *currencies = get(get(project_json(), "Currencies"), "Currencies"), *from = NULL, *to = NULL, *cu;
    cJSON_ArrayForEach(cu, currencies) { if (num(cu, "Id", -2) == fromId) from = cu; if (num(cu, "Id", -2) == toId) to = cu; }
    if (!from || !to) return 0;
    int fromIds[32], nf = money_objects(fromId, fromIds, 32), toIds[1], nt = money_objects(toId, toIds, 1);
    char line[200];
    if (!nf || !nt) { snprintf(line, sizeof line, "Exchange Currency: there's no Money object of %s (Object Editor).", str(nf ? to : from, "Name")); game_log(line); return 0; }
    int have = 0;
    for (int i = 0; i < nf; i++) have += items_party_count_any(CAT_OBJECT, fromIds[i]);
    int give = !strcmp(amount, "All") ? have : atoi(amount) < have ? atoi(amount) : have;
    if (give <= 0) { snprintf(line, sizeof line, "You have no %s to change.", str(from, "Name")); game_log(line); return 0; }
    /* RateOf: the pair's own rate (or the reverse), else by the currencies' values */
    double rate = 0, cut = 0;
    cJSON *rt;
    cJSON_ArrayForEach(rt, get(get(project_json(), "Currencies"), "Rates"))
    {
        double v = get(rt, "Rate") ? get(rt, "Rate")->valuedouble : 0;
        if (v <= 0 || rate > 0) continue;
        if (num(rt, "FromId", -2) == fromId && num(rt, "ToId", -2) == toId) { rate = v; cut = get(rt, "CutPercent") ? get(rt, "CutPercent")->valuedouble : 0; }
    }
    if (rate <= 0)
        cJSON_ArrayForEach(rt, get(get(project_json(), "Currencies"), "Rates"))
        {
            double v = get(rt, "Rate") ? get(rt, "Rate")->valuedouble : 0;
            if (v > 0 && rate <= 0 && num(rt, "FromId", -2) == toId && num(rt, "ToId", -2) == fromId) { rate = 1 / v; cut = get(rt, "CutPercent") ? get(rt, "CutPercent")->valuedouble : 0; }
        }
    if (rate <= 0)
    {
        double fv = get(from, "Value") ? get(from, "Value")->valuedouble : 1, tv = get(to, "Value") ? get(to, "Value")->valuedouble : 1;
        rate = tv > 0 ? fv / tv : 1;
    }
    cut = cut < 0 ? 0 : cut > 100 ? 100 : cut;
    int receive = (int)floor(give * rate * (1 - cut / 100.0)), left = give;
    for (int i = 0; i < nf && left > 0; i++)
    {
        int count = items_party_count_any(CAT_OBJECT, fromIds[i]), take = count < left ? count : left;
        if (take > 0) { party_take(fromIds[i], take); left -= take; }
    }
    if (receive > 0)
    {
        Item *money = items_make(CAT_OBJECT, toIds[0], receive);
        if (!items_give_to(world_actor_character(0), money)) put_down(money, 0, -1, -1);
    }
    snprintf(line, sizeof line, "You change %d %s into %d %s.", give, str(from, "Name"), receive, str(to, "Name"));
    game_log(line);
    return 1;
}

static const char *stat_value(int characterId, int kind, const char *name)
{
    cJSON *s, *values = get(character_data(characterId), "StatValues");
    cJSON_ArrayForEach(s, statsJson)
    {
        int match = name ? (strlen(name) && !strcmp(str(s, "Name"), name)) : num(s, "Kind", 0) == kind;
        if (name && !match)
        {
            const char *a = str(s, "Name"), *b = name;
            while (*a && *b && ((*a | 32) == (*b | 32))) { a++; b++; }
            match = !*a && !*b;
        }
        if (!match) continue;
        char key[16];
        snprintf(key, sizeof key, "%d", num(s, "Id", -1));
        cJSON *v = get(values, key);
        return cJSON_IsString(v) ? v->valuestring : NULL;
    }
    return NULL;
}

static Run *functionRun; /* whose event a formula is worked out for */
static int fireCopy;

/* Self_X, Self_Y (GameTestWindow.SelfSquare, b855): the square, now, of whatever's event is running - an object's placed copy (just
   destroyed: where it was), a character, a map event; something carried, or an event of nobody's: who set it off, else the player. */
void events_self_square(int *x, int *y)
{
    Run *r = functionRun && functionRun->used ? functionRun : NULL;
    int uid = r ? r->ownerUid : fireCopy, f;
    if (uid > 0)
    {
        int ox, oy, z;
        if (world_thing_there(uid)) { world_thing_spot(uid, x, y, &ox, &oy, &z); if (r) { r->selfX = *x; r->selfY = *y; } return; }
        if (r) { *x = r->selfX; *y = r->selfY; return; }
    }
    int who = 0;
    if (r && !strncmp(r->owner, "event:", 6))
    {
        for (int i = 0; i < ownerCount; i++) if (owners[i].isMapEvent && owners[i].eventId == atoi(r->owner + 6)) { *x = owners[i].x; *y = owners[i].y; return; }
    }
    else if (r && !strncmp(r->owner, "char:", 5)) who = world_actor_by_character(atoi(r->owner + 5));
    else if (r && !strcmp(r->owner, "global") && r->activator > 0) who = r->activator;
    world_actor_cell(who >= 0 ? who : 0, x, y, &f);
}

/* The game's formula functions (GameTestWindow.GameFunction). */
int events_game_function(const char *name, const Value *args, int count, Value *out)
{
    Run *r = functionRun;
    int who = script_actor(r, count > 0 ? args[0] : value_text("Self"));
    int id = who >= 0 ? world_actor_character(who) : -1;
    if (!strcmp(name, "hp")) { int hp = 0; *out = value_number(who >= 0 && vitals_hp(id, &hp) ? hp : 0); return 1; }
    if (!strcmp(name, "maxhp")) { *out = value_number(who >= 0 ? vitals_max_hp(id) : 0); return 1; }
    if (!strcmp(name, "food")) { *out = value_number(who >= 0 ? vitals_food(id) : 0); return 1; }
    if (!strcmp(name, "stat"))
    {
        const char *v = who >= 0 && count >= 2 ? stat_value(id, 0, value_text_of(args[1])) : NULL;
        double n;
        *out = !v ? value_number(0) : (value_try_number(value_text(v), &n) ? value_number(n) : value_text(v));
        return 1;
    }
    if (!strcmp(name, "x") || !strcmp(name, "y") || !strcmp(name, "floorof"))
    {
        int x = -1, y = -1, f = 1;
        if (who >= 0) world_actor_cell(who, &x, &y, &f);
        *out = value_number(name[0] == 'x' ? x : name[0] == 'y' ? y : f);
        return 1;
    }
    if (!strcmp(name, "name")) { cJSON *d = character_data(id); *out = value_text(d ? str(d, "Name") : ""); return 1; }
    if (!strcmp(name, "isdead")) { *out = value_number(id >= 0 && vitals_dead(id)); return 1; }
    if (!strcmp(name, "inparty")) { *out = value_number(who >= 0 && items_in_party(id)); return 1; }
    if (!strcmp(name, "partysize"))
    {
        int n = 0;
        for (int a = 0; a < world_actor_count(); a++) if (items_in_party(world_actor_character(a))) n++;
        *out = value_number(n);
        return 1;
    }
    if (!strcmp(name, "facing")) { static const char *F[8] = { "North", "NorthEast", "East", "SouthEast", "South", "SouthWest", "West", "NorthWest" }; int f = who >= 0 ? world_actor_facing(who) : 4; *out = value_text(F[f & 7]); return 1; }
    if (!strcmp(name, "gold")) { *out = value_number(items_party_money(objectsJson, currenciesJson)); return 1; }
    if (!strcmp(name, "items"))
    {
        int n = 0;
        cJSON *o;
        if (count >= 1)
            cJSON_ArrayForEach(o, objectsJson)
            {
                const char *a = str(o, "Name"), *b = value_text_of(args[0]);
                while (*a && *b && ((*a | 32) == (*b | 32))) { a++; b++; }
                if (!*a && !*b) n += items_party_count(CAT_OBJECT, num(o, "Id", -1));
            }
        *out = value_number(n);
        return 1;
    }
    if (!strcmp(name, "self"))
    {
        char key[64];
        snprintf(key, sizeof key, "%s|%c", r ? r->owner : "global", count > 0 ? (char)(value_text_of(args[0])[0] & ~32) : 'A');
        *out = value_number(script_self_switch(key));
        return 1;
    }
    if (!strcmp(name, "hour")) { *out = value_number(clockHour); return 1; }
    if (!strcmp(name, "minute")) { *out = value_number(clockMinute); return 1; }
    if (!strcmp(name, "day")) { *out = value_number(clockDay); return 1; }
    if (!strcmp(name, "combat") || !strcmp(name, "paperdollopen")) { *out = value_number(0); return 1; }
    return 0;
}

/* ThingOf: the thing a command picked ("Object:<instance>:<object>" or "Item:<Category>:<id>", near X, Y); -1 if it isn't there. */
/* A Thing field "From a variable" ("Var:<name>"): the thing whose handle the variable holds (Find Thing); -1 if it isn't on the map. */
static int thing_from_var(const Cmd *c)
{
    return world_thing_by_handle((int)floor(get_var(param(c, "Thing") + 4) + 0.5));
}
static int thing_is_var(const Cmd *c) { return strncmp(param(c, "Thing"), "Var:", 4) == 0; }
/* "This object" (Thing "Self", b845): the placed copy whose own event is running (the run's ownerUid); -1 if none / gone. */
static Run *execRun; /* the run whose command is being done (execute) */
static int thing_is_self(const Cmd *c) { return strcmp(param(c, "Thing"), "Self") == 0; }
static int thing_self(void) { return execRun && execRun->ownerUid > 0 && world_thing_there(execRun->ownerUid) ? execRun->ownerUid : -1; }
int events_self_thing(void) { return thing_self(); } /* this object: the one whose own event runs (Fire Missile from This object) */

static int usedUid; static Item *usedItem;
static int thing_of(const Cmd *c)
{
    char kind[16], cat[16];
    int a1, a2, x = atoi(param(c, "X")), y = atoi(param(c, "Y"));
    if (thing_is_self(c)) return thing_self();
    if (!strcmp(param(c, "Thing"), "UsedItem")) return usedUid > 0 && world_thing_there(usedUid) ? usedUid : -1; /* the item used on it (b1065) */
    if (thing_is_var(c)) return thing_from_var(c);
    if (!strncmp(param(c, "Thing"), "KitPiece:", 9)) /* a piece of the Object Kit copy whose event runs (b905) - wherever the copy is */
    {
        char pk[16] = ""; int pid = -1, nth = 0;
        const char *s = param(c, "Thing") + 9, *colon = strchr(s, ':');
        if (!colon || colon - s >= (int)sizeof pk) return -1;
        memcpy(pk, s, colon - s); pk[colon - s] = 0;
        if (sscanf(colon + 1, "%d:%d", &pid, &nth) != 2) return -1;
        int body = execRun && !strncmp(execRun->scope, "kit", 3) ? atoi(execRun->scope + 3) : execRun && execRun->ownerUid > 0 ? world_thing_kit_body(execRun->ownerUid) : 0;
        int cat = !strcmp(pk, "Book") ? 3 : !strcmp(pk, "Container") ? 5 : 4;
        return world_kit_piece(body, cat, pid, nth);
    }
    if (!sscanf_like(param(c, "Thing"), kind, cat, &a1, &a2)) return -1;
    if (!strcmp(kind, "Object")) return world_find_object(a1, a2, x, y);
    return world_find_item(category_of(cat), a2, x, y);
}

/* A stat of a character, set (by its kind). */
static void set_stat(int characterId, int kind, const char *value)
{
    cJSON *data = character_data(characterId), *s, *values = get(data, "StatValues");
    if (!values) return;
    cJSON_ArrayForEach(s, statsJson)
        if (num(s, "Kind", 0) == kind)
        {
            char key[16];
            snprintf(key, sizeof key, "%d", num(s, "Id", -1));
            if (get(values, key)) cJSON_ReplaceItemInObject(values, key, cJSON_CreateString(value));
            else cJSON_AddStringToObject(values, key, value);
        }
}

/* Get Game Data: one thing about the game into a variable. */
static void get_game_data(Run *r, const Cmd *c)
{
    int who = actor_for(r, param(c, "Who"));
    char whoKey[16];
    snprintf(whoKey, sizeof whoKey, "%d", who >= 0 ? world_actor_character(who) : -1);
    if (who == 0) snprintf(whoKey, sizeof whoKey, "Player");
    Value args[2] = { value_text(whoKey), value_text(param(c, "StatName")) }, v;
    const char *what = param(c, "What");
    functionRun = r;
    int ok = 1;
    if (!strcmp(what, "X (cell)")) events_game_function("x", args, 1, &v);
    else if (!strcmp(what, "Y (cell)")) events_game_function("y", args, 1, &v);
    else if (!strcmp(what, "Floor")) events_game_function("floorof", args, 1, &v);
    else if (!strcmp(what, "HP")) events_game_function("hp", args, 1, &v);
    else if (!strcmp(what, "Max HP")) events_game_function("maxhp", args, 1, &v);
    else if (!strcmp(what, "Stat")) events_game_function("stat", args, 2, &v);
    else if (!strcmp(what, "Gold (all money)")) events_game_function("gold", args, 0, &v);
    else if (!strcmp(what, "Item count")) v = value_number(who >= 0 && category_of(param(c, "Category")) >= 0 ? items_count(world_actor_character(who), category_of(param(c, "Category")), atoi(param(c, "ItemId"))) : 0);
    else if (!strcmp(what, "Name")) events_game_function("name", args, 1, &v);
    else if (!strcmp(what, "Is dead")) events_game_function("isdead", args, 1, &v);
    else if (!strcmp(what, "Food level")) events_game_function("food", args, 1, &v);
    else if (!strcmp(what, "Is in party")) events_game_function("inparty", args, 1, &v);
    else if (!strcmp(what, "Party size")) events_game_function("partysize", args, 0, &v);
    else if (!strcmp(what, "Hour")) v = value_number(clockHour);
    else if (!strcmp(what, "Minute")) v = value_number(clockMinute);
    else if (!strcmp(what, "Day")) v = value_number(clockDay);
    else if (!strcmp(what, "Map name")) v = value_text(world_map_name());
    else if (!strcmp(what, "Leader's name")) { args[0] = value_text("Player"); events_game_function("name", args, 1, &v); }
    else if (!strcmp(what, "Facing")) events_game_function("facing", args, 1, &v);
    else ok = 0;
    if (ok) set_named(param(c, "Variable"), v);
}

/* A command that isn't control flow; 0 = it waits (the run stops here till it's done). */
#ifdef SANDCASTLE_NETLOG
extern volatile int ps3dbg_event; /* testing: the PS3's watchdog (platform_ps3.c) */
#endif
static int execute(Run *r, const Cmd *c)
{
    execRun = r;
    char text[160];
#ifdef SANDCASTLE_NETLOG
    ps3dbg_event = (int)c->type;
#endif
    eventsActor = r->activator; /* (Advanced If's creature tests: the creature running this event - b1176) */
    switch (c->type)
    {
        case C_U6RunEventHere:
        {
            /* Run Event Here (b786): the map event on the party's square (or X, Y) - its By Run Event Here pages, set off by the main character */
            int x, y, f; world_player_cell(&x, &y, &f);
            if (!strcmp(param(c, "Where"), "The square X, Y")) { x = (int)floor(formula_number(c, "X") + 0.5); y = (int)floor(formula_number(c, "Y") + 0.5); }
            Owner *here = event_at(x, y, f);
            lastResult = here ? fire_pages(here, 26, -1, 0) : 0; /* BookTriggerConditionBased.ByRunEventHere */
            return 1;
        }
        case C_ShowText:
        {
            DialogBox box;
            if (build_box(r, c, &box, 0)) dialog_queue(&box);
            return 1;
        }
        case C_SetSwitch:
        {
            const char *name = param(c, "SwitchName");
            int value;
            parse_bool(param(c, "Value"), &value);
            if (name[0]) set_var(name, value ? 1 : 0);
            return 1;
        }
        case C_SetVariable:
        {
            const char *name = param(c, "VariableName"), *op = param(c, "Operation");
            double amount;
            if (!name[0] || !parse_number(param(c, "Value"), &amount)) return 1;
            double now = get_var(name), result = amount;
            if (strcmp(op, "Add") == 0) result = now + amount;
            else if (strcmp(op, "Subtract") == 0) result = now - amount;
            else if (strcmp(op, "Multiply") == 0) result = now * amount;
            else if (strcmp(op, "Divide") == 0) result = amount != 0 ? now / amount : now;
            else if (strcmp(op, "Modulo") == 0) result = amount != 0 ? now - amount * (double)(long)(now / amount) : now;
            set_var(name, result);
            return 1;
        }
        case C_Wait:
        {
            const char *unit = param(c, "Unit"), *amount = param(c, "Duration");
            if (!amount[0]) amount = param(c, "Seconds");
            double v = 1;
            if (!parse_number(amount, &v)) v = 1;
            if (v < 0) v = 0;
            r->waiting = W_TIMER;
            r->timerMs = v * 1000;
            r->waitMinutes = 0;
            if (!strcmp(unit, "Minutes") || !strcmp(unit, "Hours"))
            {
                /* Lasting: by the game clock */
                r->waitFromMinute = total_minutes();
                r->waitMinutes = (int)(strcmp(unit, "Hours") == 0 ? v * 60 : v);
                if (r->waitMinutes < 1) r->waitMinutes = 1;
                r->timerMs = 1e30;
            }
            return 0;
        }
        case C_WalkToLocation: case C_WalkToFloorLocation:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor < 0) return 1;
            r->walker = actor; r->goalX = atoi(param(c, "X")); r->goalY = atoi(param(c, "Y"));
            r->goalFloor = 0;
            if (c->type == C_WalkToFloorLocation) { int f = atoi(param(c, "Floor")); r->goalFloor = f < 1 ? 1 : f > 9 ? 9 : f; }
            r->tries = 0; r->best = 1 << 30; r->timerMs = 0; r->beside = 0;
            cancel_actions_of(r, actor);
            r->waiting = W_WALK;
            return 0;
        }
        case C_PickupItem:
        {
            /* "Object:<instance>:<object>" or "Item:<Category>:<id>", near (X, Y) - ThingOf. */
            int actor = actor_for(r, param(c, "Who"));
            const char *thing = param(c, "Thing");
            int x = atoi(param(c, "X")), y = atoi(param(c, "Y")), uid = -1, a1 = 0, a2 = 0;
            char kind[16] = "", cat[16] = "";
            if (thing_is_self(c)) uid = thing_self();
            else if (thing_is_var(c)) uid = thing_from_var(c);
            else if (sscanf_like(thing, kind, cat, &a1, &a2))
            {
                if (strcmp(kind, "Object") == 0) uid = world_find_object(a1, a2, x, y);
                else uid = world_find_item(strcmp(cat, "Container") == 0 ? CAT_CONTAINER : strcmp(cat, "Book") == 0 ? CAT_BOOK : CAT_OBJECT, a2, x, y);
            }
            if (actor < 0 || uid < 0) { game_log(actor < 0 ? "Pickup Item: that character isn't here." : "Pickup Item: the thing isn't there any more."); return 1; }
            int tx, ty, tc, ti, tq, tin;
            world_thing_info(uid, &tc, &ti, &tq, &tx, &ty, &tin);
            begin_action(r, actor, A_PICKUP);
            r->thing = uid; r->actX = tx; r->actY = ty;
            start_walk(r, actor, tx, ty, 1);
            return 0;
        }
        case C_DropItem:
        {
            int actor = actor_for(r, param(c, "Who")), category = category_of(param(c, "Category")), itemId = atoi(param(c, "ItemId"));
            if (actor < 0 || category < 0) return 1;
            if (!items_carries(world_actor_character(actor), category, itemId)) { game_log("Drop Item: they haven't got it to drop."); return 1; }
            begin_action(r, actor, A_DROP);
            r->category = category; r->itemId = itemId;
            r->quantity = atoi(param(c, "Quantity")) > 0 ? atoi(param(c, "Quantity")) : 1;
            r->atSpot = strcmp(param(c, "AtSpot"), "True") == 0;
            if (r->atSpot)
            {
                r->actX = atoi(param(c, "X")); r->actY = atoi(param(c, "Y"));
                start_walk(r, actor, r->actX, r->actY, 1);
            }
            else { r->stage = 1; r->stageMs = -1; }
            return 0;
        }
        case C_GiveItem:
            give_item(r, c);
            return 1;
        case C_ShowBark:
        {
            int actor = actor_for(r, param(c, "Who"));
            const char *words = value_text_of(formula(c, "Value"));
            double seconds = formula_number(c, "Seconds");
            const char *barkFont = param(c, "Language")[0] ? magic_language_font(atoi(param(c, "Language"))) : NULL; /* in a language not understood: its font */
            if (actor >= 0) world_bark_font(actor, words, (int)((seconds > 0.5 ? seconds : 0.5) * 1000), barkFont);
            return 1;
        }
        case C_ChangeDayNight: lighting_period(param(c, "Period")); return 1;
        case C_ChangeStat:
        {
            int actor = actor_for(r, param(c, "Who")), id = actor >= 0 ? world_actor_character(actor) : -1;
            cJSON *stat = stat_by_id(atoi(param(c, "StatId")));
            if (id < 0 || vitals_dead(id) || !stat || !param(c, "StatId")[0]) { lastResult = 0; return 1; }
            long until = -1;
            int duration = atoi(param(c, "Duration"));
            if (!strcmp(param(c, "Temporary"), "True") && duration > 0) until = total_minutes() + (!strcmp(param(c, "Unit"), "Hours") ? duration * 60L : duration);
            if (num(stat, "Type", 0) == 1 /* String */)
            {
                const char *before = stat_text(id, stat);
                char old[256];
                snprintf(old, sizeof old, "%s", before);
                set_stat_text(id, stat, param(c, "Value"));
                add_stat_change(id, stat, 0, old, param(c, "Value"), until);
            }
            else
            {
                char *end;
                long amount = strtol(param(c, "Value"), &end, 10);
                if (end == param(c, "Value") || *end) { lastResult = 0; return 1; }
                int old = stat_int(id, stat);
                const char *op = param(c, "Operation");
                int wanted = !strcmp(op, "Set") ? (int)amount : !strcmp(op, "Subtract") ? old - (int)amount : old + (int)amount;
                if (u8_stats_grow_by_use() && num(stat, "Kind", 0) == 8 && num(character_data(id), "LevelLock", 0) > 0 && wanted > num(character_data(id), "LevelLock", 0)) wanted = num(character_data(id), "LevelLock", 0); /* Ultima 8: never past its Most Level */
                set_stat_int(id, stat, wanted, "a change of stats");
                int delta = stat_int(id, stat) - old; /* what it really moved (0 is the floor) */
                if (delta) add_stat_change(id, stat, delta, NULL, NULL, until);
            }
            return 1;
        }
        case C_ResetStat:
        {
            int actor = actor_for(r, param(c, "Who")), id = actor >= 0 ? world_actor_character(actor) : -1;
            if (id < 0) { lastResult = 0; return 1; }
            const char *which = param(c, "StatId");
            for (int i = statChangeCount - 1; i >= 0; i--) /* newest first, so a String stat ends as it began */
                if (statChanges[i].characterId == id && (!strcmp(which, "All") || num(statChanges[i].stat, "Id", -1) == atoi(which))) take_back(i);
            return 1;
        }
        case C_Train: train(r, c); return 1;
        case C_ExchangeCurrency: lastResult = exchange_currency(atoi(param(c, "FromId")), atoi(param(c, "ToId")), param(c, "Amount")); return 1;
        case C_PauseHere: return 1; /* a shipped game: it just goes on */
        case C_AllowSaving: savingForbidden = !strcmp(param(c, "Value"), "Forbidden"); return 1;
        case C_AllowControls:
        {
            int forbid = !strcmp(param(c, "Value"), "Forbidden");
            const char *what = param(c, "What");
            if (!strcmp(what, "Combat mode")) { combatForbidden = forbid; if (forbid && combat_mode()) combat_toggle_mode(); }
            else if (!strcmp(what, "Keys")) keysForbidden = forbid;
            else controlsLocked = forbid;
            return 1;
        }
        case C_SaveGame: /* GameTestWindow.SaveGameCommand: into its slot (the save there written over), named, with the view as it is */
        {
            if (savingForbidden) { lastResult = 0; if (u6_on()) u6_say(u6_word("NoSaving")); else game_log("Saving isn't allowed here."); return 1; } /* Ultima 6: in the text area */
            int slot = (int)formula_number(c, "Slot");
            if (slot < 1) slot = 1;
            char name[64], error[300], line[120];
            const char *given = value_text_of(formula(c, "Name"));
            while (*given == ' ') given++;
            snprintf(name, sizeof name, "%s", given);
            for (int n = (int)strlen(name); n > 0 && name[n - 1] == ' '; n--) name[n - 1] = 0;
            if (!name[0]) snprintf(name, sizeof name, "Slot %d", slot);
            static SaveInfo saves[64];
            int count = save_list(saves, 64);
            const char *over = NULL;
            for (int i = 0; i < count; i++) if (saves[i].slot == slot) { over = saves[i].folder; break; }
            main_take_screenshot();
            if (!save_write(name, slot, over, error, sizeof error)) { lastResult = 0; game_error(106, error); return 1; }
            snprintf(line, sizeof line, "Game saved: \"%s\".", name);
            if (u6_on()) u6_say(u6_word("Saved")); else game_log(line); /* Ultima 6: in the text area */
            lastResult = 1;
            return 1;
        }
        case C_LoadGame: /* GameTestWindow.LoadGameCommand: the save in that slot, loaded between frames */
        {
            int slot = (int)formula_number(c, "Slot");
            if (slot < 1) slot = 1;
            static SaveInfo saves[64];
            int count = save_list(saves, 64);
            for (int i = 0; i < count; i++)
                if (saves[i].slot == slot) { dolls_request_load(saves[i].folder, saves[i].name); lastResult = 1; return 0; } /* this game ends here */
            snprintf(text, sizeof text, "Slot %d is empty.", slot);
            if (u6_on()) u6_say(u6_word("NoSavedGame")); else game_log(text); /* Ultima 6: in the text area */
            lastResult = 0;
            return 1;
        }
        case C_OpenSaveLoadScreen: main_take_screenshot(); dolls_open_save_screen(); return 1;
        case C_QuitGame: quitRequested = 1; return 1;
        case C_ShowError:
        {
            /* the error box (System Settings > Errors): the event goes on once it's closed */
            Value detail = formula(c, "Detail");
            int token = new_answer(r, "");
            if (game_error_shown((int)formula_number(c, "Number"), value_text_of(detail), token)) { r->waiting = W_DOLL; r->answerToken = token; return 0; }
            answers[token - 1].used = 0;
            return 1;
        }
        case C_OpenPaperdoll:
        {
            /* any PaperDoll Editor paperdoll, modal or not; waits for it to close if asked; its answer (Yes / OK = 1, else 0) into a variable */
            int wait = !strcmp(param(c, "Wait"), "True");
            const char *variable = param(c, "AnswerVariable");
            int asks = wait || variable[0], token = asks ? new_answer(wait ? r : NULL, variable) : 0;
            if (!dolls_open_form(atoi(param(c, "DesignId")), !strcmp(param(c, "Modal"), "True"), !strcmp(param(c, "Fresh"), "True"), token, 0))
            {
                char line[200];
                snprintf(line, sizeof line, "Open Paperdoll: \"%s\" isn't in the PaperDoll Editor any more.", param(c, "DesignName"));
                game_log(line);
                if (token) answers[token - 1].used = 0;
                lastResult = 0;
                return 1;
            }
            if (wait) { r->waiting = W_DOLL; r->answerToken = token; return 0; }
            return 1;
        }
        case C_Paperdoll:
            if (!strcmp(param(c, "Action"), "UseUpCombined") && !r->doll) { lastResult = gumps_use_up_combined(); return 1; } /* an object's By Combine Item: what was dropped on it */
            lastResult = dolls_paperdoll_command(r->doll ? r->doll : lastDoll, param(c, "Action"), param(c, "PartId")[0] ? atoi(param(c, "PartId")) : -1, param(c, "PartName"), c->params);
            return 1;
        case C_ClosePaperdoll:
            lastResult = dolls_close_command(param(c, "Which"), r->doll ? r->doll : lastDoll, param(c, "DesignId")[0] ? atoi(param(c, "DesignId")) : -1);
            return 1;
        case C_MovePaperdoll:
            lastResult = dolls_move_command(r->doll ? r->doll : lastDoll, param(c, "DesignId")[0] ? atoi(param(c, "DesignId")) : -1, !strcmp(param(c, "Move"), "True"),
                                            formula_number(c, "X"), formula_number(c, "Y"), !strcmp(param(c, "Front"), "True"));
            return 1;
        case C_ShowHidePart: case C_SetPartLook: case C_SetPartText: case C_SetPartValue: case C_GetPartValue: case C_FillListFromArray:
        case C_GetPickedChoice: case C_EnablePart: case C_MovePart: case C_PutItemInSlot: case C_TakeItemFromSlot: case C_FocusTextBox:
        {
            static const char *NAMES[][2] = { { "", "" } };
            (void)NAMES;
            const char *name = c->type == C_ShowHidePart ? "ShowHidePart" : c->type == C_SetPartLook ? "SetPartLook" : c->type == C_SetPartText ? "SetPartText"
                : c->type == C_SetPartValue ? "SetPartValue" : c->type == C_GetPartValue ? "GetPartValue" : c->type == C_FillListFromArray ? "FillListFromArray"
                : c->type == C_GetPickedChoice ? "GetPickedChoice" : c->type == C_EnablePart ? "EnablePart" : c->type == C_MovePart ? "MovePart"
                : c->type == C_PutItemInSlot ? "PutItemInSlot" : c->type == C_TakeItemFromSlot ? "TakeItemFromSlot" : "FocusTextBox";
            Value v = value_number(0);
            const char *text = param(c, "Value");
            int isText = 0;
            if (c->type == C_SetPartLook) { v = formula(c, "Look"); isText = v.kind == V_TEXT; text = value_text_of(v); }
            else if (c->type == C_SetPartText || c->type == C_SetPartValue) { v = formula(c, "Value"); isText = v.kind == V_TEXT; text = value_text_of(v); }
            else if (c->type == C_PutItemInSlot) v = formula(c, "Quantity");
            double number = value_number_of(v);
            if (c->type == C_SetPartLook && !isText) number = value_number_of(v);
            lastResult = dolls_script_command(name, r->doll ? r->doll : lastDoll, param(c, "DesignId")[0] ? atoi(param(c, "DesignId")) : -1, param(c, "PartName"), text, number, isText,
                                              c->type == C_MovePart ? formula_number(c, "X") : 0, c->type == C_MovePart ? formula_number(c, "Y") : 0, c->type == C_MovePart ? formula_number(c, "Seconds") : 0, c->params);
            return 1;
        }
        case C_ReturnToTitle: events_request_restart(1); return 0; /* the game ends here: this event goes no further */
        case C_GameOver:
            if (combat_mode()) combat_toggle_mode();
            vitals_set_game_over();
            combat_death_music();
            game_log("Game over.");
            return 1;
        case C_Attack:
        {
            const char *who = param(c, "Attacker"), *whom = param(c, "Target");
            lastResult = combat_attack(actor_for(r, who[0] ? who : "Activator"), actor_for(r, whom[0] ? whom : "Player"));
            return 1;
        }
        case C_ChangeFaction:
        {
            const char *who = param(c, "CharacterId");
            lastResult = who[0] && combat_change_faction(who, atoi(param(c, "FactionId")));
            return 1;
        }
        case C_ChangeFactionRelationship:
            combat_change_relation(atoi(param(c, "ViewerFactionId")), atoi(param(c, "TargetFactionId")), param(c, "Operation"), atoi(param(c, "Value")), !strcmp(param(c, "BothWays"), "True"));
            return 1;
        case C_ChangeHp:
        {
            /* Change HP: up (never past the most), down (a hurt: the flash; it can kill only if allowed - else knocked out at worst), or set */
            int actor = actor_for(r, param(c, "Who")), id = actor >= 0 ? world_actor_character(actor) : -1, hp;
            if (id < 0 || vitals_dead(id) || !vitals_hp(id, &hp)) { lastResult = 0; return 1; }
            int amount = (int)floor(formula_number(c, "Amount") + 0.5);
            const char *op = param(c, "Operation");
            int target = !strcmp(op, "Subtract") ? hp - amount : !strcmp(op, "Set") ? amount : hp + amount, max = vitals_max_hp(id);
            if (target > (max > hp ? max : hp)) target = max > hp ? max : hp;
            if (target < hp)
            {
                if (strcmp(param(c, "CanKill"), "True") && target < -(max / 3)) target = -(max / 3); /* knocked out at worst */
                vitals_damage_allowed(id, hp - target, "an event");
            }
            else vitals_set_hp(id, target);
            return 1;
        }
        case C_KillCharacter:
        {
            /* a fatal blow 0.05 s later - the hit flash - and death */
            int actor = actor_for(r, param(c, "Who")), id = actor >= 0 ? world_actor_character(actor) : -1, hp;
            if (id < 0 || vitals_dead(id)) { lastResult = 0; return 1; }
            int max = vitals_max_hp(id);
            vitals_hp(id, &hp);
            vitals_damage_allowed(id, hp + max / 3 + 1, "an event");
            if (!vitals_dead(id)) vitals_kill(id, "an event");
            return 1;
        }
        case C_ChangeFoodLevel:
        {
            const char *who = param(c, "Who");
            int actor = actor_for(r, who[0] ? who : "Activator");
            if (actor >= 0) vitals_change_food(world_actor_character(actor), param(c, "Operation"), atoi(param(c, "Value")));
            return 1;
        }
        case C_ModifyAilments: case C_ChangeState:
        {
            const char *who = param(c, "Who");
            int actor = actor_for(r, who[0] ? who : "Activator");
            int ailment = vitals_ailment_of(param(c, c->type == C_ChangeState ? "State" : "Ailment"));
            if (actor < 0 || !ailment) { lastResult = 0; return 1; }
            int cure = c->type == C_ChangeState ? !strcmp(param(c, "Value"), "Off") : !strcmp(param(c, "Action"), "Cure");
            if (cure) vitals_cure(world_actor_character(actor), ailment);
            else lastResult = vitals_inflict(world_actor_character(actor), ailment);
            return 1;
        }
        case C_JoinParty:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor <= 0 || world_actor_gone(actor)) { lastResult = 0; return 1; }
            int join = strcmp(param(c, "Value"), "Leave the party") != 0, id = world_actor_character(actor);
            if (items_in_party(id) == join) return 1;
            if (join && u6_party_full(id)) { lastResult = 0; return 1; } /* Ultima 6: the party's most (System Settings > Ultima 6) */
            if (join && u8_party_full(id)) { lastResult = 0; return 1; } /* Ultima 8: the party's most (System Settings > Ultima 8) */
            items_set_in_party(id, join);
            schedules_join(actor, join);
            return 1;
        }
        case C_ChangeSchedule:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor <= 0) return 1;
            const char *a = param(c, "Activity");
            const char *behavior = !strcmp(a, "Pace east-west") ? "HorizPace" : !strcmp(a, "Pace north-south") ? "VertPace" : !strcmp(a, "Eat at inn") ? "EatAtInn" : !strcmp(a, "Back to its schedule") ? "Resume" : a;
            if (actor < 256) heldBy[actor] = 0;
            schedules_change_behavior(actor, behavior);
            double hours = formula_number(c, "Hours");
            schedules_until(actor, hours > 0 && strcmp(behavior, "Resume") ? total_minutes() + (long)(hours * 60 + 0.5) : 0);
            return 1;
        }
        case C_ChangeMovement: /* how a character gets about, changed in play (b1176 - Windows ChangeMovementCommand) */
        {
            const char *who = param(c, "Who");
            int actor = actor_for(r, who);
            if (actor < 0 && who[0]) for (int a = 1; a < world_actor_count(); a++) if (world_actor_character(a) == atoi(who)) { actor = a; break; }
            const char *m = param(c, "Movement");
            int kind = !strcmp(m, "Sea") ? 1 : !strcmp(m, "Air") ? 2 : !strcmp(m, "Stationary") ? 3 : !strcmp(m, "Ghost") ? 4 : 0;
            if (actor > 0) world_actor_set_movement(actor, kind); else lastResult = 0;
            return 1;
        }
        case C_KitGrow: case C_KitShorten: case C_KitSetLength: /* a Character Kit creature's body (the creature running the event) */
        {
            int actor = r->activator;
            int amount = param(c, "Amount")[0] ? atoi(param(c, "Amount")) : 1;
            if (amount < 1) amount = 1;
            int ok = 0;
            if (c->type == C_KitSetLength) ok = world_creature_length(actor, 0, atoi(param(c, "Length")));
            else if (strcmp(param(c, "What"), "A part")) ok = world_creature_length(actor, c->type == C_KitGrow ? amount : -amount, -1);
            lastResult = ok;
            return 1;
        }
        case C_KitStepToward: case C_KitStepAway: /* the creature walks toward / away from a target (b1183 - Windows KitStep) */
        {
            int me = r->activator; if (me <= 0) { lastResult = 0; return 1; }
            int mx, my, mf, tx, ty, tf; world_actor_cell(me, &mx, &my, &mf); world_player_cell(&tx, &ty, &tf);
            const char *t = param(c, "Target");
            if (!strcmp(t, "The square X, Y")) { tx = atoi(param(c, "X")); ty = atoi(param(c, "Y")); }
            else if (!strcmp(t, "The nearest character named"))
            {
                int best = -1, bd = 1 << 30;
                for (int a = 1; a < world_actor_count(); a++)
                {
                    if (a == me || world_actor_gone(a) || strcmp(world_actor_name(a), param(c, "Name"))) continue;
                    int ax, ay, af; world_actor_cell(a, &ax, &ay, &af);
                    int d = abs(ax - mx) + abs(ay - my); if (d < bd) { bd = d; best = a; tx = ax; ty = ay; }
                }
                if (best < 0) { lastResult = 0; return 1; }
            }
            if (c->type == C_KitStepAway)
            {
                int n = param(c, "Steps")[0] ? atoi(param(c, "Steps")) : 3; if (n < 1) n = 1;
                int dx = mx > tx ? 1 : mx < tx ? -1 : 0, dy = my > ty ? 1 : my < ty ? -1 : 0;
                if (!dx && !dy) dy = 1;
                tx = mx + dx * n; ty = my + dy * n;
                lastResult = world_walk_to(me, tx, ty, mf, 0);
            }
            else lastResult = world_walk_to(me, tx, ty, mf, 1);
            return 1;
        }
        case C_KitFaceTarget:
        {
            int me = r->activator, px, py, pf; if (me <= 0) { lastResult = 0; return 1; }
            world_player_cell(&px, &py, &pf); world_face_cell(me, px, py, NULL);
            return 1;
        }
        case C_KitStrike: /* the creature strikes the main character (its parts: as the leader - the Windows engines pick the part) */
            lastResult = r->activator > 0 ? combat_attack(r->activator, 0) : 0;
            return 1;
        case C_KitPullPush: /* the main character dragged toward the creature or thrown back, square by square while free */
        {
            int me = r->activator; if (me <= 0) { lastResult = 0; return 1; }
            int mx, my, mf, px, py, pf; world_actor_cell(me, &mx, &my, &mf); world_player_cell(&px, &py, &pf);
            int cells = param(c, "Cells")[0] ? atoi(param(c, "Cells")) : 1, pull = strcmp(param(c, "Way"), "Push away") != 0, moved = 0;
            for (int i = 0; i < cells; i++)
            {
                int dx = mx > px ? 1 : mx < px ? -1 : 0, dy = my > py ? 1 : my < py ? -1 : 0;
                if (!pull) { dx = -dx; dy = -dy; }
                if (!dx && !dy) break;
                int nx = px + dx, ny = py + dy;
                if (pull && abs(nx - mx) <= 0 && abs(ny - my) <= 0) break;
                if (world_player_square_free(nx, ny) != 1) break;
                px = nx; py = ny; moved = 1;
            }
            if (moved) world_actor_place(0, px, py, pf);
            lastResult = moved;
            return 1;
        }
        case C_KitHidePart: case C_KitShowPart: case C_KitSetAi: case C_KitTint:
            return 1; /* (hidden parts, AI modes and tints: the Windows engines only so far - the event goes on) */
        case C_PlaceCharacter:
        {
            const char *who = param(c, "Who");
            int actor = actor_for(r, who);
            if (actor < 0 && who[0]) for (int a = 1; a < world_actor_count(); a++) if (world_actor_character(a) == atoi(who)) { actor = a; break; }
            if (actor < 0) { lastResult = 0; return 1; }
            if (!strcmp(param(c, "Value"), "Remove it from the map")) { world_actor_remove(actor); schedules_follow(actor, -1); return 1; }
            if (!param(c, "X")[0] || !param(c, "Y")[0]) return 1;
            int wasGone = world_actor_gone(actor);
            world_actor_place(actor, atoi(param(c, "X")), atoi(param(c, "Y")), param(c, "Floor")[0] ? atoi(param(c, "Floor")) : 1);
            if (wasGone && !items_in_party(world_actor_character(actor))) schedules_change_behavior(actor, "Resume");
            return 1;
        }
        case C_TurnToFace:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor < 0) return 1;
            const char *t = param(c, "Towards");
            int facing = !strcmp(t, "North") ? 0 : !strcmp(t, "South") ? 4 : !strcmp(t, "East") ? 2 : !strcmp(t, "West") ? 6 : -1;
            if (facing >= 0 && world_u8()) facing = (facing + 7) & 7; /* Ultima 8: as seen on the screen (WorldOfSlot) */
            int other = !strcmp(t, "The main player") ? 0 : !strcmp(t, "Whoever set it off") ? (r->activator >= 0 ? r->activator : 0) : !strcmp(t, "Another character") ? actor_for(r, param(c, "Other")) : -1;
            if (facing < 0 && other >= 0)
            {
                double fx, fy, ox, oy;
                world_actor_pixel(actor, &fx, &fy); world_actor_pixel(other, &ox, &oy);
                facing = fabs(ox - fx) > fabs(oy - fy) ? (ox > fx ? 2 : 6) : (oy > fy ? 4 : 0);
            }
            if (facing >= 0) world_set_pose(actor, "Idle", facing);
            return 1;
        }
        case C_FollowCharacter:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor <= 0) return 1;
            if (!strcmp(param(c, "Value"), "Stop following")) { schedules_follow(actor, -1); return 1; }
            int leader = actor_for(r, param(c, "Other"));
            if (leader >= 0 && leader != actor) schedules_follow(actor, leader);
            return 1;
        }
        /* ---- Pets (GameTestWindow.Pets): Call Character, Order On A Target, Sniff And Lead ---- */
        case C_CallCharacter:
        {
            int who = actor_for(r, param(c, "Who"));
            if (who <= 0 || world_actor_gone(who) || vitals_dead(world_actor_character(who))) { lastResult = 0; return 1; }
            if (param(c, "SoundId")[0]) sound_play_ex(atoi(param(c, "SoundId")), -1, 0, OWNER_NONE, 1);
            schedules_release(who);
            int px, py, pf, wx, wy, wf;
            world_player_cell(&px, &py, &pf);
            double ax, ay;
            world_actor_pixel(who, &ax, &ay);
            if (!world_on_screen(ax, ay, 0))
            {
                /* from off the screen: just outside the view on the side it is on, on the main character's floor, then it walks in */
                int halfX = (int)ceil(SCREEN_W / 2.0 / world_tile_w()) + 1, halfY = (int)ceil(SCREEN_H / 2.0 / world_tile_h()) + 1;
                world_actor_cell(who, &wx, &wy, &wf);
                int dx = (wx > px) - (wx < px), dy = (wy > py) - (wy < py);
                if (!dx && !dy) dx = 1;
                int ex = px + dx * halfX, ey = py + dy * halfY;
                ex = ex < 0 ? 0 : ex > world_map_w() - 1 ? world_map_w() - 1 : ex;
                ey = ey < 0 ? 0 : ey > world_map_h() - 1 ? world_map_h() - 1 : ey;
                world_actor_place(who, ex, ey, pf);
            }
            char words[256]; snprintf(words, sizeof words, "%s", param(c, "Value"));
            char *w = words; while (*w == ' ') w++;
            size_t wl = strlen(w); while (wl && w[wl - 1] == ' ') w[--wl] = 0;
            if (*w) world_bark(who, w, 2500);
            cancel_actions_of(r, who);
            start_walk(r, who, px, py, 1);
            r->waiting = W_WALK;
            r->petFollowAfter = strcmp(param(c, "Follows"), "False") ? who : 0; /* follows once there (or once it gives up) */
            return 0;
        }
        case C_OrderOnTarget:
        {
            int who = actor_for(r, param(c, "Who"));
            if (who <= 0 || world_actor_gone(who) || vitals_dead(world_actor_character(who))) { lastResult = 0; return 1; }
            const char *order = param(c, "Order");
            r->pet = who; r->petPicked = 0;
            r->petOrder = !strcmp(order, "Attack") ? 1 : !strcmp(order, "Fetch") ? 2 : !strcmp(order, "Go to") ? 3 : 0;
            char prompt[160]; snprintf(prompt, sizeof prompt, "%s", param(c, "Prompt"));
            char *p = prompt; while (*p == ' ') p++;
            size_t pl = strlen(p); while (pl && p[pl - 1] == ' ') p[--pl] = 0;
            if (!*p) { snprintf(prompt, sizeof prompt, "%s: which one?", order); p = prompt; }
            gumps_choose_target(p, pet_target_chosen, r);
            r->waiting = W_PICK;
            return 0;
        }
        case C_SniffAndLead:
        {
            int who = actor_for(r, param(c, "Who")), gx, gy;
            if (who <= 0 || world_actor_gone(who) || vitals_dead(world_actor_character(who))) { lastResult = 0; return 1; }
            if (!scent_at(r, c, who, &gx, &gy))
            {
                char lost[160]; snprintf(lost, sizeof lost, "%s", param(c, "Lost"));
                char *l = lost; while (*l == ' ') l++;
                size_t ll = strlen(l); while (ll && l[ll - 1] == ' ') l[--ll] = 0;
                world_bark(who, *l ? l : "...", 2000);
                lastResult = 0;
                return 1;
            }
            r->sniffKeepFollowing = schedules_leader(who) == 0;
            if (schedules_leader(who) >= 0) schedules_follow(who, -1);
            schedules_release(who);
            cancel_actions_of(r, who);
            double waitCells = formula_number(c, "WaitCells"), seconds = formula_number(c, "Seconds");
            r->pet = who; r->sniffCmd = c; r->sniffAll = 0; r->sniffThink = 0; r->sniffWaiting = 0;
            r->sniffWaitCells = waitCells > 2 ? waitCells : 2;
            r->sniffGiveUp = (seconds > 5 ? seconds : 5) * 1000;
            r->walker = who;
            r->waiting = W_SNIFF;
            return 0;
        }
        case C_ChangeName:
        {
            int actor = actor_for(r, param(c, "Who"));
            cJSON *data = actor >= 0 ? character_data(world_actor_character(actor)) : NULL;
            if (data) cJSON_ReplaceItemInObject(data, "Name", cJSON_CreateString(value_text_of(formula(c, "Value"))));
            return 1;
        }
        case C_ChangeLook:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor < 0) return 1;
            if (!strcmp(param(c, "Own"), "True")) world_change_look(actor, -1);
            else { int other = actor_for(r, param(c, "Other")); if (other >= 0 && other != actor) world_change_look(actor, other); }
            return 1;
        }
        case C_SetAttackMode:
        {
            int actor = actor_for(r, param(c, "Who"));
            cJSON *data = actor >= 0 ? character_data(world_actor_character(actor)) : NULL;
            if (data && param(c, "Mode")[0]) cJSON_ReplaceItemInObject(data, "AttackModeRuntime", cJSON_CreateString(param(c, "Mode")));
            return 1;
        }
        case C_InputNumber:
        case C_InputText:
        case C_SelectItem:
        {
            /* the game waits for the answer (Enter: OK, Escape: cancel) */
            memset(&asking, 0, sizeof asking);
            asking.token = new_answer(r, "");
            asking.numbers = c->type == C_InputNumber;
            snprintf(asking.variable, sizeof asking.variable, "%s", param(c, "Variable"));
            if (c->type == C_SelectItem)
            {
                snprintf(asking.idVariable, sizeof asking.idVariable, "%s", param(c, "IdVariable"));
                prompt_ask(PROMPT_LIST, param(c, "Prompt"), "", 1, prompt_done, NULL);
                Item *all[128];
                int n = items_carried_all(world_actor_character(0), all, 128);
                for (int k = 0; k < n; k++) prompt_add_row(items_name(items_category(all[k]), items_item_id(all[k])), items_item_id(all[k]));
            }
            else
            {
                int longest = (int)formula_number(c, asking.numbers ? "Digits" : "Letters");
                const char *start = asking.numbers ? value_text_of(value_of_text(param(c, "Variable"))) : value_text_of(formula(c, "Start"));
                prompt_ask(asking.numbers ? PROMPT_NUMBER : PROMPT_TEXT, param(c, "Prompt"), start, longest, prompt_done, NULL);
            }
            r->waiting = W_DOLL; r->answerToken = asking.token;
            return 0;
        }
        case C_ChangeSelfBookContent:
        case C_ChangeExternalBookContent:
        {
            /* one frame's text on one page, only in play (the book's own words are never touched) */
            int book = -1;
            if (c->type == C_ChangeSelfBookContent) { if (!strncmp(r->owner, "itemdef:3:", 10)) book = atoi(r->owner + 10); }
            else if (param(c, "TargetBookId")[0]) book = atoi(param(c, "TargetBookId"));
            const char *text = param(c, "ReplacementText");
            if (book < 0 || !param(c, "PageIndex")[0] || !param(c, "FrameId")[0] || !text[0]) { lastResult = 0; return 1; }
            books_change_content(book, atoi(param(c, "PageIndex")), atoi(param(c, "FrameId")), text);
            return 1;
        }
        case C_ChangeBookSettings:
        {
            static const char *FIELDS[] = { "Name", "Weight", "Volume", "Price", "Destructible", "CanBeSold", "CanBeTraded", "CanBeDropped", "CanBePicked", "IsStackable", "AllowElevation" };
            int book = param(c, "TargetBookId")[0] ? atoi(param(c, "TargetBookId")) : -1, any = 0;
            for (int i = 0; book >= 0 && i < 11; i++)
            {
                char on[48], value[48];
                snprintf(on, sizeof on, "Override_%s", FIELDS[i]); snprintf(value, sizeof value, "Value_%s", FIELDS[i]);
                if (strcmp(param(c, on), "True")) continue;
                books_change_setting(book, FIELDS[i], param(c, value));
                any = 1;
            }
            lastResult = any;
            return 1;
        }
        case C_PlayVideo:
            if (u6_is_u5()) return 1; /* Ultima 5: no videos - passed over */
        {
            /* the commands after it wait till it ends, is skipped, or can't be played here */
            double volume = param(c, "Volume")[0] ? sc_strtod(param(c, "Volume"), NULL) / 100 : 1;
            int token = new_answer(r, "");
            if (!video_play(atoi(param(c, "VideoId")), strcmp(param(c, "Skippable"), "False") != 0, volume, video_done, (void *)(intptr_t)token))
            {
                answers[token - 1].used = 0;
                lastResult = 0;
                return 1;
            }
            if (!answers[token - 1].used) return 1; /* over already (it couldn't be played) */
            r->waiting = W_DOLL; r->answerToken = token;
            return 0;
        }
        case C_DriveVehicle: lastResult = vehicles_drive_command(atoi(param(c, "Vehicle"))); return 1;
        case C_StopDriving: lastResult = vehicles_stop_command(); return 1;
        case C_SetVehicleSpeed: lastResult = vehicles_speed_command(atoi(param(c, "Vehicle")), formula_number(c, "Speed")); return 1;
        case C_TravelVehicle:
        {
            /* off it goes; the event waits for it to get there unless told not to */
            int wait = strcmp(param(c, "Wait"), "False") != 0, token = wait ? new_answer(r, "") : 0;
            if (!vehicles_travel_command(atoi(param(c, "Vehicle")), atoi(param(c, "X")), atoi(param(c, "Y")), token))
            {
                if (token) answers[token - 1].used = 0;
                lastResult = 0;
                return 1;
            }
            if (wait) { r->waiting = W_DOLL; r->answerToken = token; return 0; }
            return 1;
        }
        case C_LearnSpell:
        case C_CastSpell:
        {
            int actor = actor_for(r, param(c, "Who"));
            char name[96];
            snprintf(name, sizeof name, "%s", value_text_of(formula(c, "Value")));
            char *s = name, *e;
            while (*s == ' ') s++;
            for (e = s + strlen(s); e > s && e[-1] == ' '; ) *--e = 0;
            if (actor < 0 || vitals_dead(world_actor_character(actor))) { lastResult = 0; return 1; }
            if (c->type == C_LearnSpell) { lastResult = magic_learn_spell(actor, s); return 1; }
            int other = param(c, "Other")[0] ? actor_for(r, param(c, "Other")) : -1;
            const char *who = param(c, "Who");
            lastResult = magic_cast_named(actor, s, other, r->doll ? r->doll : lastDoll, !who[0] || !strcmp(who, "Activator"));
            return 1;
        }
        case C_Resurrect:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (strcmp(param(c, "Value"), "Resurrect") != 0)
            {
                /* HealFully: hit points back to the most (Strength) */
                if (actor < 0 || vitals_dead(world_actor_character(actor))) { lastResult = 0; return 1; }
                vitals_heal_fully(world_actor_character(actor));
                return 1;
            }
            /* back from death: any character - the main character too (its By Death event raising it); where its body lies or at a spot */
            int id = actor >= 0 ? world_actor_character(actor) : atoi(param(c, "Who"));
            if (id == world_actor_character(0))
            {
                lastResult = vitals_resurrect_player();
                if (lastResult) { sound_stop_owner(OWNER_MUSIC); ambientPlaying = -2; } /* the map's own sound again */
            }
            else lastResult = vitals_resurrect(id);
            if (!lastResult) return 1;
            int raised = world_actor_by_character(id);
            if (!strcmp(param(c, "Where"), "At a spot") && param(c, "X")[0] && param(c, "Y")[0] && raised >= 0)
            {
                if (raised == 0) world_teleport(0, atoi(param(c, "X")), atoi(param(c, "Y"))); /* as Teleport moves the main character */
                world_actor_place(raised, atoi(param(c, "X")), atoi(param(c, "Y")), param(c, "Floor")[0] ? atoi(param(c, "Floor")) : 1);
            }
            if (!strcmp(param(c, "Health"), "This many hit points"))
            {
                int hp = (int)floor(formula_number(c, "HP") + 0.5), most = vitals_max_hp(id);
                vitals_set_hp(id, hp < 1 ? 1 : most > 0 && hp > most ? most : hp);
            }
            return 1;
        }
        case C_PlayPose:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor < 0) return 1;
            const char *pose = param(c, "Pose");
            if (!world_set_pose(actor, pose, world_direction_of(param(c, "Facing")))) { lastResult = 0; return 1; }
            if (strcmp(pose, "Sit") && strcmp(pose, "Sleeping") && world_seated(actor)) { world_stand_up(actor); world_set_pose(actor, pose, world_direction_of(param(c, "Facing"))); }
            begin_action(r, actor, A_POSE);
            double amount = 1;
            if (!parse_number(param(c, "Duration"), &amount) || amount < 0.01) amount = amount < 0.01 ? 0.01 : 1;
            const char *unit = param(c, "Unit");
            r->stage = 0; r->waitMinutes = 0;
            if (!strcmp(unit, "Seconds")) r->stageMs = amount * 1000;
            else if (!strcmp(unit, "Minutes") || !strcmp(unit, "Hours")) { r->waitFromMinute = total_minutes(); r->waitMinutes = (int)(strcmp(unit, "Hours") ? amount : amount * 60); r->stageMs = 1e30; }
            else r->stageMs = world_pose_length(actor, pose); /* until its animation has played once */
            return 0;
        }
        case C_CreateObject:
        {
            int category = category_of(param(c, "Category")), itemId = atoi(param(c, "ItemId"));
            int atSelf = !strcmp(param(c, "AtSelf"), "True"), cx = atoi(param(c, "X")), cy = atoi(param(c, "Y"));
            int f = param(c, "Floor")[0] ? atoi(param(c, "Floor")) : 1;
            if (atSelf) /* at this object's square (b845): the copy whose own event this is - even one just broken */
            {
                if (!r->ownerUid) return 1;
                int sc, si, sq, sn; world_thing_info(r->ownerUid, &sc, &si, &sq, &cx, &cy, &sn);
                f = world_thing_floor(r->ownerUid);
            }
            if (category < 0 || itemId < 0 || (!atSelf && !param(c, "X")[0])) return 1;
            int quantity = (int)formula_number(c, "Quantity");
            Item *gifts[100];
            int n = items_make_gifts(category, itemId, quantity > 0 ? quantity : 1, gifts, 100);
            for (int i = 0; i < n; i++)
            {
                int uid = world_thing_put(items_category(gifts[i]), items_item_id(gifts[i]), items_quantity(gifts[i]), cx, cy, f);
                if (uid >= 0) items_park(uid, gifts[i]); else items_free(gifts[i]);
            }
            return 1;
        }
        case C_DeleteObject:
        {
            int uid = thing_of(c);
            if (uid >= 0) { items_free(items_unpark(uid, -1, -1, 1)); world_thing_remove(uid); return 1; }
            if (!strcmp(param(c, "Thing"), "UsedItem") && events_used_where() == 1) /* the item used on it, carried: out of its things */
            {
                ItemPlace from;
                int category = items_category(usedItem), itemId = items_item_id(usedItem);
                if (items_detach(usedItem, &from)) { items_detach_done(&from, category, itemId); items_free(usedItem); usedItem = NULL; return 1; }
            }
            lastResult = 0;
            return 1;
        }
        case C_DeleteObjectSelf: /* the placed copy whose event this is */
            if (r->ownerUid > 0 && world_thing_there(r->ownerUid)) { items_free(items_unpark(r->ownerUid, -1, -1, 1)); world_thing_remove(r->ownerUid); }
            else lastResult = 0;
            return 1;
        case C_MoveObject:
        {
            int uid = thing_of(c);
            if (uid < 0 || !param(c, "ToX")[0]) { lastResult = 0; return 1; }
            world_thing_move(uid, atoi(param(c, "ToX")), atoi(param(c, "ToY")), param(c, "ToFloor")[0] ? atoi(param(c, "ToFloor")) : 1);
            return 1;
        }
        case C_ChangeObjectLook:
        {
            int uid = thing_of(c);
            if (uid < 0 || world_thing_object_id(uid) < 0) { lastResult = 0; return 1; }
            world_thing_look(uid, !strcmp(param(c, "Own"), "True") ? NULL : sprite_find(param(c, "SpriteGroup"), param(c, "SpriteName")));
            return 1;
        }
        case C_SetDoorState:
        {
            int uid = thing_of(c);
            if (uid < 0) { lastResult = 0; return 1; }
            if (world_thing_type(uid) == 3) world_door_set(uid, param(c, "Value"));
            else
            {
                /* a container on the map: its lock */
                int tc, ti, tq, tx, ty, tin;
                world_thing_info(uid, &tc, &ti, &tq, &tx, &ty, &tin);
                if (tc == CAT_CONTAINER && (!strcmp(param(c, "Value"), "Locked") || !strcmp(param(c, "Value"), "Unlocked")))
                {
                    Item *box = items_unpark(uid, tc, ti, tq);
                    items_set_locked(box, !strcmp(param(c, "Value"), "Locked"));
                    items_park(uid, box);
                }
            }
            return 1;
        }
        case C_CountItems:
        {
            int category = category_of(param(c, "Category")), itemId = atoi(param(c, "ItemId")), count = 0;
            if (category < 0) { lastResult = 0; return 1; }
            const char *where = param(c, "Where");
            if (!strcmp(where, "The whole party")) count = items_party_count_any(category, itemId);
            else if (!strcmp(where, "A container on the map"))
            {
                int uid = thing_of(c), tc, ti, tq, tx, ty, tin;
                if (uid < 0) { lastResult = 0; return 1; }
                world_thing_info(uid, &tc, &ti, &tq, &tx, &ty, &tin);
                Item *box = items_unpark(uid, tc, ti, tq);
                count = items_count_in(box, category, itemId);
                items_park(uid, box);
            }
            else { int actor = actor_for(r, param(c, "Who")); if (actor < 0) { lastResult = 0; return 1; } count = items_count_any(world_actor_character(actor), category, itemId); }
            set_named(param(c, "Variable"), value_number(count));
            return 1;
        }
        case C_SetContainerContents:
        {
            int uid = thing_of(c), tc, ti, tq, tx, ty, tin;
            if (uid < 0) { lastResult = 0; return 1; }
            world_thing_info(uid, &tc, &ti, &tq, &tx, &ty, &tin);
            if (tc != CAT_CONTAINER) { lastResult = 0; return 1; }
            Item *box = items_unpark(uid, tc, ti, tq);
            if (!strcmp(param(c, "Empty"), "True")) items_empty(box);
            int category = category_of(param(c, "Category")), itemId = atoi(param(c, "ItemId"));
            if (category >= 0 && itemId >= 0)
            {
                Item *gifts[100];
                int q = (int)formula_number(c, "Quantity"), n = items_make_gifts(category, itemId, q > 0 ? q : 1, gifts, 100);
                for (int i = 0; i < n; i++) items_put_in(box, gifts[i]);
            }
            items_park(uid, box);
            return 1;
        }
        case C_AttackObject:
        {
            int actor = actor_for(r, param(c, "Who")), uid = thing_of(c), tc, ti, tq, tx, ty, tin;
            if (actor < 0 || vitals_dead(world_actor_character(actor)) || uid < 0) { game_log("Attack Object: that thing isn't there."); lastResult = 0; return 1; }
            world_thing_info(uid, &tc, &ti, &tq, &tx, &ty, &tin);
            if (!combat_can_break(uid))
            {
                char line[200];
                snprintf(line, sizeof line, "\"%s\" can't be broken.", items_name(tc, ti));
                game_log(line);
                lastResult = 0;
                return 1;
            }
            begin_action(r, actor, A_ATTACK_THING);
            r->thing = uid; r->actX = tx; r->actY = ty;
            start_walk(r, actor, tx, ty, 1);
            return 0;
        }
        case C_OpenDoor: case C_PicklockDoor: case C_TakeFromContainer:
        {
            int actor = actor_for(r, param(c, "Who")), uid = thing_of(c);
            int wanted = c->type == C_TakeFromContainer ? 5 : 3, tc, ti, tq, tx, ty, tin;
            world_thing_info(uid, &tc, &ti, &tq, &tx, &ty, &tin);
            if (actor < 0 || uid < 0 || (wanted == 3 ? world_thing_type(uid) != 3 : tc != CAT_CONTAINER))
            {
                game_log(c->type == C_OpenDoor ? "Open Door: that door isn't there." : c->type == C_PicklockDoor ? "Picklock Door: that door isn't there." : "Pick Item From Container: that container isn't there.");
                lastResult = 0;
                return 1;
            }
            begin_action(r, actor, c->type == C_OpenDoor ? A_OPEN_DOOR : c->type == C_PicklockDoor ? A_PICKLOCK : A_TAKE);
            r->thing = uid; r->actX = tx; r->actY = ty;
            r->category = category_of(param(c, "Category")); r->itemId = param(c, "ItemId")[0] ? atoi(param(c, "ItemId")) : -1;
            r->quantity = atoi(param(c, "Quantity")) > 0 ? atoi(param(c, "Quantity")) : 1;
            start_walk(r, actor, tx, ty, 1);
            return 0;
        }
        case C_EquipItem: case C_UnequipItem:
        {
            int actor = actor_for(r, param(c, "Who")), category = category_of(param(c, "Category")), itemId = atoi(param(c, "ItemId"));
            if (actor < 0 || category < 0) { lastResult = 0; return 1; }
            Item *dropped[4];
            int n = 0, ok;
            if (c->type == C_EquipItem) ok = items_equip(world_actor_character(actor), category, itemId, dropped, &n);
            else { ok = items_unequip(world_actor_character(actor), category, itemId, dropped); n = ok && dropped[0] ? 1 : 0; }
            for (int i = 0; i < n; i++) put_down(dropped[i], actor, -1, -1); /* no room in a bag: at their feet */
            lastResult = ok;
            if (!ok) game_log(c->type == C_EquipItem ? "Equip: they haven't got it to ready." : "Unequip: they aren't wearing or holding it.");
            return 1;
        }
        case C_PlayAnimation:
        {
            const Sprite *s = sprite_find(param(c, "SpriteGroup"), param(c, "SpriteName"));
            if (!s || s->frameCount == 0) { game_log("Play Animation: there's no such sprite with frames."); lastResult = 0; return 1; }
            int follows = -1;
            if (!strcmp(param(c, "Where"), "Character")) { follows = actor_for(r, param(c, "Who")); if (follows < 0) { lastResult = 0; return 1; } }
            else if (!param(c, "X")[0] || !param(c, "Y")[0]) { lastResult = 0; return 1; }
            int id = world_effect_start(s, follows, atoi(param(c, "X")), atoi(param(c, "Y")));
            if (id < 0) return 1;
            double amount = 1;
            if (!parse_number(param(c, "Duration"), &amount) || amount < 0.01) amount = amount < 0.01 ? 0.01 : 1;
            const char *unit = param(c, "Unit");
            /* Lasting: real seconds, game minutes / hours, or so many times through */
            begin_action(r, -1000, A_EFFECT);
            r->effect = id; r->waitMinutes = 0;
            if (!strcmp(unit, "Seconds")) r->stageMs = amount * 1000;
            else if (!strcmp(unit, "Minutes") || !strcmp(unit, "Hours")) { r->waitFromMinute = total_minutes(); r->waitMinutes = (int)(strcmp(unit, "Hours") ? amount : amount * 60); r->stageMs = 1e30; }
            else r->stageMs = s->totalMs * (amount < 1 ? 1 : (int)(amount + 0.5));
            if (!strcmp(param(c, "Wait"), "False"))
            {
                /* not waited for: it plays on by itself */
                for (int k = 0; k < MAX_EFFECT_TIMERS; k++) if (!effectTimers[k].used) { effectTimers[k] = (EffectTimer){ 1, id, r->stageMs, r->waitMinutes, r->waitFromMinute }; break; }
                r->waiting = W_NONE; r->act = 0;
                return 1;
            }
            return 0;
        }
        case C_ChangeTile:
        {
            if (!param(c, "X")[0] || !param(c, "Y")[0]) return 1;
            world_set_tile(atoi(param(c, "X")), atoi(param(c, "Y")), param(c, "Floor")[0] ? atoi(param(c, "Floor")) : 1, (int)formula_number(c, "TileIndex"));
            return 1;
        }
        case C_ShakeScreen:
        {
            int intensity = param(c, "Intensity")[0] ? atoi(param(c, "Intensity")) : 5;
            double seconds = 1;
            if (!parse_number(param(c, "DurationSeconds"), &seconds)) seconds = 1;
            screen_shake(intensity, seconds);
            return 1;
        }
        case C_Shop: /* the merchant's talk, goods and haggling (shop.c); the event waits till the player leaves */
        {
            cJSON *json = cJSON_Parse(param(c, "Shop"));
            if (!json) { lastResult = 0; return 1; }
            const char *who = cJSON_GetStringValue(cJSON_GetObjectItem(json, "SpeakerId")) ? cJSON_GetStringValue(cJSON_GetObjectItem(json, "SpeakerId")) : "Self";
            int speaker = !strcmp(who, "Self") ? (r->activator >= 0 ? r->activator : 0) : !strcmp(who, "Player") ? 0 : !who[0] ? -1 : world_actor_by_character(atoi(who));
            cJSON_Delete(json);
            r->waiting = W_READ;
            shop_open(c->params, speaker, read_done, r);
            return 0;
        }
        case C_LearnLanguage: /* Learn / Forget Language: into its "KnownLanguages" (saved with it) */
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor < 0 || !param(c, "Language")[0]) return 1;
            magic_learn_language(actor, atoi(param(c, "Language")), strcmp(param(c, "Value"), "Forget") != 0);
            return 1;
        }
        case C_Earthquake:
        {
            /* EarthquakeCommand: the view shaken (Exult: up to 4 px each way every 100 ms), its sound once; the party falls and
               gets up again till it's over (the controls taken), the game's own characters untouched */
            double seconds = formula_number(c, "Seconds");
            if (seconds < 0.1) seconds = 0.1;
            screen_shake(4, seconds);
            if (param(c, "SoundId")[0]) sound_play(atoi(param(c, "SoundId")));
            if (strcmp(param(c, "Falls"), "False") != 0) { quakeMs = seconds * 1000; quakeFlipMs = 0; quakeDown = 0; world_walk_cancel(0); world_keys_let_go(); }
            if (strcmp(param(c, "Wait"), "False") != 0) { r->waiting = W_TIMER; r->timerMs = seconds * 1000; r->waitMinutes = 0; return 0; }
            return 1;
        }
        case C_FlashScreen: screen_flash(screen_parse_colour(param(c, "Color"), 0xFFFFFF), formula_number(c, "Seconds")); return 1;
        case C_FadeScreen:
        {
            double seconds = formula_number(c, "Seconds");
            double total = screen_fade(screen_parse_colour(param(c, "Color"), 0), strcmp(param(c, "Value"), "In") != 0, seconds > 0 ? seconds : 0);
            if (total <= 0) return 1;
            r->camera = 0; r->screenMs = 0; r->screenTotal = total;
            r->waiting = W_SCREEN; /* the event waits till the fade is done */
            return 0;
        }
        case C_MoveCamera:
        {
            int back = !strcmp(param(c, "Value"), "Back to the player");
            double fx, fy, tx, ty;
            world_camera_center(&fx, &fy);
            if (back) { int px, py, f; world_actor_cell(0, &px, &py, &f); world_actor_pixel(0, &tx, &ty); }
            else { if (!param(c, "X")[0] || !param(c, "Y")[0]) return 1; tx = atoi(param(c, "X")) * world_tile_w() + world_tile_w() / 2.0; ty = atoi(param(c, "Y")) * world_tile_h() + world_tile_h() / 2.0; }
            world_camera_follow(0);
            double seconds = formula_number(c, "Seconds");
            if (seconds <= 0) { world_camera_hold(!back, tx, ty); return 1; }
            r->camera = 1; r->cameraBack = back; r->camFromX = fx; r->camFromY = fy; r->camToX = tx; r->camToY = ty;
            r->screenMs = 0; r->screenTotal = seconds * 1000;
            r->waiting = W_SCREEN;
            return 0;
        }
        case C_CameraFollow:
        {
            int actor = actor_for(r, param(c, "Who"));
            world_camera_follow(actor > 0 ? actor : 0);
            return 1;
        }
        case C_ShowPicture:
        {
            const Sprite *s = sprite_find(param(c, "SpriteGroup"), param(c, "SpriteName"));
            if (!s) return 1;
            screen_show_picture((int)formula_number(c, "Number"), s, formula_number(c, "X"), formula_number(c, "Y"), formula_number(c, "Opacity") / 100.0, screenNow);
            return 1;
        }
        case C_ErasePicture: screen_erase_picture((int)formula_number(c, "Number")); return 1;
        case C_ChangeWeather:
        {
            static const char *KINDS[] = { "Clear", "Rain", "Snow", "Hail", "Storm" };
            int k = -1;
            for (int i = 0; i < 5; i++) if (!strcmp(param(c, "Kind"), KINDS[i])) k = i;
            if (k < 0) return 1;
            const char *cl = param(c, "Clouds");
            weather_change(k, param(c, "Intensity")[0] ? atoi(param(c, "Intensity")) : 50, !strcmp(cl, "True") ? 1 : !strcmp(cl, "False") ? 0 : -1);
            return 1;
        }
        case C_PlaySound:
        {
            double volume = -1;
            if (parse_number(param(c, "Volume"), &volume)) volume = volume < 0 ? 0 : volume > 1 ? 1 : volume;
            else volume = -1;
            sound_play_ex(atoi(param(c, "SoundResourceId")), volume, !strcmp(param(c, "Loop"), "True"), OWNER_NONE, 1);
            return 1;
        }
        case C_StopSound:
            if (!strcmp(param(c, "SoundResourceId"), "All")) sound_stop_all();
            else sound_stop_id(atoi(param(c, "SoundResourceId")));
            return 1;
        case C_PlayMusic:
        {
            double volume = -1;
            if (!parse_number(param(c, "Volume"), &volume)) volume = -1;
            sound_stop_owner(OWNER_MUSIC); /* one piece of event music at a time */
            sound_play_ex(atoi(param(c, "MusicResourceId")), volume, !strcmp(param(c, "Loop"), "True"), OWNER_MUSIC, 1);
            return 1;
        }
        case C_StopMusic:
        {
            double s = formula_number(c, "Seconds");
            sound_fade(OWNER_MUSIC, s > 0 ? s : 0, 0);
            return 1;
        }
        case C_FadeMusicIn:
        {
            int id = atoi(param(c, "SoundId"));
            double s = formula_number(c, "Seconds");
            sound_stop_owner(OWNER_MUSIC);
            if (sound_play_ex(id, -1, !strcmp(param(c, "Loop"), "True"), OWNER_MUSIC, 0)) sound_fade(OWNER_MUSIC, s > 0.05 ? s : 0.05, 1);
            return 1;
        }
        case C_SetVolume: sound_set_volumes(formula_number(c, "Music") / 100.0, formula_number(c, "Sounds") / 100.0); return 1;
        case C_ResumeMapMusic: sound_stop_owner(OWNER_MUSIC); ambientPlaying = -2; return 1;
        case C_Stand:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor >= 0) world_stand_up(actor);
            return 1;
        }
        case C_SleepOnBed:
        {
            /* "Under": the bed the running event's object is (or lies on, a cover); else the nearest */
            int bed = 0;
            if (strcmp(param(c, "Which"), "Nearest") != 0 && r->ownerUid)
            {
                bed = world_thing_type(r->ownerUid) == 8 ? r->ownerUid : world_bed_under_cover(r->ownerUid);
            }
            if (!bed) bed = world_nearest_bed();
            if (!bed) { game_log("Sleep On Bed: there's no bed."); return 1; }
            world_player_sit(bed);
            return 1;
        }
        case C_Sit:
        {
            int actor = actor_for(r, param(c, "Who")), x = atoi(param(c, "X")), y = atoi(param(c, "Y")), a1, a2;
            char kind[16], cat[16];
            int uid = thing_is_self(c) ? thing_self() : thing_is_var(c) ? thing_from_var(c) : sscanf_like(param(c, "Thing"), kind, cat, &a1, &a2) && !strcmp(kind, "Object") ? world_find_object(a1, a2, x, y) : -1;
            if (actor < 0) return 1;
            if (uid < 0 || world_thing_type(uid) != 7) { game_log("Sit: that chair isn't there."); return 1; }
            begin_action(r, actor, A_SIT);
            r->thing = uid; r->tries = 0; r->stageMs = 0;
            return 0;
        }
        case C_ChangeBehavior:
        {
            const char *who = param(c, "CharacterId");
            int actor = actor_for(r, who[0] ? who : "Activator");
            if (actor > 0 && actor < 256) heldBy[actor] = 0; /* told what to do now: no longer waiting for its event to end */
            if (actor > 0) schedules_change_behavior(actor, param(c, "Behavior"));
            return 1;
        }
        case C_ApplyPaletteColor:
        {
            int percent = atoi(param(c, "OpacityPercent"));
            if (!param(c, "OpacityPercent")[0]) percent = 40;
            lighting_palette(param(c, "Hex"), percent / 100.0);
            return 1;
        }
        case C_SetTime:
        {
            int amount = (int)floor(formula_number(c, "Hour") + 0.5), minutes;
            const char *how = param(c, "Value");
            if (!strcmp(how, "Advance by minutes")) minutes = amount > 0 ? amount : 0;
            else if (!strcmp(how, "Advance by hours")) minutes = (amount > 0 ? amount : 0) * 60;
            else
            {
                int h = amount < 0 ? 0 : amount > 23 ? 23 : amount, m = (int)formula_number(c, "Minute");
                m = m < 0 ? 0 : m > 59 ? 59 : m;
                minutes = (((h * 60 + m) - (clockHour * 60 + clockMinute)) % 1440 + 1440) % 1440; /* forward to that time of day */
            }
            if (minutes > 0) clock_advance_minutes(minutes);
            return 1;
        }
        case C_ControlSelfSwitch:
        {
            char key[64], letter[8];
            const char *l = param(c, "Letter");
            while (*l == ' ') l++;
            snprintf(letter, sizeof letter, "%c", *l ? (char)((*l >= 'a' && *l <= 'z') ? *l - 32 : *l) : 'A');
            snprintf(key, sizeof key, "%s|%s", r->owner, letter);
            script_set_self_switch(key, strcmp(param(c, "Value"), "Off") != 0);
            return 1;
        }
        case C_GetGameData:
            get_game_data(r, c);
            return 1;
        case C_RemoveItem:
        {
            int category = category_of(param(c, "Category")), itemId = atoi(param(c, "ItemId"));
            int wanted = (int)formula_number(c, "Quantity");
            if (category < 0) return 1;
            if (wanted < 1) wanted = 1;
            int left = wanted;
            Item *taken[100];
            for (int a = 0; a < world_actor_count() && left > 0; a++)
            {
                int id = world_actor_character(a);
                if (strcmp(param(c, "FromParty"), "True") == 0 ? !items_in_party(id) : a != actor_for(r, param(c, "Who"))) continue;
                while (left > 0)
                {
                    int have = items_count(id, category, itemId);
                    if (have <= 0) break;
                    int n, take = have < left ? have : left;
                    if (!items_take(id, category, itemId, take, taken, 100, &n)) break;
                    for (int k = 0; k < n; k++) items_free(taken[k]);
                    left -= take;
                }
            }
            return 1;
        }
        case C_U6EnterCave:
            /* Enter Cave (U6GameWindow.Cave.cs - Nuvie's U6UseCode::enter_dungeon): only the leader goes in by stepping on the mouth
               (anyone else walks over it), not in solo mode; the cave's name said (by a party member, if in the party and alive);
               then the party is there - Change Map, no fade */
            if (r->byStepping && r->activator > 0) { lastResult = 1; return 1; }
            if (u6_solo_on()) { u6_say(u6_word("NotInSolo")); lastResult = 0; return 1; }
            {
                char words[600]; snprintf(words, sizeof words, "%s", param(c, "Name"));
                char *w = words; while (*w == ' ') w++;
                if (*w)
                {
                    if (strcmp(param(c, "BySomeone"), "True")) u6_say(w);
                    else
                    {
                        const char *sp = param(c, "Speaker");
                        int actor = !strcmp(sp, "Player") || !sp[0] ? 0 : world_actor_by_character(atoi(sp));
                        if (actor >= 0 && (actor == 0 || items_in_party(world_actor_character(actor))) && !vitals_dead(world_actor_character(actor)))
                        { char line[700]; snprintf(line, sizeof line, "%s: \"%s\"", world_actor_name(actor), w); u6_say(line); }
                    }
                }
            }
            /* fall through: Change Map, no fade */
        case C_ChangeMap:
        {
            /* to another world (Maps tab): the party goes there as a loaded game does; this event goes no further */
            int world = atoi(param(c, "World")), fade = c->type == C_ChangeMap && !strcmp(param(c, "Fade"), "True");
            int hasSpot = param(c, "X")[0] && param(c, "Y")[0], x = atoi(param(c, "X")), y = atoi(param(c, "Y"));
            int floorOf = param(c, "Floor")[0] ? atoi(param(c, "Floor")) : 1;
            if (world > 0 && world != num(get(get((cJSON *)world_json(), "Project"), "Map"), "Id", 0))
            {
                if (!world_exists(world)) { snprintf(text, sizeof text, "Change Map: there's no world #%d any more (Maps tab).", world); game_log(text); lastResult = 0; return 1; }
                worldTrip = (WorldTrip){ 1, world, hasSpot, x, y, floorOf, fade ? 400 : 0 };
                if (fade) screen_fade(0, 1, 0.4);
                r->waiting = W_DOLL; r->answerToken = 0; /* never goes on: the game is rebuilt there */
                return 0;
            }
            if (!hasSpot || x < 0 || y < 0 || x >= world_map_w() || y >= world_map_h()) { lastResult = 0; return 1; }
            if (!fade) { arrive_at(x, y, floorOf); return 1; }
            /* fading: out, there, in - the event waits for all of it */
            arrival = (Arrival){ 1, x, y, floorOf, 400 };
            screen_fade(0, 1, 0.4);
            r->camera = 0; r->screenMs = 0; r->screenTotal = 800;
            r->waiting = W_SCREEN;
            return 0;
        }
        case C_Teleport:
        {
            /* TeleportEventCommand: on a floor of this map, or (the main character, with the party) to another map as Change Map */
            int world = atoi(param(c, "World")), x = atoi(param(c, "X")), y = atoi(param(c, "Y"));
            int onFloor = param(c, "Floor")[0] ? atoi(param(c, "Floor")) : 0;
            if (world > 0 && world != num(get(get((cJSON *)world_json(), "Project"), "Map"), "Id", 0))
            {
                if (!world_exists(world)) { lastResult = 0; return 1; }
                worldTrip = (WorldTrip){ 1, world, 1, x, y, onFloor ? onFloor : 1, 0 };
                r->waiting = W_DOLL; r->answerToken = 0; /* never goes on: the game is rebuilt there */
                return 0;
            }
            int actor = actor_for(r, param(c, "Who"));
            if (actor >= 0)
            {
                if (onFloor && actor > 0) world_actor_place(actor, x, y, onFloor);
                else if (onFloor) { world_teleport(actor, x, y); world_actor_place(0, x, y, onFloor); }
                else world_teleport(actor, x, y);
            }
            return 1;
        }
        case C_ChangePose:
        {
            int actor = actor_for(r, param(c, "Who"));
            if (actor >= 0 && !world_set_pose(actor, param(c, "Pose"), world_direction_of(param(c, "Facing"))))
            {
                snprintf(text, sizeof text, "Change Pose: there's no pose \"%s\".", param(c, "Pose"));
                game_log(text);
            }
            return 1;
        }
        /* ---- GameTestWindow.Toughness: Feign Death, Withstand Death, Changeling, things in an area, bags, charges, Hurt In Area ---- */
        case C_FeignDeath:
        {
            int who = actor_for(r, param(c, "Who"));
            lastResult = who >= 0 && vitals_feign_death(world_actor_character(who), formula_number(c, "Seconds"), param(c, "SoundId")[0] ? atoi(param(c, "SoundId")) : -1);
            return 1;
        }
        case C_WithstandDeath:
        {
            int who = actor_for(r, param(c, "Who"));
            lastResult = who >= 0 && vitals_withstand_death(world_actor_character(who), strcmp(param(c, "Value"), "Take it away") != 0);
            return 1;
        }
        case C_Changeling:
        {
            int who = actor_for(r, param(c, "Who")), other = actor_for(r, param(c, "Other"));
            if (who <= 0 || other < 0 || other == who || vitals_dead(world_actor_character(who)) || changelingCount >= 16) { lastResult = 0; return 1; }
            int hp = 0; vitals_hp(world_actor_character(who), &hp);
            double cells = formula_number(c, "Cells");
            changelings[changelingCount++] = (Changeling){ who, hp, cells > 1 ? cells : 1, strcmp(param(c, "Attacks"), "False") != 0 };
            world_change_look(who, other);
            world_set_pose(who, "Idle", -1);
            return 1;
        }
        case C_FindObjectsInArea: case C_DeleteObjectsInArea:
        {
            int cx, cy, cf;
            if (!area_centre(r, c, &cx, &cy, &cf)) { lastResult = 0; return 1; }
            int category = category_of(param(c, "Category")), itemId = param(c, "ItemId")[0] ? atoi(param(c, "ItemId")) : -1;
            int cells = (int)formula_number(c, "Cells"); if (cells < 0) cells = 0;
            static int uids[512], counts[512];
            int n = things_in_area(cx, cy, cf, cells, category, itemId, !strcmp(param(c, "OnlyLit"), "True"), uids, counts, 512);
            if (c->type == C_FindObjectsInArea)
            {
                int total = 0; for (int i = 0; i < n; i++) total += counts[i];
                set_var(param(c, "Variable"), total);
                return 1;
            }
            int most = (int)formula_number(c, "Most");
            if (most > 0 && n > most) n = most;
            for (int i = 0; i < n; i++) world_thing_remove(uids[i]);
            lastResult = n > 0;
            return 1;
        }
        case C_ItemsInside:
        {
            int who = actor_for(r, param(c, "Who"));
            if (who < 0) { lastResult = 0; return 1; }
            char name[96]; snprintf(name, sizeof name, "%s", param(c, "BagName"));
            char *nm = name; while (*nm == ' ') nm++;
            size_t nl = strlen(nm); while (nl && nm[nl - 1] == ' ') nm[--nl] = 0;
            Item *bag = items_carried_named(world_actor_character(who), nm);
            if (!bag) { set_var(param(c, "Variable"), 0); lastResult = 0; return 1; }
            int category = category_of(param(c, "Category")), itemId = param(c, "ItemId")[0] ? atoi(param(c, "ItemId")) : -1;
            set_var(param(c, "Variable"), items_inside(bag, category, itemId, 0));
            if (!strcmp(param(c, "Remove"), "True")) items_inside(bag, category, itemId, 1);
            return 1;
        }
        case C_ItemCharges:
        {
            int who = actor_for(r, param(c, "Who"));
            Item *it = who >= 0 ? items_carried_kind(world_actor_character(who), category_of(param(c, "Category")), atoi(param(c, "ItemId"))) : NULL;
            if (!it) { lastResult = 0; return 1; }
            int amount = (int)formula_number(c, "Amount");
            if (!strcmp(param(c, "Operation"), "Set")) items_set_charges_now(it, amount);
            else if (!strcmp(param(c, "Operation"), "Add")) items_set_charges_now(it, items_charges_now(it) + amount);
            if (param(c, "Variable")[0]) set_var(param(c, "Variable"), items_charges_now(it));
            return 1;
        }
        case C_CurseItem: case C_LiftCurse: case C_IsItemCursed: case C_EnchantItem: case C_RemoveEnchantments: case C_GetMagicBonus:
        {
            int who = actor_for(r, param(c, "Who")), id = who >= 0 ? world_actor_character(who) : -1;
            if (id < 0) { lastResult = 0; return 1; }
            Item *t[64];
            int n = c->type == C_GetMagicBonus ? 0 : magic_targets(c, id, t, 64), count = 0;
            switch (c->type)
            {
                case C_CurseItem: for (int i = 0; i < n; i++) items_set_cursed(t[i], 1); lastResult = n > 0; break;
                case C_LiftCurse:
                    for (int i = 0; i < n; i++)
                    {
                        if (items_cursed(t[i])) count++;
                        items_set_cursed(t[i], 0);
                        if (!strcmp(param(c, "Unequip"), "True") && !vitals_dead(id)) { Item *out = items_take_off(id, t[i]); if (out) put_down(out, who, -1, -1); }
                    }
                    magic_reconcile(id);
                    lastResult = count > 0;
                    break;
                case C_IsItemCursed:
                    for (int i = 0; i < n; i++) if (items_cursed(t[i])) count++;
                    if (strncmp(param(c, "Which"), "Everything", 10) && count > 1) count = 1;
                    if (param(c, "Variable")[0]) set_var(param(c, "Variable"), count);
                    break;
                case C_EnchantItem:
                {
                    int statId, kind = magic_kind_of(c, &statId);
                    if (kind < 0) { char line[160]; snprintf(line, sizeof line, "Enchant Item: there is no stat named \"%s\" (Stat Editor).", param(c, "StatName")); game_log(line); lastResult = 0; break; }
                    int amount = (int)formula_number(c, "Amount");
                    for (int i = 0; i < n; i++) items_enchant(t[i], kind, statId, amount);
                    magic_reconcile(id);
                    lastResult = n > 0;
                    break;
                }
                case C_RemoveEnchantments:
                    for (int i = 0; i < n; i++) { if (items_enchant_count(t[i])) count++; items_clear_enchants(t[i]); }
                    magic_reconcile(id);
                    lastResult = count > 0;
                    break;
                case C_GetMagicBonus:
                {
                    int statId, kind = magic_kind_of(c, &statId);
                    if (kind < 0) { lastResult = 0; break; }
                    int total = kind == MB_REACH ? items_reach(id) : items_magic_total(id, kind, statId);
                    if (param(c, "Variable")[0]) set_var(param(c, "Variable"), total);
                    break;
                }
            }
            return 1;
        }
        case C_FindThing:
        {
            /* GameTestWindow.FindThing.cs: a body, the nearest of an item, the thing at a spot - its handle into the variable */
            const char *find = param(c, "Find");
            int found = -1, cat = category_of(param(c, "Category")), itemId = param(c, "ItemId")[0] ? atoi(param(c, "ItemId")) : -1;
            int sx = atoi(param(c, "AtX")), sy = atoi(param(c, "AtY")), sf = param(c, "AtFloor")[0] ? atoi(param(c, "AtFloor")) : 1;
            if (!strncmp(find, "The body", 8))
            {
                int actor = actor_for(r, param(c, "Who"));
                int id = actor >= 0 ? world_actor_character(actor) : atoi(param(c, "Who"));
                int body = id >= 0 ? world_body_of(id) : 0;
                found = body > 0 ? body : -1;
            }
            else if (!strncmp(find, "The nearest of an item to someone", 33))
            {
                int actor = actor_for(r, param(c, "Who")), x, y, f;
                if (actor >= 0 && cat >= 0 && itemId >= 0) { world_actor_cell(actor, &x, &y, &f); found = world_find_nearest(cat, itemId, x, y, f); }
            }
            else if (!strncmp(find, "The nearest of an item to a spot", 32))
            {
                if (cat >= 0 && itemId >= 0) found = world_find_nearest(cat, itemId, sx, sy, sf);
            }
            else found = world_thing_on_top(sx, sy, sf);
            if (param(c, "Variable")[0]) set_var(param(c, "Variable"), found >= 0 ? world_thing_handle(found) : -1);
            lastResult = found >= 0;
            return 1;
        }
        case C_ThingInfo:
        {
            int uid = world_thing_by_handle((int)floor(formula_number(c, "Value") + 0.5));
            int tc = -1, ti = -1, tq, tx = -1, ty = -1, tin;
            if (uid >= 0) world_thing_info(uid, &tc, &ti, &tq, &tx, &ty, &tin);
            if (param(c, "XVariable")[0]) set_var(param(c, "XVariable"), uid >= 0 ? tx : -1);
            if (param(c, "YVariable")[0]) set_var(param(c, "YVariable"), uid >= 0 ? ty : -1);
            if (param(c, "FloorVariable")[0]) set_var(param(c, "FloorVariable"), uid >= 0 ? world_floor_of_lift(world_thing_z(uid)) : -1);
            if (param(c, "NameVariable")[0])
            {
                char name[96] = "";
                if (uid >= 0 && tc == CAT_CONTAINER && ti <= -1000) snprintf(name, sizeof name, "body of %s", str(character_data(-1000 - ti), "Name"));
                else if (uid >= 0) snprintf(name, sizeof name, "%s", items_name(tc, ti));
                script_set(param(c, "NameVariable"), value_text(name));
            }
            lastResult = uid >= 0;
            return 1;
        }
        case C_GetEquippedItem:
        {
            int who = actor_for(r, param(c, "Who")), id = who >= 0 ? world_actor_character(who) : -1, slot = -1;
            for (int s = 0; s < 15; s++) if (!strcmp(param(c, "Slot"), SLOT_NAME[s])) slot = s;
            if (id < 0 || slot < 0) { lastResult = 0; return 1; }
            Item *it = items_in_slot(id, slot);
            if (param(c, "Variable")[0]) set_var(param(c, "Variable"), it ? items_item_id(it) : -1);
            if (param(c, "NameVariable")[0]) script_set(param(c, "NameVariable"), value_text(it ? items_name(items_category(it), items_item_id(it)) : ""));
            lastResult = it != NULL;
            return 1;
        }
        case C_CombineItems:
        {
            int who = actor_for(r, param(c, "Who")), id = who >= 0 ? world_actor_character(who) : -1;
            if (id < 0 || vitals_dead(id)) { lastResult = 0; return 1; }
            int c1 = category_of(param(c, "Category")), i1 = param(c, "ItemId")[0] ? atoi(param(c, "ItemId")) : -1;
            int c2 = category_of(param(c, "Category2")), i2 = param(c, "ItemId2")[0] ? atoi(param(c, "ItemId2")) : -1;
            int c3 = category_of(param(c, "Category3")), i3 = param(c, "ItemId3")[0] ? atoi(param(c, "ItemId3")) : -1;
            if (c1 < 0 || c2 < 0 || c3 < 0 || i1 < 0 || i2 < 0 || i3 < 0) { lastResult = 0; return 1; }
            int q1 = (int)formula_number(c, "Quantity"), q2 = (int)formula_number(c, "Quantity2"), q3 = (int)formula_number(c, "Quantity3");
            if (q1 < 1) q1 = 1;
            if (q2 < 1) q2 = 1;
            if (q3 < 1) q3 = 1;
            int same = c1 == c2 && i1 == i2;
            int enough = same ? items_count_free(id, c1, i1) >= q1 + q2 : items_count_free(id, c1, i1) >= q1 && items_count_free(id, c2, i2) >= q2;
            if (!enough) { say_line(r, c, "Missing", who); lastResult = 0; return 1; }
            static Item *out[256];
            int taken = 0;
            items_take(id, c1, i1, same ? q1 + q2 : q1, out, 256, &taken);
            for (int i = 0; i < taken; i++) items_free(out[i]);
            if (!same) { taken = 0; items_take(id, c2, i2, q2, out, 256, &taken); for (int i = 0; i < taken; i++) items_free(out[i]); }
            int made = items_make_gifts(c3, i3, q3, out, 256);
            for (int i = 0; i < made; i++) if (!items_give_to(id, out[i])) put_down(out[i], who, -1, -1);
            lastResult = 1;
            return 1;
        }
        case C_HurtInArea:
        {
            int cx, cy, cf;
            if (!area_centre(r, c, &cx, &cy, &cf)) { lastResult = 0; return 1; }
            int cells = (int)formula_number(c, "Cells"), amount = (int)formula_number(c, "Amount"), type = damage_type_of(param(c, "DamageType"));
            if (cells < 0) cells = 0;
            int by = param(c, "Who")[0] ? actor_for(r, param(c, "Who")) : -1, struck = 0;
            const char *affects = param(c, "Affects");
            char cause[96];
            if (by >= 0) snprintf(cause, sizeof cause, "struck by %s", world_actor_name(by)); else snprintf(cause, sizeof cause, "an event");
            for (int a = 0; a < world_actor_count(); a++)
            {
                int id = world_actor_character(a), x, y, f;
                if (a == by || id < 0 || world_actor_gone(a) || vitals_dead(id)) continue;
                world_actor_cell(a, &x, &y, &f);
                if (f != cf || abs(x - cx) > cells || abs(y - cy) > cells) continue;
                if (!strcmp(affects, "Enemies of Who") && !(by >= 0 && combat_would_attack(a, by))) continue;
                if (!strcmp(affects, "Only those with a rule for this type") && !has_damage_rule(id, type)) continue;
                struck++;
                vitals_hit_type(type);
                vitals_damage_allowed(id, vitals_after_response(id, amount, type), cause);
                vitals_hit_type(0);
                if (by >= 0 && vitals_dead(id) && exp_of(id) > 0) combat_gain_experience(by, exp_of(id)); /* AwardKill: its Exp to the killer */
            }
            lastResult = struck > 0;
            return 1;
        }
        case C_LightSource:
        {
            /* GameTestWindow.LightCommand: this object (whose event runs - also from its paperdoll) or a thing on the map: light it, put it out,
               burn it out, make it fresh, its minutes left (set / read), read lit or burnt out */
            int uid = 0; Item *it = NULL;
            if (!strcmp(param(c, "Which"), "A thing on the map (below)")) uid = thing_of(c);
            else if (r->ownerUid > 0) uid = r->ownerUid;
            else { void *doll = r->doll ? r->doll : lastDoll; int dollUid = 0; if (doll) it = items_find_doll(doll, &dollUid); if (!it) uid = dollUid; }
            int objectId = it ? (items_category(it) == 4 ? items_item_id(it) : -1) : uid > 0 ? world_thing_object_id(uid) : -1;
            cJSON *obj = NULL, *o;
            cJSON_ArrayForEach(o, objectsJson) if (num(o, "Id", -2) == objectId) obj = o;
            if (!obj || num(obj, "Type", -1) != 4) { game_log("Light Source: that isn't a Light Source object (Object Editor > Type)."); lastResult = 0; return 1; }
            int lit, spent; double left;
            if (it) items_light_state(it, &lit, &spent, &left); else world_light_state(uid, &lit, &spent, &left);
            cJSON *light = get(obj, "Light");
            double burn = num(light, "BurnMinutes", 0);
            const char *doing = param(c, "Do");
            if (!strcmp(doing, "Light or put out (switch)")) doing = lit ? "Put it out" : "Light it";
            int on = lit, burnt = spent; double minutes = left, set = 0;
            if (!strcmp(doing, "Light it")) { if (spent || lit) return 1; on = 1; burnt = 0; minutes = burn > 0 && left < 0 ? burn : left; set = 1; }
            else if (!strcmp(doing, "Put it out")) { if (!lit) return 1; if (!it) { use_put_out_light(uid, obj, 1); return 1; } on = 0; set = 1; }
            else if (!strncmp(doing, "Burn it out", 11)) { on = 0; burnt = 1; set = 1; }
            else if (!strncmp(doing, "Make it fresh", 13)) { burnt = 0; minutes = burn > 0 ? burn : -1; set = 1; }
            else if (!strcmp(doing, "Set its minutes left")) { double m = formula_number(c, "Minutes"); minutes = m > 0 ? m : 0; set = 1; }
            else if (!strcmp(doing, "Read its minutes left")) set_var(param(c, "Variable"), left < 0 ? burn : left);
            else if (!strcmp(doing, "Read: lit (1) or not (0)")) set_var(param(c, "Variable"), lit ? 1 : 0);
            else if (!strcmp(doing, "Read: burnt out (1) or not (0)")) set_var(param(c, "Variable"), spent ? 1 : 0);
            if (set)
            {
                if (it) items_set_light_state(it, on, burnt, minutes); else world_set_light_state(uid, on, burnt, minutes);
                if (on && !lit) sound_play(num(light, "LitSoundResourceId", -1));
                else if (!on && lit) sound_play(num(light, burnt ? "SpentSoundResourceId" : "OffSoundResourceId", -1));
            }
            return 1;
        }
        default:
            if (u8_on() && ((c->type >= C_U8AskKey && c->type <= C_U8ResetKeys) || (c->type >= C_U8BuildUpStat && c->type <= C_U8Alarm) || c->type == C_U8ControlCharacter || c->type == C_U8ReturnControl))
            {
                /* Ultima 8's own commands (u8.c): done (1), failed (-1), waiting for its token's answer (0) - a key */
                int who = actor_for(r, param(c, "Who")), token = new_answer(r, "");
                u6Cmd = c; /* (the formula reader reads this command's values) */
                int thing = c->type == C_U8MovePlatform || c->type == C_U8WeightOn ? thing_of(c) : -1;
                int res = u8_command(c->type, c->params, who >= 0 ? world_actor_character(who) : -1, r->activator >= 0 ? world_actor_character(r->activator) : -1, token, u6_formula, u6_formula_text, thing);
                if (res != -2)
                {
                    if (res == 0 && token) { r->waiting = W_DOLL; r->answerToken = token; return 0; }
                    if (token) answers[token - 1].used = 0;
                    lastResult = res > 0;
                    return 1;
                }
                if (token) answers[token - 1].used = 0;
            }
            if (((c->type >= C_U6AskKey && c->type <= C_U6SceneEnd && c->type != C_LightSource) || (c->type >= C_U6ShowHidePiece && c->type <= C_U6DisablePanelKey) || (c->type >= C_U6PlayAnimScene && c->type <= C_U6HudPanel)) && u6_on())
            {
                /* Ultima 6's own commands (u6.c): done (1), failed (-1), or waiting for its token's answer (0) - a key, a choice */
                int who = actor_for(r, param(c, "Who")), token = new_answer(r, "");
                u6Cmd = c;
                int res = u6_command(c->type, c->params, who >= 0 ? world_actor_character(who) : -1, r->activator >= 0 ? world_actor_character(r->activator) : -1, token, u6_formula);
                if (res == 0 && token) { r->waiting = W_DOLL; r->answerToken = token; return 0; }
                if (token) answers[token - 1].used = 0;
                lastResult = res > 0;
                return 1;
            }
            if (c->type >= 0 && c->type < C_COUNT)
            {
                snprintf(text, sizeof text, "\"%s\" isn't in the player yet - skipped.", COMMAND_NAMES[c->type]);
                log_once(c->type, text);
            }
            return 1;
    }
}

/* PlayerWalkStep / NpcWalkStep: a leg at a time; done when there (or beside it when someone's on it), given up after 5 tries that get no nearer. 1 = still going. */
static int walk_tick(Run *r, double ms, int *ok)
{
    int a = r->walker, x, y, f;
    if (a == 0 && world_keys_held()) { world_walk_cancel(0); *ok = 0; return 0; } /* the player took over */
    if (world_walking(a)) return 1;
    world_actor_cell(a, &x, &y, &f);
    int floorSteps = r->goalFloor ? abs(f - r->goalFloor) * 5 : 0;
    int dx = abs(x - r->goalX), dy = abs(y - r->goalY);
    if (floorSteps == 0 && r->beside && (dx > dy ? dx : dy) <= 1) { *ok = 1; return 0; } /* next to it */
    if (floorSteps == 0 && !r->beside && (dx + dy == 0 || (dx + dy == 1 && !world_can_stand(a, r->goalX, r->goalY, r->goalFloor)))) { *ok = 1; return 0; }
    if ((r->timerMs -= ms) > 0) return 1;
    if (a == 0)
    {
        if (++r->tries > 5) { *ok = 0; return 0; }
        if (!world_walk_to(0, r->goalX, r->goalY, r->goalFloor, r->beside)) r->timerMs = 700; /* no way just now: again shortly */
        return 1;
    }
    int distance = dx + dy + floorSteps;
    if (distance < r->best) { r->best = distance; r->tries = 0; }
    else if (++r->tries >= 5) { *ok = 0; return 0; }
    if (!world_walk_to(a, r->goalX, r->goalY, r->goalFloor, r->beside)) r->timerMs = 500 + 500 * r->tries; /* someone in the way: shortly again */
    return 1;
}

static void cancel_actions_of(Run *self, int actor)
{
    for (int i = 0; i < MAX_RUNS; i++)
    {
        Run *o = &runs[i];
        if (o == self || !o->used || o->walker != actor || (o->waiting != W_ACTION && o->waiting != W_WALK)) continue;
        world_walk_cancel(actor);
        o->waiting = W_NONE; /* Done(false): its commands go on */
        o->act = 0;
        continue_run(o);
    }
}

/* ---------------- Pets (GameTestWindow.Pets) ---------------- */

static int cells_apart(int ax, int ay, int bx, int by) { int dx = abs(ax - bx), dy = abs(ay - by); return dx > dy ? dx : dy; }

/* Order On A Target: the player clicked someone or something. */
static void pet_target_chosen(void *context, const GumpsPick *pick)
{
    Run *r = (Run *)context;
    if (!r->used || r->waiting != W_PICK || !pick) return;
    r->petPick = *pick;
    r->petPicked = 1;
}

/* Where the scent leads now: a character, the nearest placed copy of an object, or the owner of an object (its Belongs To). 0: nowhere. */
static int scent_at(Run *r, const Cmd *c, int sniffer, int *gx, int *gy)
{
    int itemId = atoi(param(c, "ItemId")), f;
    const char *find = param(c, "Find");
    if (!strcmp(find, "A character (below)"))
    {
        int other = actor_for(r, param(c, "Other"));
        if (other < 0 || other == sniffer || world_actor_gone(other) || vitals_dead(world_actor_character(other))) return 0;
        world_actor_cell(other, gx, gy, &f);
        return 1;
    }
    if (!strcmp(find, "The owner of the object (below)"))
    {
        cJSON *o, *def = NULL;
        cJSON_ArrayForEach(o, objectsJson) if (num(o, "Id", -2) == itemId) def = o;
        int ownerId = def ? num(def, "BelongToId", -1) : -1;
        if (ownerId < 0) return 0;
        int owner = world_actor_by_character(ownerId);
        if (owner < 0 || world_actor_gone(owner) || vitals_dead(ownerId)) return 0;
        world_actor_cell(owner, gx, gy, &f);
        return 1;
    }
    int sx, sy, best = 1 << 30, found = 0, category = category_of(param(c, "Category"));
    world_actor_cell(sniffer, &sx, &sy, &f);
    for (int i = 0, n = world_thing_count(); i < n; i++)
    {
        int uid = world_thing_uid_at(i), tc, ti, tq, tx, ty, tin;
        if (!uid || !world_thing_there(uid)) continue;
        world_thing_info(uid, &tc, &ti, &tq, &tx, &ty, &tin);
        if (ti != itemId || (tc != CAT_OBJECT && tc != category)) continue;
        int d = abs(tx - sx) + abs(ty - sy);
        if (d < best) { best = d; *gx = tx; *gy = ty; found = 1; }
    }
    return found;
}

/* Order On A Target, the answer heard: it attacks it, fetches it, goes to it. 1 = still waiting for the click. */
static int pick_tick(Run *r, int *ok)
{
    if (!r->petPicked) { if (gumps_choosing_for(r)) return 1; *ok = 0; return 0; } /* Escape: no order */
    int pet = r->pet, someone = r->petPick.actor, thing = r->petPick.item ? -1 : r->petPick.uid, keep = schedules_leader(pet) == 0;
    *ok = 0;
    if (world_actor_gone(pet) || vitals_dead(world_actor_character(pet))) return 0;
    if (r->petOrder == 1 && someone >= 0 && someone != pet)
    {
        if (someone == 0) return 0;
        combat_start(pet, someone);
        *ok = 1;
        return 0;
    }
    int tc = 0, ti, tq, tx, ty, tin;
    if (thing > 0) world_thing_info(thing, &tc, &ti, &tq, &tx, &ty, &tin);
    if ((r->petOrder == 1 || r->petOrder == 2) && thing > 0 && someone < 0)
    {
        if (r->petOrder == 1 && !combat_can_break(thing)) return 0;
        begin_action(r, pet, r->petOrder == 1 ? A_ATTACK_THING : A_PICKUP);
        r->thing = thing; r->actX = tx; r->actY = ty;
        start_walk(r, pet, tx, ty, 1);
        r->petFollowAfter = keep ? pet : 0;
        return 2; /* the action carries on */
    }
    if (r->petOrder == 3 && (someone >= 0 || thing > 0))
    {
        int gx = tx, gy = ty, gf;
        if (someone >= 0) world_actor_cell(someone, &gx, &gy, &gf);
        cancel_actions_of(r, pet);
        start_walk(r, pet, gx, gy, 1);
        r->waiting = W_WALK;
        return 2;
    }
    return 0; /* nothing it can do that to */
}

/* Sniff And Lead: it follows the scent, the main character behind; it waits, sniffing, when they fall behind. 1 = still going. */
static int sniff_tick(Run *r, double ms, int *ok)
{
    int pet = r->pet, gx, gy, x, y, f, px, py, pf;
    *ok = 0;
    if ((r->sniffAll += ms) > r->sniffGiveUp) return 0;
    if (world_actor_gone(pet) || vitals_dead(world_actor_character(pet))) return 0;
    if ((r->sniffThink -= ms) > 0) return 1;
    r->sniffThink = 500;
    if (!scent_at(r, r->sniffCmd, pet, &gx, &gy)) return 0; /* the scent went cold */
    world_actor_cell(pet, &x, &y, &f);
    if (cells_apart(x, y, gx, gy) <= 1) { world_face_cell(pet, gx, gy, "Idle"); *ok = 1; return 0; } /* there */
    world_player_cell(&px, &py, &pf);
    if (cells_apart(x, y, px, py) > r->sniffWaitCells)
    {
        /* the main character fell behind: it stops, sniffs and waits */
        if (!r->sniffWaiting) { world_walk_cancel(pet); r->sniffWaiting = 1; world_set_pose(pet, "Sniffing", -1); }
        return 1;
    }
    r->sniffWaiting = 0;
    if (!world_walking(pet)) world_walk_to(pet, gx, gy, 0, 1);
    return 1;
}

/* PoseOnce: the pose played once through (at least 0.3 s), then standing again. 1 = still playing. */
static int pose_once(Run *r, int actor, double ms)
{
    if (r->stageMs < 0)
    {
        world_set_pose(actor, "Picking", -1);
        int length = world_pose_length(actor, "Picking");
        r->stageMs = length > 300 ? length : 300;
        return 1;
    }
    if ((r->stageMs -= ms) > 0) return 1;
    world_set_pose(actor, "Idle", -1);
    return 0;
}

/* Pickup Item / Drop Item: walk there, the Picking pose, then the deed. 1 = still going; ok = how it went. */
static int action_tick(Run *r, double ms, int *ok)
{
    int a = r->walker;
    if (r->act == A_EFFECT)
    {
        if (r->waitMinutes > 0 ? total_minutes() - r->waitFromMinute < r->waitMinutes : (r->stageMs -= ms) > 0) return 1;
        world_effect_stop(r->effect);
        *ok = 1;
        return 0;
    }
    if (r->act == A_ATTACK_THING)
    {
        if (r->stage == 0)
        {
            if (!world_thing_there(r->thing)) { *ok = 1; return 0; }
            int walked;
            if (walk_tick(r, ms, &walked)) return 1;
            if (!walked) { game_log("Attack Object: they can't get to it."); *ok = 0; return 0; }
            combat_attack_thing_begin(a, r->thing);
            r->stage = 1;
            return 1;
        }
        int result = combat_attack_thing_tick(a, ms);
        if (result > 0) return 1;
        *ok = result == 0;
        return 0;
    }
    if (r->act == A_OPEN_DOOR || r->act == A_PICKLOCK || r->act == A_TAKE)
    {
        if (r->stage == 0)
        {
            if (!world_thing_there(r->thing)) { *ok = 0; return 0; }
            int walked;
            if (walk_tick(r, ms, &walked)) return 1;
            if (!walked) { *ok = 0; return 0; }
            world_face_cell(a, r->actX, r->actY, "Idle");
            r->stage = 1; r->stageMs = r->act == A_TAKE ? -1 : 0;
            return 1;
        }
        return door_or_container(r, ms, ok);
    }
    if (r->act == A_POSE)
    {
        /* Play Pose: shown for its time (or till its animation has played once), then standing again */
        if (r->waitMinutes > 0 ? total_minutes() - r->waitFromMinute < r->waitMinutes : (r->stageMs -= ms) > 0) return 1;
        r->waitMinutes = 0;
        if (!world_seated(a)) world_set_pose(a, "Idle", -1);
        *ok = 1;
        return 0;
    }
    if (r->act == A_SIT)
    {
        /* SitCommand: head for the chair (round the table), sit; 5 tries */
        if (world_seated(a)) { *ok = world_seated_on(a) == r->thing; return 0; }
        if (a == 0)
        {
            if (world_keys_held()) { *ok = 0; return 0; }
            if (!r->tries) { r->tries = 1; if (!world_player_sit(r->thing)) { *ok = 0; return 0; } return 1; }
            if (world_player_sitting_down() || world_walking(0)) return 1;
            *ok = 0;
            return 0;
        }
        if (world_walking(a)) return 1;
        if (world_arrive_furniture(a) > 0) return 1;
        if ((r->stageMs -= ms) > 0) return 1;
        if (++r->tries > 5) { game_log("Sit: they can't get a seat."); *ok = 0; return 0; }
        world_stand_up(a);
        if (!world_go_to_furniture(a, 0, r->thing)) r->stageMs = 700;
        return 1;
    }
    if (r->stage == 0)
    {
        if (r->act == A_PICKUP && !world_thing_there(r->thing)) { *ok = 0; return 0; } /* gone meanwhile */
        int walked;
        if (walk_tick(r, ms, &walked)) return 1;
        if (!walked) { char t[128]; snprintf(t, sizeof t, "%s: no way to (%d, %d) for them.", r->act == A_PICKUP ? "Pickup Item" : "Drop Item", r->goalX, r->goalY); game_log(t); *ok = 0; return 0; }
        world_face_cell(a, r->actX, r->actY, "Idle");
        r->stage = 1; r->stageMs = -1;
        return 1;
    }
    if (r->stage == 1) { if (pose_once(r, a, ms)) return 1; r->stage = 2; }
    int who = world_actor_character(a);
    if (r->act == A_PICKUP)
    {
        /* PickUp: Dragging_info::start's rules, then Actor::add as for a drop on them. */
        if (!world_thing_there(r->thing)) { game_log("Pickup Item: it isn't there any more."); *ok = 0; return 0; }
        int category, itemId, quantity, x, y, instance;
        world_thing_info(r->thing, &category, &itemId, &quantity, &x, &y, &instance);
        if (!items_can_lift(category, itemId)) { game_log("Pickup Item: that's too heavy to move."); *ok = 0; return 0; }
        if (world_thing_occupied(r->thing)) { game_log("Pickup Item: someone is on it."); *ok = 0; return 0; }
        Item *item = items_unpark(r->thing, category, itemId, quantity);
        { int lit, spent; double burn; world_light_state(r->thing, &lit, &spent, &burn); items_set_light_state(item, lit, spent, burn); } /* a torch's flame goes with it */
        if (!items_give_to(who, item))
        {
            game_log(items_refusal());
            items_repark(r->thing, item);
            *ok = 0;
            return 0;
        }
        world_thing_remove(r->thing);
        events_fire_item(category, itemId, 6); /* By Pickup Item */
        *ok = 1;
        return 0;
    }
    /* Drop Item: out of what they carry, down at the spot (or their feet). */
    Item *items[100];
    int n;
    if (!items_take(who, r->category, r->itemId, r->quantity, items, 100, &n)) { game_log("Drop Item: they haven't got that many to drop."); *ok = 0; return 0; }
    for (int i = 0; i < n; i++) put_down(items[i], a, r->atSpot ? r->actX : -1, r->atSpot ? r->actY : -1);
    events_fire_item(r->category, r->itemId, 3); /* By Drop Item */
    *ok = 1;
    return 0;
}

/* ---------------- Loops and Common Events (ScriptRunState) ---------------- */

static int closer_of(int type) { return type == C_While ? C_EndWhile : type == C_RepeatTimes ? C_EndRepeat : type == C_ForEach ? C_EndForEach : type == C_SelectCase ? C_EndSelect : -1; }
static int opener_of(int type) { return type == C_EndWhile ? C_While : type == C_EndRepeat ? C_RepeatTimes : type == C_EndForEach ? C_ForEach : type == C_EndSelect ? C_SelectCase : -1; }
static int is_loop_opener(int type) { return type == C_While || type == C_RepeatTimes || type == C_ForEach; }

/* An opener's End line (same indent, after it); the list's end when it's missing. */
static int find_closer(const List *l, int open)
{
    int closer = closer_of(l->cmds[open].type), indent = l->cmds[open].indent;
    for (int j = open + 1; j < l->count; j++) if (l->cmds[j].indent == indent && l->cmds[j].type == closer) return j;
    return l->count - 1;
}

/* An End line's opener (same indent, before it), or -1. */
static int find_opener(const List *l, int close)
{
    int opener = opener_of(l->cmds[close].type), indent = l->cmds[close].indent;
    for (int j = close - 1; j >= 0; j--) if (l->cmds[j].indent == indent && l->cmds[j].type == opener) return j;
    return -1;
}

/* The loop a line is inside (the nearest While / Repeat / For Each whose End is after it), or -1. */
static int enclosing_loop(const List *l, int index)
{
    int indent = l->cmds[index].indent;
    for (int j = index - 1; j >= 0; j--)
    {
        if (l->cmds[j].indent >= indent || !is_loop_opener(l->cmds[j].type)) continue;
        if (find_closer(l, j) > index) return j;
        indent = l->cmds[j].indent;
    }
    return -1;
}

static Loop *loop_of(Run *r, const Cmd *opener)
{
    for (int i = 0; i < r->loopCount; i++) if (r->loops[i].opener == opener) return &r->loops[i];
    if (r->loopCount >= 16) return &r->loops[15];
    Loop *l = &r->loops[r->loopCount++];
    l->opener = opener; l->count = l->total = 0;
    return l;
}

static void clear_loop(Run *r, const Cmd *opener)
{
    for (int i = 0; i < r->loopCount; i++) if (r->loops[i].opener == opener) { r->loops[i] = r->loops[--r->loopCount]; return; }
}

/* For Each: element (or cell) number loop->count into its variables; 0 once past the last. */
static int for_each_step(const Cmd *c, Loop *loop)
{
    const char *name = param(c, "Array");
    char formula[200];
    snprintf(formula, sizeof formula, "{%s}", name);
    Value all = value_of_text(formula);
    if (strcmp(param(c, "Of"), "Cell of a grid") == 0)
    {
        if (all.kind != V_GRID) { char t[200]; snprintf(t, sizeof t, "Script error in For Each: there is no grid called \"%s\"", name); game_log(t); return 0; }
        Value cols = value_of_text(strcat(strcpy(formula, "columns({"), name) ? strcat(formula, "})") : formula);
        Value total = value_of_text(strcat(strcat(strcpy(formula, "length({"), name), "})"));
        int w = (int)value_number_of(cols) > 0 ? (int)value_number_of(cols) : 1;
        if (loop->count >= (int)value_number_of(total)) return 0;
        char at[256];
        snprintf(at, sizeof at, "{%s}[%d, %d]", name, loop->count % w, loop->count / w);
        set_named(param(c, "Variable"), value_of_text(at));
        set_named(param(c, "Index"), value_number(loop->count % w));
        set_named(param(c, "Index2"), value_number(loop->count / w));
        return 1;
    }
    if (all.kind != V_LIST) { char t[200]; snprintf(t, sizeof t, "Script error in For Each: there is no array called \"%s\"", name); game_log(t); return 0; }
    Value total = value_of_text(strcat(strcat(strcpy(formula, "length({"), name), "})"));
    if (loop->count >= (int)value_number_of(total)) return 0;
    char at[256];
    snprintf(at, sizeof at, "{%s}[%d]", name, loop->count);
    set_named(param(c, "Variable"), value_of_text(at));
    set_named(param(c, "Index"), value_number(loop->count));
    return 1;
}

/* Into a Common Event: the caller's place kept, the common list from its start. */
static void call_common(Run *r, const Common *common)
{
    if (!r->callers) r->callers = (CallFrame *)calloc(MAX_CALL_DEPTH + 1, sizeof(CallFrame));
    CallFrame *f = &r->callers[r->depth++];
    f->list = r->list; f->pc = r->pc;
    memcpy(f->returns, r->returns, sizeof f->returns); f->returnCount = r->returnCount;
    memcpy(f->loops, r->loops, sizeof f->loops); f->loopCount = r->loopCount;
    r->list = &common->list; r->pc = 0; r->returnCount = 0; r->loopCount = 0;
}

/* Out of a Common Event (its last line, End or Return): back to the caller - 0 when this was the event's own list (the run is over). */
static int return_from(Run *r)
{
    if (r->depth == 0) return 0;
    CallFrame *f = &r->callers[--r->depth];
    r->list = f->list; r->pc = f->pc;
    memcpy(r->returns, f->returns, sizeof r->returns); r->returnCount = f->returnCount;
    memcpy(r->loops, f->loops, sizeof r->loops); r->loopCount = f->loopCount;
    return 1;
}

/* Open Door / Picklock Door / Pick Item From Container, once beside it. 1 = still going. */
static int door_or_container(Run *r, double ms, int *ok)
{
    int a = r->walker, who = world_actor_character(a);
    cJSON *def = NULL, *o;
    cJSON_ArrayForEach(o, objectsJson) if (num(o, "Id", -2) == world_thing_object_id(r->thing)) def = o;
    cJSON *door = get(def, "Door");
    int open, locked;
    world_door_state(r->thing, &open, &locked);
    if (r->act == A_OPEN_DOOR)
    {
        if (r->stage == 1)
        {
            if (!open && locked)
            {
                if (flag(door, "MagicallyLocked") || !items_carries_key(who, num(door, "RequiredKeyItemId", -1)))
                {
                    world_sound_at_thing(num(door, "LockedRattleSoundResourceId", -1), r->thing);
                    world_bark_thing(r->thing, "Locked", 1000);
                    game_log(flag(door, "MagicallyLocked") ? "Open Door: it's magically locked." : "Open Door: they have no key for it.");
                    *ok = 0;
                    return 0;
                }
                unlock_door(r->thing, door, "unlockkey"); /* keyring.uc UseKeyOnDoor */
                r->stageMs = 400;
            }
            r->stage = 2;
            return 1;
        }
        if ((r->stageMs -= ms) > 0) return 1;
        world_door_state(r->thing, &open, &locked);
        if (!open) { world_door_open(r->thing); world_sound_at_thing(num(door, "OpenSoundResourceId", -1), r->thing); events_object_event(r->thing, 5, a > 0 ? a : -1); }
        *ok = 1;
        return 0;
    }
    if (r->act == A_PICKLOCK)
    {
        /* UseLockpickOnDoor, again and again: Dexterity against the lock; a failure breaks that lockpick */
        if (!locked) { world_set_pose(a, "Idle", -1); *ok = 1; return 0; }
        if (flag(door, "MagicallyLocked")) { game_log("Picklock Door: it's magically locked - no lockpick opens it."); *ok = 0; return 0; }
        if ((r->stageMs -= ms) > 0) return 1;
        int pick = items_lockpick(who);
        if (pick < 0) { world_set_pose(a, "Idle", -1); game_log("Picklock Door: no lockpick left, and it's still locked."); *ok = 0; return 0; }
        world_face_cell(a, r->actX, r->actY, "Picking");
        int length = world_pose_length(a, "Picking");
        r->stageMs = length > 1500 ? length : 1500;
        const char *dex = stat_value(who, 2, NULL);
        int chance = ((dex ? atoi(dex) : 10) - num(door, "PickLockDifficulty", 0)) * 5 + 50;
        chance = chance < 5 ? 5 : chance > 95 ? 95 : chance;
        static unsigned rng = 777u;
        rng = rng * 1103515245u + 12345u;
        if ((int)((rng >> 8) % 100) < chance) { unlock_door(r->thing, door, "picklocked"); return 1; } /* done next time round (unlocked) */
        Item *broken[1]; int n;
        if (items_take(who, CAT_OBJECT, pick, 1, broken, 1, &n)) for (int i = 0; i < n; i++) items_free(broken[i]); /* it breaks */
        world_sound_at_thing(num(door, "LockpickBrokeSoundResourceId", -1), r->thing);
        events_object_event(r->thing, 11, a > 0 ? a : -1); /* By Exit */
        return 1;
    }
    /* Pick Item From Container: the Picking pose, then out of it into their hands / pack */
    if (r->stage == 1) { if (pose_once(r, a, ms)) return 1; r->stage = 2; }
    int tc, ti, tq, tx, ty, tin;
    world_thing_info(r->thing, &tc, &ti, &tq, &tx, &ty, &tin);
    cJSON *data = NULL, *ct;
    cJSON_ArrayForEach(ct, get(get(get((cJSON *)world_json(), "Project"), "Containers"), "Containers")) if (num(ct, "Id", -2) == ti) data = ct;
    Item *box = items_unpark(r->thing, tc, ti, tq);
    if (items_locked(box, flag(data, "IsLocked")))
    {
        items_park(r->thing, box);
        world_sound_at_thing(num(data, "LockedRattleSoundResourceId", -1), r->thing);
        game_log("Pick Item From Container: it's locked.");
        *ok = 0;
        return 0;
    }
    int taken = items_take_from(box, who, r->category, r->itemId, r->quantity);
    items_park(r->thing, box);
    if (!taken) game_log("Pick Item From Container: they take nothing from it.");
    *ok = taken > 0;
    return 0;
}

/* Unlocked: its sound, "Unlocked" over it, the record (Advance IF) and its By Stay event. */
static void unlock_door(int uid, cJSON *door, const char *record)
{
    world_door_set_locked(uid, 0);
    int unlock = num(door, "UnlockSoundResourceId", -1);
    world_sound_at_thing(unlock >= 0 ? unlock : num(door, "LockSoundResourceId", -1), uid);
    world_bark_thing(uid, "Unlocked", 1000);
    conditions_record_item(record, CAT_OBJECT, world_thing_object_id(uid));
    events_object_event(uid, 10, -1);
}

/* EventCommandInterpreter.Run: on from r->pc till the list ends or something waits (2000 steps a frame at most: a long loop goes on next frame). */
static void continue_run_core(Run *r);
static void continue_run(Run *r) { continue_run_core(r); script_scope(""); }
static int is_global_variable(const char *name)
{
    for (int i = 0; i < varDefCount; i++) if (varDefs[i].name && !strcmp(varDefs[i].name, name)) return 1;
    return 0;
}

static void continue_run_core(Run *r)
{
    int guard = 0;
    functionRun = r;
    while (r->used && r->waiting == W_NONE)
    {
        const List *l = r->list;
        if (++guard > 2000) { r->waiting = W_YIELD; return; }
        if (r->pc >= l->count) { if (return_from(r)) continue; end_run(r); return; }
        /* The end of a pinned reply's branch: back to its Show Text. */
        int pin = -1;
        for (int k = r->returnCount - 1; k >= 0; k--) if (r->returns[k][0] == r->pc) { pin = k; break; }
        if (pin >= 0) { r->pc = r->returns[pin][1]; r->returnCount = pin; continue; }

        const Cmd *c = &l->cmds[r->pc];
        script_scope(r->scope); /* (an Object Kit copy's variables are its own - set for every command) */
        switch (c->type)
        {
            case C_End: case C_ReturnFromCommon:
                if (c->type == C_ReturnFromCommon)
                {
                    const char *v = param(c, "Value");
                    while (*v == ' ') v++;
                    if (*v) script_set("Result", formula(c, "Value"));
                }
                script_arena_reset();
                if (return_from(r)) continue;
                end_run(r);
                return;

            /* ---- Loops ---- */
            case C_While:
            {
                int go = condition_of(c);
                script_arena_reset();
                r->pc = go ? r->pc + 1 : find_closer(l, r->pc) + 1;
                continue;
            }
            case C_EndWhile:
                r->pc = find_opener(l, r->pc); /* back to its While, which checks again */
                if (r->pc < 0) r->pc = l->count;
                continue;
            case C_RepeatTimes:
            {
                int total = (int)floor(formula_number(c, "Count"));
                script_arena_reset();
                Loop *loop = loop_of(r, c);
                loop->count = 1; loop->total = total;
                if (total < 1) { clear_loop(r, c); r->pc = find_closer(l, r->pc) + 1; continue; }
                set_named(param(c, "Variable"), value_number(1));
                r->pc++;
                continue;
            }
            case C_EndRepeat:
            {
                int open = find_opener(l, r->pc);
                if (open < 0) { r->pc++; continue; }
                Loop *loop = loop_of(r, &l->cmds[open]);
                if (++loop->count <= loop->total) { set_named(param(&l->cmds[open], "Variable"), value_number(loop->count)); r->pc = open + 1; }
                else { clear_loop(r, &l->cmds[open]); r->pc++; }
                continue;
            }
            case C_ForEach:
            {
                Loop *loop = loop_of(r, c);
                loop->count = 0;
                if (for_each_step(c, loop)) r->pc++;
                else { clear_loop(r, c); r->pc = find_closer(l, r->pc) + 1; }
                script_arena_reset();
                continue;
            }
            case C_EndForEach:
            {
                int open = find_opener(l, r->pc);
                if (open < 0) { r->pc++; continue; }
                Loop *loop = loop_of(r, &l->cmds[open]);
                loop->count++;
                if (for_each_step(&l->cmds[open], loop)) r->pc = open + 1;
                else { clear_loop(r, &l->cmds[open]); r->pc++; }
                script_arena_reset();
                continue;
            }
            case C_BreakLoop:
            {
                int open = enclosing_loop(l, r->pc);
                if (open < 0) { r->pc++; continue; }
                clear_loop(r, &l->cmds[open]);
                r->pc = find_closer(l, open) + 1;
                continue;
            }
            case C_NextLoop:
            {
                int open = enclosing_loop(l, r->pc);
                r->pc = open < 0 ? r->pc + 1 : find_closer(l, open); /* its End moves the loop on */
                continue;
            }

            /* ---- Select Case ---- */
            case C_SelectCase:
            {
                Value value = formula(c, "Formula");
                if (value.kind == V_TEXT) value = value_text(value.s);
                int indent = c->indent, target = -1, otherwise = -1, end = l->count - 1;
                for (int j = r->pc + 1; j < l->count; j++)
                {
                    if (l->cmds[j].indent != indent) continue;
                    int t = l->cmds[j].type;
                    if (t == C_EndSelect) { end = j; break; }
                    if (t == C_CaseElse && otherwise < 0) otherwise = j + 1;
                    if (t == C_Case && target < 0)
                    {
                        static char parts[64][256];
                        int n = script_split_list(param(&l->cmds[j], "Formula"), parts, 64);
                        for (int k = 0; k < n && target < 0; k++) if (value_compare(value_of_text(parts[k]), value) == 0) target = j + 1;
                    }
                }
                script_arena_reset();
                r->pc = target >= 0 ? target : otherwise >= 0 ? otherwise : end + 1;
                continue;
            }
            case C_Case: case C_CaseElse:
            {
                /* the end of the Case that ran: on past End Select */
                int end = -1;
                for (int j = r->pc + 1; j < l->count && end < 0; j++) if (l->cmds[j].indent == c->indent && l->cmds[j].type == C_EndSelect) end = j;
                r->pc = end < 0 ? l->count : end + 1;
                continue;
            }
            case C_EndSelect: r->pc++; continue;

            case C_WaitUntil:
            {
                int met = condition_of(c);
                script_arena_reset();
                r->pc++;
                if (met) continue;
                r->untilCmd = c; r->untilWaited = 0;
                r->untilTimeout = 0;
                parse_number(param(c, "Timeout"), &r->untilTimeout);
                if (r->untilTimeout < 0) r->untilTimeout = 0;
                r->waiting = W_UNTIL;
                return;
            }

            case C_CallCommonEvent:
            {
                int id = atoi(param(c, "CommonEventId"));
                const Common *common = NULL;
                for (int k = 0; k < commonCount; k++) if (commons[k].id == id) common = &commons[k];
                r->pc++;
                if (!common) { game_log("Call Common Event: it isn't there any more - going on."); continue; }
                if (r->depth >= MAX_CALL_DEPTH)
                {
                    char t[200];
                    snprintf(t, sizeof t, "Script error in Call Common Event: \"%s\" calls Common Events more than %d deep (one calling itself?)", common->name, MAX_CALL_DEPTH);
                    game_log(t);
                    continue;
                }
                static char parts[64][256];
                int n = script_split_list(param(c, "Args"), parts, 64);
                Value values[64];
                for (int k = 0; k < n; k++) { values[k] = value_of_text(parts[k]); }
                int k = 0;
                cJSON *p;
                cJSON_ArrayForEach(p, common->parameters) { if (k < n && cJSON_IsString(p)) set_named(p->valuestring, values[k]); k++; }
                script_arena_reset();
                call_common(r, common);
                continue;
            }

            case C_CastSpell:
            {
                /* No spellbook spell has this name: the Common Event of that name runs as the spell (no mana or reagents - the maker codes them) */
                functionRun = r;
                char name[96];
                snprintf(name, sizeof name, "%s", value_text_of(formula(c, "Value")));
                char *s = name, *e;
                while (*s == ' ') s++;
                for (e = s + strlen(s); e > s && e[-1] == ' '; ) *--e = 0;
                const Common *common = NULL;
                if (*s && !magic_spell_exists(s))
                    for (int k = 0; k < commonCount && !common; k++)
                    {
                        const char *a = commons[k].name ? commons[k].name : "", *b = s;
                        while (*a == ' ') a++;
                        while (*a && *b && tolower((unsigned char)*a) == tolower((unsigned char)*b)) { a++; b++; }
                        while (*a == ' ') a++;
                        if (!*a && !*b) common = &commons[k];
                    }
                if (!common) goto run_command;
                r->pc++;
                if (r->depth >= MAX_CALL_DEPTH)
                {
                    char t[200];
                    snprintf(t, sizeof t, "Script error in Cast Spell: \"%s\" calls Common Events more than %d deep (one calling itself?)", common->name, MAX_CALL_DEPTH);
                    game_log(t);
                    continue;
                }
                {
                    /* its caster (Who) and target (Other) - Who: The spell's caster / target, and the variables SpellCaster / SpellTarget */
                    int caster = actor_for(r, param(c, "Who"));
                    int target = param(c, "Other")[0] ? actor_for(r, param(c, "Other")) : -1;
                    set_var("SpellCaster", caster >= 0 ? world_actor_character(caster) : -1);
                    set_var("SpellTarget", target >= 0 ? world_actor_character(target) : -1);
                }
                script_arena_reset();
                call_common(r, common);
                continue;
            }

            case C_ConditionalBranchSwitch: case C_ConditionalBranchVariable: case C_AdvancedIf:
                r->pc = branch_true(c) ? r->pc + 1 : find_else_or_end(l, r->pc) + 1;
                continue;
            case C_Else: r->pc = find_end_branch(l, r->pc) + 1; continue;
            case C_EndBranch: case C_Label: case C_EndChoices: r->pc++; continue;
            case C_GoToLabel:
            {
                const char *name = param(c, "LabelName");
                int target = -1;
                for (int j = 0; j < l->count && target < 0; j++)
                    if (l->cmds[j].type == C_Label)
                    {
                        const char *a = param(&l->cmds[j], "LabelName"), *b = name;
                        while (*a && *b && (*a | 32) == (*b | 32)) { a++; b++; }
                        if (!*a && !*b) target = j;
                    }
                r->pc = target >= 0 ? target + 1 : r->pc + 1;
                continue;
            }
            case C_CinemaMode: r->cinema = 1; r->pc++; continue;
            case C_EndCinemaMode: r->cinema = 0; r->pc++; continue;
            case C_WhenChoice: r->pc = find_end_choices_from(l, r->pc) + 1; continue;
            case C_StopConversation:
                r->returnCount = 0;
                r->pc++;
                if (dialog_showing()) { r->waiting = W_READ; dialog_after_read(read_done, r); return; }
                continue;
            case C_ShowText:
                if (get(c->params, "Choices") && str(c->params, "Choices")[0])
                {
                    int at = r->pc;
                    if (ask_choice(r, at)) return;
                    r->pc = r->afterBranches;
                    continue;
                }
                /* fall through */
            default:
            run_command:
                r->pc++;
                functionRun = r;
                if (script_data_command(c->type, c->params)) continue; /* variables, texts, arrays, grids, the debug log */
                {
                    executingDepth++;
                    int goesOn = execute(r, c);
                    executingDepth--;
                    script_arena_reset();
                    if (!goesOn) return;
                }
                continue;
        }
    }
}

static void start_run_as(const List *list, int activator, int byStepping, const char *owner);
static void (*nextFinished)(void); /* the next run started is told to whoever this is when it ends */

static void start_run(const List *list, int activator, int byStepping) { start_run_as(list, activator, byStepping, NULL); }

static int fireCopy; /* the placed copy an object's pages fire for (0: not an object's) */

static void start_run_as(const List *list, int activator, int byStepping, const char *owner)
{
    if (!list->count) return;
    for (int i = 0; i < MAX_RUNS; i++)
        if (!runs[i].used)
        {
            Run *r = &runs[i];
            memset(r, 0, sizeof *r);
            r->used = 1; r->list = list; r->activator = activator; r->byStepping = byStepping;
            if (owner && !strncmp(owner, "obj:", 4)) r->ownerUid = fireCopy;
            if (r->ownerUid > 0) { int ox, oy, z; world_thing_spot(r->ownerUid, &r->selfX, &r->selfY, &ox, &oy, &z); }
            if (owner) snprintf(r->owner, sizeof r->owner, "%s", owner);
            else if (activator > 0) snprintf(r->owner, sizeof r->owner, "char:%d", world_actor_character(activator));
            else snprintf(r->owner, sizeof r->owner, "global");
            r->doll = dollContext;
            if (dollContext) lastDoll = dollContext;
            r->finished = nextFinished; nextFinished = NULL;
            snprintf(r->scope, sizeof r->scope, "%s", nextScope); nextScope[0] = 0;
            continue_run(r);
            return;
        }
    game_log("More than 32 events at once - one didn't run.");
}

/* How many times each page fired, for each placed copy of an object (every copy is its own). */
typedef struct CopyCount { int uid, page, count; } CopyCount;
static CopyCount *copyCounts; static int copyCountN, copyCountCap;

static int *count_for(int uid, int page)
{
    for (int i = 0; i < copyCountN; i++) if (copyCounts[i].uid == uid && copyCounts[i].page == page) return &copyCounts[i].count;
    if (copyCountN == copyCountCap) { copyCountCap = copyCountCap ? copyCountCap * 2 : 64; copyCounts = (CopyCount *)realloc(copyCounts, sizeof(CopyCount) * (size_t)copyCountCap); }
    copyCounts[copyCountN] = (CopyCount){ uid, page, 0 };
    return &copyCounts[copyCountN++].count;
}


static int fire_pages_core(Owner *o, int just, int activator, int byStepping);
#define T_COMBINE_ITEM 17
static int combining, combineCategory, combineItemId; /* By Combine Item (and By Item Dropped On It): what was dropped on it */

/* TryFireEventPages: the first page whose conditions are met runs. */
static int fire_pages(Owner *o, int just, int activator, int byStepping)
{
    const char *previousName = evaluatingName;
    evaluatingName = o->name;
    int ran = fire_pages_core(o, just, activator, byStepping);
    evaluatingName = previousName;
    return ran;
}

static int fire_pages_core(Owner *o, int just, int activator, int byStepping)
{
    for (int i = 0; i < o->pageCount; i++)
    {
        Page *p = &o->pages[i];
        int *fired = fireCopy ? count_for(fireCopy, i) : &p->fired;
        cJSON *c = p->cond;
        /* By Enter / Stay / Exit "stepped on by": only they set it off. */
        const char *by = str(c, "SteppedOnBy");
        int trigger = num(c, "TriggerConditionBased", 0);
        if (by[0] && o->isMapEvent && (just == T_ENTER || just == T_STAY || just == T_EXIT) && trigger == just)
        {
            int stepper = byStepping && activator > 0 ? activator : 0;
            int stepperId = world_actor_character(stepper);
            int allowed = !strcmp(by, "Player") ? stepper == 0 : !strcmp(by, "Party") ? (stepper == 0 || items_in_party(stepperId)) : atoi(by) == stepperId;
            if (!allowed) continue;
        }
        if (combining && just == trigger && (just == T_COMBINE_ITEM || just == 3))
        {
            /* a page for one thing only: that thing must be what was dropped */
            cJSON *want = get(c, "TriggerItemReference");
            if (cJSON_IsObject(want) && num(want, "ItemId", -1) >= 0 && (num(want, "Category", -1) != combineCategory || num(want, "ItemId", -1) != combineItemId)) continue;
        }
        if (u6_on() && trigger == T_ALWAYS && just != T_ALWAYS) continue; /* Ultima 6: an Always page isn't an answer to another trigger, as the Apple IIgs (b862: a cannon's Always page ran in place of its Use page) */
        char kit[24] = "";
        if (o->kitBody > 0) snprintf(kit, sizeof kit, "kit%d", o->kitBody);
        script_scope(kit);
        int met = conditions_met(c, just, *fired, -1);
        script_scope("");
        if (!met) continue;
        (*fired)++;
        if (p->list.count > 0)
        {
            char record[160];
            snprintf(record, sizeof record, "event:%s", o->name); conditions_record(record);              /* Event executed */
            snprintf(record, sizeof record, "eventpage:%s:%d", o->name, i + 1); conditions_record(record); /* and its page number */
            char key[48];
            if (o->isMapEvent) snprintf(key, sizeof key, "event:%d", o->eventId);
            else if (fireCopy) snprintf(key, sizeof key, "obj:%d", world_thing_instance(fireCopy));
            else if (o->itemCategory) snprintf(key, sizeof key, "itemdef:%d:%d", o->itemCategory, o->itemId);
            else snprintf(key, sizeof key, "char:%d", o->characterId);
            /* Nothing open covers the scene (GameTestWindow.CloseGumpsForEvent): not for a paperdoll's own events, not from
               inside another event, not for a container's "closed" event. */
            if (!world_u8() && !u6_on() && !dollContext && !executingDepth && !(just == 9 && gumps_box_open()) /* 9: By Enter - a container's "closed" */) gumps_close_for_event(); /* Ultima 7 only */
            snprintf(nextScope, sizeof nextScope, "%s", kit);
            start_run_as(&p->list, activator, byStepping, key);
            return 1;
        }
    }
    return 0;
}

/* ---------------- Triggers ---------------- */

static Owner *eventUnder;
static int lastX = -1, lastY = -1, started, noArrival;
void events_no_arrival(void) { noArrival = 1; } /* a saved game goes on: its map was come to before */
static double stayMs = 1000, alwaysMs = 0;

static Owner *event_at(int x, int y, int floor)
{
    for (int i = 0; i < ownerCount; i++)
        if (owners[i].isMapEvent && owners[i].x == x && owners[i].y == y && owners[i].floor == floor) return &owners[i];
    return NULL;
}

void events_player_moved(void)
{
    int x, y, floor;
    world_player_cell(&x, &y, &floor);
    if (!started)
    {
        started = 1; lastX = x; lastY = y; eventUnder = event_at(x, y, floor); /* arriving doesn't set it off */
        /* Ultima 6: on a map (the game starting, Change Map) its events' Always pages run once, as the Apple IIgs (events.s ArriveEvents, b862) - not a saved game going on */
        if (u6_on() && !noArrival)
            for (int i = 0; i < ownerCount; i++)
                if (owners[i].isMapEvent) for (int k = 0; k < owners[i].pageCount; k++)
                    if (num(owners[i].pages[k].cond, "TriggerConditionBased", 0) == T_ALWAYS && owners[i].pages[k].list.count > 0) { fire_pages(&owners[i], T_ALWAYS, -1, 0); break; }
        noArrival = 0;
        return;
    }
    if (x == lastX && y == lastY) return;
    lastX = x; lastY = y;
    Owner *leaving = eventUnder;
    if (leaving && (leaving->x != x || leaving->y != y)) fire_pages(leaving, T_EXIT, -1, 0);
    eventUnder = event_at(x, y, floor);
    if (eventUnder) fire_pages(eventUnder, T_ENTER, -1, 0);
}

/* What each character stands on, and the cell it was last seen in. A jump (Teleport) sets nothing off, as in the game on Windows. */
enum { STEP_ACTORS = 256 };
static Owner *actorUnder[STEP_ACTORS];
static short actorX[STEP_ACTORS], actorY[STEP_ACTORS];
static char actorSeen[STEP_ACTORS];

static int actor_can_step(int a) { return !world_actor_gone(a) && !vitals_dead(world_actor_character(a)); }

/* A character walked onto a new cell: leaving and entering events fire for it (Self = it). */
static void actors_stepping(void)
{
    int count = world_actor_count();
    for (int a = 1; a < count && a < STEP_ACTORS; a++)
    {
        if (!actor_can_step(a)) continue;
        int x, y, floor;
        world_actor_cell(a, &x, &y, &floor);
        if (!actorSeen[a]) { actorSeen[a] = 1; actorX[a] = (short)x; actorY[a] = (short)y; continue; } /* standing there from the start doesn't set it off */
        if (x == actorX[a] && y == actorY[a]) continue;
        int walked = abs(x - actorX[a]) <= 2 && abs(y - actorY[a]) <= 2;
        actorX[a] = (short)x; actorY[a] = (short)y;
        if (!walked) continue;
        Owner *leaving = actorUnder[a];
        Owner *now = event_at(x, y, floor);
        actorUnder[a] = now;
        if (leaving && leaving != now) fire_pages(leaving, T_EXIT, a, 1);
        if (now && now != leaving) fire_pages(now, T_ENTER, a, 1);
    }
}

void events_update(double ms, int paused)
{
    expire_stat_changes();
    if (!paused && (magicCheckMs -= ms) <= 0) /* a few times a second: everyone's worn magic up to date (GameTestWindow.UpdateMagicItems) */
    {
        magicCheckMs = 250;
        for (int a = 0; a < world_actor_count(); a++)
        {
            int id = world_actor_character(a);
            if (id >= 0 && !world_actor_gone(a) && !vitals_dead(id)) magic_reconcile(id);
        }
    }
    if (!paused) actors_stepping();
    if (arrival.on && (arrival.ms -= ms) <= 0) { arrival.on = 0; arrive_at(arrival.x, arrival.y, arrival.floor); screen_fade(0, 0, 0.4); }
    if (worldTrip.on == 1 && (worldTrip.ms -= ms) <= 0) worldTrip.on = 2; /* main takes the party there now */
    /* By Stay: each second while the player stands on it (a timer of its own - it runs while a box is up too). */
    if ((stayMs -= ms) <= 0)
    {
        stayMs += 1000;
        if (eventUnder) fire_pages(eventUnder, T_STAY, -1, 0);
        for (int a = 1; a < world_actor_count() && a < STEP_ACTORS; a++)
            if (actorUnder[a] && actor_can_step(a)) fire_pages(actorUnder[a], T_STAY, a, 1);
    }
    /* Every frame, paused or not: long loops go on, Wait Untils are checked, fades and camera moves go on. */
    screenNow += (uint32_t)ms;
    for (int i = 0; i < MAX_RUNS; i++)
    {
        Run *r = &runs[i];
        if (r->used && r->waiting == W_SCREEN)
        {
            r->screenMs += ms;
            double t = r->screenMs >= r->screenTotal ? 1 : r->screenMs / r->screenTotal;
            if (r->camera)
            {
                double e = t * t * (3 - 2 * t); /* ease in and out */
                world_camera_hold(1, r->camFromX + (r->camToX - r->camFromX) * e, r->camFromY + (r->camToY - r->camFromY) * e);
                if (t >= 1 && r->cameraBack) world_camera_hold(0, 0, 0);
            }
            if (t >= 1) { r->waiting = W_NONE; continue_run(r); }
        }
        if (r->used && r->waiting == W_YIELD) { r->waiting = W_NONE; continue_run(r); }
        if (r->used && r->waiting == W_UNTIL)
        {
            r->untilWaited += ms;
            int timedOut = r->untilTimeout > 0 && r->untilWaited >= r->untilTimeout * 1000;
            functionRun = r;
            int met = !timedOut && condition_of(r->untilCmd);
            script_arena_reset();
            if (timedOut || met) { r->waiting = W_NONE; continue_run(r); }
        }
    }
    if (paused) return;
    update_quake(ms);
    clock_advance(ms); /* the clock runs while the game does */
    for (int k = 0; k < MAX_EFFECT_TIMERS; k++)
        if (effectTimers[k].used && (effectTimers[k].minutes > 0 ? total_minutes() - effectTimers[k].fromMinute >= effectTimers[k].minutes : (effectTimers[k].ms -= ms) <= 0))
        { world_effect_stop(effectTimers[k].id); effectTimers[k].used = 0; }
    burn_lights();
    update_changelings(); /* changelings waiting for an enemy or a wound (GameTestWindow.Toughness) */
    lighting_update(ms);
    update_ambient();
    /* Waits run while the game does. */
    for (int i = 0; i < MAX_RUNS; i++)
    {
        Run *r = &runs[i];
        if (r->used && r->waiting == W_TIMER && r->waitMinutes > 0 && total_minutes() - r->waitFromMinute >= r->waitMinutes) { r->waiting = W_NONE; r->waitMinutes = 0; continue_run(r); }
        if (r->used && r->waiting == W_TIMER && r->waitMinutes == 0 && (r->timerMs -= ms) <= 0) { r->waiting = W_NONE; continue_run(r); }
        int ok;
        if (r->used && r->waiting == W_ACTION && !action_tick(r, ms, &ok))
        {
            lastResult = ok;
            hold(r, r->walker);
            r->waiting = W_NONE;
            r->act = 0;
            if (r->petFollowAfter > 0 && !world_actor_gone(r->petFollowAfter)) schedules_follow(r->petFollowAfter, 0); /* a pet follows again */
            r->petFollowAfter = 0;
            continue_run(r);
        }
        if (r->used && r->waiting == W_WALK && !walk_tick(r, ms, &ok))
        {
            lastResult = ok;
            hold(r, r->walker);
            if (!ok) { char t[128]; snprintf(t, sizeof t, "Someone can't find a way to (%d, %d).", r->goalX, r->goalY); game_log(t); }
            r->waiting = W_NONE;
            if (r->petFollowAfter > 0 && !world_actor_gone(r->petFollowAfter)) schedules_follow(r->petFollowAfter, 0); /* a called pet follows */
            r->petFollowAfter = 0;
            continue_run(r);
        }
        if (r->used && r->waiting == W_PICK)
        {
            int done = pick_tick(r, &ok);
            if (done == 0) { lastResult = ok; r->waiting = W_NONE; continue_run(r); }
        }
        if (r->used && r->waiting == W_SNIFF && !sniff_tick(r, ms, &ok))
        {
            int pet = r->pet;
            if (r->sniffKeepFollowing && !world_actor_gone(pet)) schedules_follow(pet, 0);
            char t[160]; snprintf(t, sizeof t, "sniffed: %s %s", world_actor_name(pet), ok ? "found it" : "lost the scent"); game_log(t);
            lastResult = ok;
            r->waiting = W_NONE;
            continue_run(r);
        }
    }
    /* A character's Always pages: when their conditions come true (checked twice a second). */
    if ((alwaysMs -= ms) <= 0)
    {
        alwaysMs = 500;
        for (int i = 0; i < ownerCount; i++)
        {
            Owner *o = &owners[i];
            if (o->isMapEvent) continue;
            int actor = world_actor_by_character(o->characterId);
            if (actor < 0) continue;
            for (int k = 0; k < o->pageCount; k++)
            {
                Page *p = &o->pages[k];
                if (num(p->cond, "TriggerConditionBased", 0) != T_ALWAYS || p->list.count == 0) continue;
                if (dialog_showing()) return; /* a box went up: the rest wait for the next check */
                evaluatingName = o->name;
                int met = conditions_met(p->cond, T_ALWAYS, p->fired, -1), was = p->met;
                evaluatingName = "";
                p->met = met;
                if (!met || was) continue;
                p->fired++;
                char record[160];
                snprintf(record, sizeof record, "event:%s", o->name); conditions_record(record);
                snprintf(record, sizeof record, "eventpage:%s:%d", o->name, k + 1); conditions_record(record);
                char key[48];
                snprintf(key, sizeof key, "char:%d", o->characterId);
                start_run_as(&p->list, actor, 0, key);
            }
        }
    }
}

void events_talk(int actor)
{
    int id = world_actor_character(actor);
    if (vitals_incapacitated(id) && !vitals_dead(id)) { game_log("They can't answer right now."); return; }
    if (schedules_sleeping(actor) && !items_in_party(id)) return; /* Actor::activate: asleep - nothing happens */
    for (int i = 0; i < ownerCount; i++)
    {
        Owner *o = &owners[i];
        if (o->isMapEvent || o->characterId != id) continue;
        if (!o->talk.count) return; /* nothing to say */
        world_turn_to_player(actor);
        start_run(&o->talk, actor, 0);
        return;
    }
}

/* Testing (--press W...): a switch or variable set from outside. */
void events_set_variable(const char *name, double value) { set_var(name, value); }

/* A character's own pages for something that happened to them (By Equip, By UnEquip...): Self = them. */
void events_fire_character(int characterId, int trigger)
{
    for (int i = 0; i < ownerCount; i++)
        if (!owners[i].isMapEvent && owners[i].itemCategory == 0 && owners[i].characterId == characterId)
        {
            int actor = world_actor_by_character(characterId);
            fire_pages(&owners[i], trigger, actor > 0 ? actor : -1, 0);
            return;
        }
}

/* FireGlobalInventoryStateTrigger: every map event gets its chance (By Having / Not Having An Item). */
void events_fire_map(int trigger)
{
    for (int i = 0; i < ownerCount; i++) if (owners[i].isMapEvent) fire_pages(&owners[i], trigger, -1, 0);
}

/* FireDragTrigger: a container's or book's own pages (By Pickup / Drop Item). */
int events_fire_item(int category, int itemId, int trigger)
{
    for (int i = 0; i < ownerCount; i++)
        if (owners[i].itemCategory == category && owners[i].itemId == itemId) return fire_pages(&owners[i], trigger, -1, 0);
    return 0;
}

void events_log_once(int key, const char *text) { log_once(key, text); }

/* A Custom schedule's commands, run as that character's own (Self = them). */
typedef struct CustomList { cJSON *source; List list; } CustomList;
static CustomList customs[600]; static int customCount; /* custom effects, eggs' effects */

/* The same, and finished() told when they're over (at once if there are none). */
void events_run_commands_then(cJSON *commands, int actor, void (*finished)(void))
{
    if (!cJSON_GetArraySize(commands)) { if (finished) finished(); return; }
    nextFinished = finished;
    events_run_commands(commands, actor);
    if (nextFinished == finished) { nextFinished = NULL; if (finished) finished(); } /* it couldn't start */
}

void events_run_commands(cJSON *commands, int actor)
{
    if (!cJSON_GetArraySize(commands)) return;
    const List *l = NULL;
    for (int i = 0; i < customCount; i++) if (customs[i].source == commands) l = &customs[i].list;
    if (!l && customCount < 600) { customs[customCount].source = commands; customs[customCount].list = read_list(commands); l = &customs[customCount++].list; }
    if (!l) return;
    char key[48];
    snprintf(key, sizeof key, "char:%d", world_actor_character(actor));
    start_run_as(l, actor, 0, key);
}

/* An object's own pages for something that happened to one placed copy of it (By Use, By Enter when someone sits...). 1 if a page with commands ran. */
/* Use on an empty square (the spring cleaning, b899): its map event's By Use page runs. 1 when it had one. */
int events_use_square(int x, int y)
{
    int px, py, floor;
    world_player_cell(&px, &py, &floor);
    Owner *o = event_at(x, y, floor);
    if (!o || !o->pageCount) return 0;
    int has = 0;
    for (int i = 0; i < o->pageCount; i++) if (num(o->pages[i].cond, "TriggerConditionBased", 0) == 2 /* By Use */ && o->pages[i].list.count) has = 1;
    if (!has) return 0;
    fire_pages(o, 2, -1, 0);
    return 1;
}

/* An Object Kit's own pages (its Custom object - not on the map, its pieces are): fired for its body (uid: one of its pieces, still there). */
int events_kit_event(int objectId, int trigger, int uid)
{
    if (trigger == 4) conditions_record_item("destroyed", 4, objectId);
    for (int i = 0; i < ownerCount; i++)
    {
        Owner *o = &owners[i];
        if (o->itemCategory != CAT_OBJECT || o->itemId != objectId) continue;
        fireCopy = uid;
        int ran = fire_pages(o, trigger, -1, 0);
        fireCopy = 0;
        return ran;
    }
    return 0;
}

/* An Object Kit's body built again (put down): its event, at its new square - the map's own (a save keeps it). */
void events_kit_add(cJSON *event, int body, int x, int y, int floor)
{
    cJSON *map = get(get((cJSON *)world_json(), "Project"), "Map"), *list = get(map, "Events");
    if (!list) { list = cJSON_CreateArray(); cJSON_AddItemToObject(map, "Events", list); }
    cJSON *e = cJSON_Duplicate(event, 1);
    int id = 1; cJSON *k;
    cJSON_ArrayForEach(k, list) if (num(k, "Id", 0) >= id) id = num(k, "Id", 0) + 1;
    cJSON_DeleteItemFromObject(e, "Id"); cJSON_AddNumberToObject(e, "Id", id);
    cJSON_DeleteItemFromObject(e, "X"); cJSON_AddNumberToObject(e, "X", x);
    cJSON_DeleteItemFromObject(e, "Y"); cJSON_AddNumberToObject(e, "Y", y);
    cJSON_DeleteItemFromObject(e, "Floor"); cJSON_AddNumberToObject(e, "Floor", floor);
    cJSON_DeleteItemFromObject(e, "KitBodyId"); cJSON_AddNumberToObject(e, "KitBodyId", body);
    cJSON_AddItemToArray(list, e);
    owners = (Owner *)realloc(owners, sizeof(Owner) * (size_t)(ownerCount + 1));
    Owner *o = &owners[ownerCount++];
    memset(o, 0, sizeof *o);
    o->name = str(e, "Name"); o->isMapEvent = 1; o->eventId = id; o->data = e; o->kitBody = body;
    o->x = x; o->y = y; o->floor = floor; o->characterId = -1;
    read_pages(o, get(e, "EventPages"));
}

/* The body's events gone with it (broken): kept so in a save. */
void events_kit_gone(int body)
{
    for (int i = 0; i < ownerCount; i++)
        if (owners[i].isMapEvent && owners[i].kitBody == body)
        {
            owners[i].pageCount = 0;
            if (owners[i].data && !cJSON_GetObjectItem(owners[i].data, "KitGone")) cJSON_AddBoolToObject(owners[i].data, "KitGone", 1);
        }
}

int events_object_event(int uid, int trigger, int activator)
{
    int objectId = world_thing_object_id(uid);
    /* RecordObjectHappening: destroyed, used; a light lit, put out, burnt out */
    if (trigger == 4) conditions_record_item("destroyed", 4, objectId);
    if (trigger == 2) conditions_record_item("used", 4, objectId);
    if (world_thing_type(uid) == 4)
    {
        if (trigger == 5) conditions_record_item("lit", 4, objectId);
        if (trigger == 9) conditions_record_item("putout", 4, objectId);
        if (trigger == 10) conditions_record_item("burnedout", 4, objectId);
    }
    for (int i = 0; i < ownerCount; i++)
    {
        Owner *o = &owners[i];
        if (o->itemCategory != CAT_OBJECT || o->itemId != objectId) continue;
        int before = 0;
        for (int k = 0; k < MAX_RUNS; k++) before += runs[k].used;
        fireCopy = uid;
        int ran = fire_pages(o, trigger, activator > 0 ? activator : -1, activator > 0);
        fireCopy = 0;
        if (ran)
            for (int k = 0; k < MAX_RUNS; k++) if (runs[k].used && !strncmp(runs[k].owner, "obj:", 4)) runs[k].ownerUid = runs[k].ownerUid ? runs[k].ownerUid : uid;
        (void)before;
        return ran;
    }
    return 0;
}

void world_furniture_event(int uid, int trigger, int actor) { events_object_event(uid, trigger, actor); }

long events_total_minutes(void) { return total_minutes(); }
int events_day(void) { return clockDay; }
double events_variable(const char *name) { return get_var(name); }
int events_last_result(void) { return lastResult; }

void events_set_used(int uid, Item *item) { usedUid = uid; usedItem = item; }
int events_used_where(void)
{
    if (usedUid > 0) return world_thing_there(usedUid) ? 2 : 0;
    return usedItem && items_carrier_of(usedItem) >= 0 ? 1 : 0;
}

/* Knocked out: whoever was attacking it looks for someone else (combat). */
void events_knocked_out(int characterId) { (void)characterId; }

/* ---------------- Paperdolls ---------------- */

void events_set_doll_context(void *doll) { dollContext = doll; }

/* A paperdoll answered (Yes / OK = 1; No / Cancel, Escape, closed = 0): its variable, and the event waiting on it goes on. */
/* Ultima 6's scenes: the world waits while one is up, but Wait still counts in it (U6GameWindow.U6Scene TickSceneWaits). */
void events_tick_waits(double ms)
{
    for (int i = 0; i < MAX_RUNS; i++)
    {
        Run *r = &runs[i];
        if (r->used && r->waiting == W_TIMER && r->waitMinutes == 0 && (r->timerMs -= ms) <= 0) { r->waiting = W_NONE; continue_run(r); }
    }
}

void events_doll_answered(int token, int yes)
{
    if (token < 1 || token > 64 || !answers[token - 1].used) return;
    Answer a = answers[token - 1];
    answers[token - 1].used = 0;
    if (a.variable[0]) set_var(a.variable, yes ? 1 : 0);
    if (a.run && a.run->used && a.run->waiting == W_DOLL && a.run->answerToken == token) { a.run->waiting = W_NONE; a.run->answerToken = 0; continue_run(a.run); }
}

/* Each part's page counts, per copy of the paperdoll. */
typedef struct DollCount { const void *state; const cJSON *pages; int page, count; } DollCount;
static DollCount *dollCounts; static int dollCountN, dollCountCap;
static int *doll_count(const void *state, const cJSON *pages, int page)
{
    for (int i = 0; i < dollCountN; i++) if (dollCounts[i].state == state && dollCounts[i].pages == pages && dollCounts[i].page == page) return &dollCounts[i].count;
    if (dollCountN == dollCountCap) { dollCountCap = dollCountCap ? dollCountCap * 2 : 64; dollCounts = (DollCount *)realloc(dollCounts, sizeof(DollCount) * (size_t)dollCountCap); }
    dollCounts[dollCountN] = (DollCount){ state, pages, page, 0 };
    return &dollCounts[dollCountN++].count;
}

/* Their lists, read once per part. */
typedef struct DollPages { const cJSON *pages; Page *list; int count; } DollPages;
static DollPages *dollPages; static int dollPagesN, dollPagesCap;

/*
 * FireDollPartEvent: the first of a part's pages whose conditions are met
 * runs, with this paperdoll as "this paperdoll". A page set to an item (Put
 * In, Taken Out, Combined With An Item) runs only for that item; one set to a
 * part (Combined With A Part) only for that part.
 */
int events_fire_doll(cJSON *pages, int trigger, void *state, int part, int itemCategory, int itemId, int combinedPartId)
{
    DollPages *dp = NULL;
    for (int i = 0; i < dollPagesN; i++) if (dollPages[i].pages == pages) dp = &dollPages[i];
    if (!dp)
    {
        if (dollPagesN == dollPagesCap) { dollPagesCap = dollPagesCap ? dollPagesCap * 2 : 16; dollPages = (DollPages *)realloc(dollPages, sizeof(DollPages) * (size_t)dollPagesCap); }
        dp = &dollPages[dollPagesN++];
        dp->pages = pages; dp->count = cJSON_GetArraySize(pages);
        dp->list = (Page *)calloc((size_t)dp->count + 1, sizeof(Page));
        int i = 0;
        cJSON *p;
        cJSON_ArrayForEach(p, pages) { dp->list[i].cond = get(p, "Conditions"); dp->list[i].list = read_list(get(p, "Commands")); i++; }
    }
    for (int i = 0; i < dp->count; i++)
    {
        cJSON *c = dp->list[i].cond;
        if (num(c, "TriggerConditionBased", 0) == trigger)
        {
            cJSON *want = get(c, "TriggerItemReference");
            if ((trigger == 3 || trigger == 6 || trigger == 17) && want && num(want, "ItemId", -1) >= 0 && itemId >= 0
                && (num(want, "Category", -1) != itemCategory || num(want, "ItemId", -1) != itemId)) continue;
            if (trigger == 18 && num(c, "CombinedPartId", -1) >= 0 && num(c, "CombinedPartId", -1) != combinedPartId) continue;
        }
        int *fired = doll_count(state, pages, i);
        if (!conditions_met(c, trigger, *fired, -1)) continue;
        (*fired)++;
        if (dp->list[i].list.count > 0)
        {
            char key[48];
            snprintf(key, sizeof key, "doll:%p:%d", state, part);
            void *before = dollContext;
            dollContext = state;
            start_run_as(&dp->list[i].list, -1, 0, key);
            dollContext = before;
            return 1;
        }
    }
    return 0;
}

void events_request_quit(void) { quitRequested = 1; }

/* ---------------- Saving: the clock, and how many times each event page has fired ---------------- */

void events_save(cJSON *runtime)
{
    cJSON_AddNumberToObject(runtime, "Day", clockDay); cJSON_AddNumberToObject(runtime, "Hour", clockHour);
    cJSON_AddNumberToObject(runtime, "Minute", clockMinute); cJSON_AddNumberToObject(runtime, "Ticks", clockTicks);
    cJSON *fired = cJSON_CreateArray();
    for (int i = 0; i < ownerCount; i++)
    {
        Owner *o = &owners[i];
        char key[48];
        if (o->isMapEvent) snprintf(key, sizeof key, "Event:%d", o->eventId);
        else if (o->itemCategory) snprintf(key, sizeof key, "%s:%d", o->itemCategory == 5 ? "Container" : o->itemCategory == 3 ? "Book" : "ObjectDef", o->itemId);
        else snprintf(key, sizeof key, "Character:%d", o->characterId);
        for (int p = 0; p < o->pageCount; p++)
            if (o->pages[p].fired > 0)
            {
                cJSON *f = cJSON_CreateObject();
                cJSON_AddStringToObject(f, "Owner", key); cJSON_AddNumberToObject(f, "PageIndex", p); cJSON_AddNumberToObject(f, "Count", o->pages[p].fired);
                cJSON_AddItemToArray(fired, f);
            }
    }
    for (int i = 0; i < copyCountN; i++) /* each placed copy of an object: by its instance */
        if (copyCounts[i].count > 0 && world_thing_instance(copyCounts[i].uid) > 0)
        {
            cJSON *f = cJSON_CreateObject();
            char key[48];
            snprintf(key, sizeof key, "Object:%d", world_thing_instance(copyCounts[i].uid));
            cJSON_AddStringToObject(f, "Owner", key); cJSON_AddNumberToObject(f, "PageIndex", copyCounts[i].page); cJSON_AddNumberToObject(f, "Count", copyCounts[i].count);
            cJSON_AddItemToArray(fired, f);
        }
    cJSON_AddItemToObject(runtime, "FiredPages", fired);
}

void events_restore(cJSON *runtime)
{
    clockDay = num(runtime, "Day", clockDay); clockHour = num(runtime, "Hour", clockHour);
    clockMinute = num(runtime, "Minute", clockMinute); clockTicks = num(runtime, "Ticks", clockTicks);
    cJSON *f;
    cJSON_ArrayForEach(f, get(runtime, "FiredPages"))
    {
        const char *key = str(f, "Owner");
        int page = num(f, "PageIndex", -1), count = num(f, "Count", 0);
        const char *colon = strchr(key, ':');
        if (!colon || page < 0) continue;
        int id = atoi(colon + 1);
        if (!strncmp(key, "Object:", 7))
        {
            for (int i = 0; i < world_thing_count(); i++) { int uid = world_thing_uid_at(i); if (uid && world_thing_instance(uid) == id) *count_for(uid, page) = count; }
            continue;
        }
        for (int i = 0; i < ownerCount; i++)
        {
            Owner *o = &owners[i];
            int match = !strncmp(key, "Event:", 6) ? o->isMapEvent && o->eventId == id
                : !strncmp(key, "Character:", 10) ? !o->isMapEvent && !o->itemCategory && o->characterId == id
                : !strncmp(key, "Container:", 10) ? o->itemCategory == 5 && o->itemId == id
                : !strncmp(key, "Book:", 5) ? o->itemCategory == 3 && o->itemId == id
                : o->itemCategory == 4 && o->itemId == id;
            if (match && page < o->pageCount) { o->pages[page].fired = count; break; }
        }
    }
}

/* WhatIsHappening: why a save can't be made right now (NULL: it can). */
const char *events_save_blocker(void)
{
    static char why[120];
    if (events_cinema()) return "a cutscene is playing";
    if (dialog_showing()) return "a message is showing";
    for (int i = 0; i < MAX_RUNS; i++)
        if (runs[i].used && runs[i].waiting != W_NONE && runs[i].waiting != W_DOLL)
        {
            if (runs[i].waiting == W_WALK || runs[i].waiting == W_ACTION) { snprintf(why, sizeof why, "%s is still doing an event's command", world_actor_name(runs[i].walker)); return why; }
            return "an event is waiting";
        }
    if (vitals_game_over()) return "the game is over";
    if (savingForbidden) return "saving isn't allowed here";
    return NULL;
}

/* A new game (a save being loaded): every event, wait and count of the last one forgotten. */
void events_reset(void)
{
    for (int i = 0; i < MAX_RUNS; i++) free(runs[i].callers);
    memset(runs, 0, sizeof runs);
    free(owners); owners = NULL; ownerCount = 0;
    free(varDefs); varDefs = NULL; varDefCount = 0;
    free(commons); commons = NULL; commonCount = 0;
    pickedCount = 0;
    memset(warned, 0, sizeof warned);
    memset(effectTimers, 0, sizeof effectTimers);
    lastResult = 1;
    memset(answers, 0, sizeof answers);
    dollContext = lastDoll = NULL;
    memset(heldBy, 0, sizeof heldBy);
    savingForbidden = combatForbidden = keysForbidden = controlsLocked = quitRequested = 0; quakeMs = 0;
    statChangeCount = 0;
    functionRun = NULL;
    copyCountN = 0; fireCopy = 0;
    eventUnder = NULL; lastX = lastY = -1; started = 0; noArrival = 0; stayMs = 1000; alwaysMs = 0;
    memset(actorUnder, 0, sizeof actorUnder); memset(actorSeen, 0, sizeof actorSeen);
    customCount = 0; dollCountN = 0; dollPagesN = 0;
    clockDay = 0; clockHour = 6; clockMinute = 0; clockTicks = 0; timeRate = 1; clockMs = 0;
    ambientPlaying = -2; burnedTo = -1;
    playerCharacter = NULL;
    memset(&arrival, 0, sizeof arrival);
}

/* New Game (1) / Return To Title (2): asked of main, done between frames. */
static int restartRequested;
void events_request_restart(int toTitle) { restartRequested = toTitle ? 2 : 1; }
int events_restart_requested(void) { return restartRequested; }
void events_clear_restart(void) { restartRequested = 0; }

/* Resting: the hours pass at once (lights burn down by them as the clock moves on). */
void events_advance_minutes(int minutes) { clock_advance_minutes(minutes); }

/* Whether a thing's kind has By Combine Item pages (something dropped on it does something). */
int events_has_combine(int category, int itemId)
{
    for (int i = 0; i < ownerCount; i++)
    {
        Owner *o = &owners[i];
        if (o->itemCategory != category || o->itemId != itemId) continue;
        for (int k = 0; k < o->pageCount; k++) if (num(o->pages[k].cond, "TriggerConditionBased", 0) == T_COMBINE_ITEM) return 1;
    }
    return 0;
}

/* Something (category, itemId) dropped onto a thing - placed (uid) or carried (its kind): its By Combine Item pages, those for anything or for this. 1 = one ran. */
int events_combine(int uid, int ontoCategory, int ontoId, int category, int itemId)
{
    combining = 1; combineCategory = category; combineItemId = itemId;
    int ran = uid > 0 ? events_object_event(uid, T_COMBINE_ITEM, -1) : events_fire_item(ontoCategory, ontoId, T_COMBINE_ITEM);
    combining = 0;
    return ran;
}

/* Whether a thing's kind has pages for this trigger. */
int events_has_trigger(int category, int itemId, int trigger)
{
    for (int i = 0; i < ownerCount; i++)
    {
        Owner *o = &owners[i];
        if (o->itemCategory != category || o->itemId != itemId) continue;
        for (int k = 0; k < o->pageCount; k++) if (num(o->pages[k].cond, "TriggerConditionBased", 0) == trigger) return 1;
    }
    return 0;
}

/* By Item Dropped On It on a placed thing: pages for that item (or for any) answer. */
int events_dropped_on(int uid, int category, int itemId)
{
    combining = 1; combineCategory = category; combineItemId = itemId;
    int ran = events_object_event(uid, 3, -1);
    combining = 0;
    return ran;
}

/* By Drop Item on the map event of a cell (something put down there). */
int events_dropped_at_cell(int x, int y, int lift, int category, int itemId)
{
    Owner *o = event_at(x, y, lift / 5 + 1);
    if (!o) return 0;
    combining = 1; combineCategory = category; combineItemId = itemId;
    int ran = fire_pages(o, 3, -1, 0);
    combining = 0;
    return ran;
}

/* Ultima 8's By Coming Into View / By Leaving View: whether a character has a page set off so (only those are watched). */
int events_character_has_trigger(int characterId, int trigger)
{
    for (int i = 0; i < ownerCount; i++)
        if (!owners[i].isMapEvent && owners[i].itemCategory == 0 && owners[i].characterId == characterId)
        {
            for (int k = 0; k < owners[i].pageCount; k++) if (num(owners[i].pages[k].cond, "TriggerConditionBased", 0) == trigger) return 1;
            return 0;
        }
    return 0;
}
