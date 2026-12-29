/*
 * What characters carry, as the Windows engine keeps it (InventoryModel,
 * GameTestWindow.Interaction/Weight/Objects): each character's things with
 * the slots they're in (hands, backpack, pouch, worn...), containers with
 * what's inside, and Exult's rules for taking something (Actor::add,
 * drag.cc Check_weight): 2 x Strength for the party, ammo to its slot, a
 * container to its Location slot or a hand, anything else into the backpack
 * or pouch if it fits, else a free hand.
 */
#ifndef SANDCASTLE_ITEMS_H
#define SANDCASTLE_ITEMS_H

enum { CAT_BOOK = 3, CAT_OBJECT = 4, CAT_CONTAINER = 5 };

typedef struct Item Item;

void items_load(void);

/* Anyone in the party (the main character too) carries one - in a slot, a bag, a bag in a bag. */
int items_party_has(int category, int itemId);
/* This character carries one, anywhere on them. */
int items_carries(int characterId, int category, int itemId);

/* A loose thing, not anyone's yet: a fresh one (a container with its Starting Contents). */
Item *items_make(int category, int itemId, int quantity);
void items_free(Item *item);
int items_category(const Item *item);
int items_item_id(const Item *item);
int items_quantity(const Item *item);

/* Actor::add as for a drop on them (weight, ammo slot, container slot, backpack / pouch, hands): 1 = they have it now (the item is theirs), 0 = refused (why in items_refusal). */
int items_give_to(int characterId, Item *item);
const char *items_refusal(void);
/* Ultima 6: a bag's cells are full (Container Editor's Across x Down, less the first - the bag itself); excluding: already inside. */
int u6_bag_full(const Item *bag, const Item *excluding);
/* Ultima 6's Rest: one food (not a drink) eaten from what they carry, at any depth; 1 eaten. */
int items_eat_one_food(int characterId); /* the food eaten: its object id + 1 (0: none) */
/* Items Inside, Item Charges: a carried bag by name, a carried thing of a kind, what's in a bag (counted / taken), charges. */
Item *items_carried_named(int characterId, const char *name);
Item *items_carried_kind(int characterId, int category, int itemId);
int items_inside(Item *bag, int category, int itemId, int remove);
int items_charges(const Item *it);
void items_set_charges(Item *it, int charges);

/* TakeFromCarrier: this many out of everything they carry (at any depth); 0 when they haven't that many (nothing taken). The things taken go into out (up to max). */
int items_take(int characterId, int category, int itemId, int quantity, Item **out, int max, int *taken);

/* Gifts made from nothing (MakeGifts): a stackable thing as one stack, else one each. */
int items_make_gifts(int category, int itemId, int quantity, Item **out, int max);

/* Whether it can be lifted at all: an object marked not Portable, a container marked Too Heavy (Can Be Picked off). */
int items_can_lift(int category, int itemId);

/* The party: the main character and whoever has joined. */
int items_in_party(int characterId);

/* A container (or anything) put down on the map keeps what it is; picked up again, it comes back as it was. */
void items_park(int uid, Item *item);
Item *items_unpark(int uid, int category, int itemId, int quantity);
void items_repark(int uid, Item *item);

/* How many of it they carry / the party carries (stacks counted), and the party's money in the first currency's units. */
int items_count(int characterId, int category, int itemId);
int items_party_count(int category, int itemId);
#include "../third_party/cJSON.h"
double items_party_money(cJSON *objects, cJSON *currencies);

/* Lights: their state carried with them; lit ones in hands (for the dark); burning down. */
void items_light_state(const Item *it, int *lit, int *spent, double *burnLeft);
void items_set_light_state(Item *it, int lit, int spent, double burnLeft);
int items_hand_lights(int characterId, int *brightness, int *gives);
void items_burn_lights(double minutes);

/* Game conditions: equipped, carried but not worn, how many (category -1: anything). */
int items_equipped(int characterId, int category, int itemId);
int items_carried_not_worn(int characterId, int category, int itemId);
int items_count_any(int characterId, int category, int itemId);
int items_party_count_any(int category, int itemId);

void items_set_in_party(int characterId, int join);
int items_count_in(const Item *container, int category, int itemId);
void items_empty(Item *container);
void items_put_in(Item *container, Item *it);
void items_set_locked(Item *it, int locked);
Item *items_strip(int characterId);
cJSON *items_weapon(int characterId, Item **item);
int items_armor(int characterId, cJSON **out, int max);
cJSON *items_use_ammo(int characterId, const char *family);
int items_use_charge(int characterId, Item *weapon, int charges, int goneWhenEmpty);
void items_use_one(int characterId, Item *it);
void items_spill(Item *box, int x, int y, int onFloor);
void items_spill_on(Item *box, const int *xs, const int *ys, int cells, int x, int y, int onFloor);

/* ---- Magic weapons and armor (Engine/MagicItems.cs): bonus kinds as MagicBonusKind ---- */
enum { MB_STAT = 0, MB_DEFENSE = 1, MB_DAMAGE = 2, MB_REACH = 3, MB_LIGHT = 4 };
int items_cursed(const Item *it);
void items_set_cursed(Item *it, int cursed);
const char *items_cursed_text(const Item *it);
int items_bonuses(const Item *it, int *kinds, int *stats, int *amounts, int max);
int items_worn(int characterId, Item **out, int max);
int items_magic_total(int characterId, int kind, int statId);
int items_reach(int characterId);
int items_magic_immune(int characterId, int type);
int items_worn_cursed(int characterId, const Item *it);
void items_enchant(Item *it, int kind, int statId, int amount);
int items_enchant_count(const Item *it);
void items_clear_enchants(Item *it);
int items_instance_id(const Item *it);
int items_magic_event(int objectId, int unequip);
Item *items_take_off(int characterId, Item *it);
int items_count_free(int characterId, int category, int itemId);

/* ---- The inventory windows (gumps.c) ---- */
Item *items_in_slot(int characterId, int slotKey);           /* built-in 0..14, custom 100 + its id */
int items_slot_shown(int characterId, int slotKey);
int items_loose(int characterId, Item **out, int max);       /* the backpack list */
int items_contents(Item *container, Item ***list);
void items_spot(const Item *it, double *x, double *y);
void items_set_spot(Item *it, double x, double y, int autoPlaced);
int items_unplaced(const Item *it);
int items_auto_placed(const Item *it);
int items_is_locked(const Item *it);
void items_light(const Item *it, int *lit, int *spent);
int items_stack_at_top(Item *container, Item *it);
/* Where it is: 1 on a character (holder NULL: in a slot or loose), 2 lying on the map, 3 in a container on the map, 0 nowhere. */
int items_where(const Item *it, int *characterId, Item **holder, int *slotKey);
int items_carrier_of(const Item *it);
typedef struct ItemPlace { int characterId, slotKey, index; Item *holder; } ItemPlace;
int items_detach(Item *it, ItemPlace *from);
void items_restore(const ItemPlace *from, Item *it);
void items_detach_done(const ItemPlace *from, int category, int itemId);
/* Where it is now (as items_detach would note it), without taking it out; 0: nowhere carried. */
int items_place_of(const Item *it, ItemPlace *place);
/* drag.cc's split-off copy of a stack: so many of it, everything else the same (no contents, its paperdoll fresh). */
Item *items_copy_stack(const Item *it, int quantity);
void items_set_quantity(Item *it, int quantity);
/* Ultima 6 / 5's HUD: the carried cell a thing was put in (HudCellRuntime; -1: the first free one). */
int items_hud_cell(const Item *it);
/* Ultima 6 / 5: the most one stack of this object holds (Object Editor > Bundle - MostInStack). */
int items_most_in_stack(int itemId);
/* Two-handed (Object Editor): it takes both hands. */
int items_is_two_handed(const Item *it);
void items_set_hud_cell(Item *it, int cell);
/* The rest of a split stack put back where it was (a new id of that place's own). */
void items_put_back_copy(const ItemPlace *place, Item *copy);
int items_check_weight(int characterId, const Item *it);
int items_fits_slot(int characterId, const Item *it, int slotKey);
int items_slot_free(int characterId, int slotKey);
int items_equip_at(int characterId, Item *it, int slotKey);
int items_put_into(Item *bag, Item *it, int atSpot, double x, double y);
Item *items_parked(int uid, int category, int itemId, int quantity);
int items_is_magic_locked(const Item *it);   /* Ultima 6: magically locked (b845) */
void items_set_magic_locked(Item *it, int on);
int items_is_open(const Item *it);           /* Ultima 6: a box on the map opened by Use */
void items_set_open(Item *it, int on);
const Item *items_parked_peek(int uid);      /* the thing parked under a map uid, or NULL (nothing made) */
int items_alive(const Item *it);
int items_use_light(Item *it);
void items_weights(int characterId, double *carried, double *max);
double items_equipped_weight(int characterId, const Item *except);
int items_equipped_noise(int characterId); /* b1095: worn weapons' and armour's Noise */ /* Ultima 6: what they wear and hold (b847) */
int items_strength(int characterId);
int items_weighed(int characterId);                                 /* the player or a party member */
double items_weight_of(const Item *it);              /* its weight, with what's inside (ItemWeights.WeightOf) */
double items_own_weight(int category, int itemId);   /* one of it, empty */
int items_stackable(int category, int itemId);
void *items_doll(const Item *it);
void items_set_doll(Item *it, void *doll);
int items_parked_uid(const Item *it);
void items_become(Item *it, int itemId);
void items_use_up_one(Item *it);
Item *items_find_doll(const void *doll, int *uid);
/* Saving. */
cJSON *items_item_json(const Item *it);
Item *items_read_json(cJSON *json);
void items_save(cJSON *characters);
void items_reset(void);
Item *items_body_from_json(cJSON *contents);
Item *items_death_drops(int characterId, Item *body, int (*roll)(int)); /* not human: its DeathDrops by chance */
void items_add_loose(int characterId, Item *it);
int items_take_all(Item *container, Item **out, int max);
void items_add_carrier(cJSON *character);
int items_knows_spell(const Item *it, const char *name);
void items_learn_spell(Item *it, const char *name);
int items_charges_now(const Item *it);          /* as they stand: not used yet - what it starts with */
void items_set_charges_now(Item *it, int charges);
int items_spent(const Item *it);
void items_set_spent(Item *it, int spent);
int items_carried_objects(int characterId, Item **out, int max);
int items_carried_all(int characterId, Item **out, int max);
int items_keys_set(const Item *it);
void items_mark_keys_set(Item *it);
int items_key_count(const Item *it);
int items_has_key(const Item *it, int keyId);
void items_add_key(Item *it, int keyId);
int items_holds(const Item *container, const Item *it);
int items_liquid(const Item *it, int fallback);
void items_set_liquid(Item *it, int liquid);
cJSON *items_save_thing(int uid, cJSON *entry);
int items_locked(const Item *it, int byDefault);
int items_carries_key(int characterId, int keyId);
int items_lockpick(int characterId);
int items_equip(int characterId, int category, int itemId, Item **dropped, int *droppedCount);
int items_unequip(int characterId, int category, int itemId, Item **dropped);
int items_take_from(Item *container, int characterId, int category, int itemId, int quantity);

/* Its name, for the log. */
const char *items_name(int category, int itemId);

#endif
