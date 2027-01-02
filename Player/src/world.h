/*
 * The game world in the player: the map (its floors), the things on it, the
 * characters, the main player; drawing it as the Windows engine does, and
 * walking by Exult's rules. (Milestone 1: a world to walk in.)
 */
#ifndef SANDCASTLE_WORLD_H
#define SANDCASTLE_WORLD_H

#include <stdint.h>
#include "../third_party/cJSON.h"

/* Loads <folder>/game.json and sprites.json; 0 on failure (why in world_error()). */
int world_load(const char *folder);
int world_build(cJSON *root);   /* from a save's data */
void world_reset(void);
const char *world_error(void);
const char *world_title(void);

/* The direction keys held now (dx, dy: -1, 0 or 1; the latest pressed wins), and the time passed. */
void world_update(int dx, int dy, double seconds);

/* Draws the 320 x 200 view into pixels (0xAARRGGBB). */
void world_draw(uint32_t *pixels, uint32_t ms);

/* ---- The characters, for events (actor 0 is the main player, 1.. the others on the map) ---- */
#include "pictures.h"
int world_actor_count(void);
int world_actor_by_character(int characterId);   /* -1 when not on this map */
int world_actor_character(int actor);
const Sprite *world_actor_face(int actor);
int world_actor_in_sight(int actor);
int world_actor_at(int screenX, int screenY);    /* the last frame drawn; -1 for none */
int world_direction_of(const char *name);        /* "North".."NorthWest" -> 0..7, "" -> -1 */
int world_set_pose(int actor, const char *pose, int facing);
int world_has_pose(int actor, const char *pose);
int world_actor_drawn_rect(int actor, int *x, int *y, int *w, int *h);
int world_actor_pose_is(int actor, const char *pose);
int world_pose_ms(int actor, const char *pose);  /* its length as it faces now (500 without art) */
int world_teleport(int actor, int x, int y);
void world_player_cell(int *x, int *y, int *onFloor);
void world_turn_to_player(int actor);
const char *world_map_name(void);
int world_light_strength(int *gives);
void world_actor_pixel(int actor, double *px, double *py);
int world_tile_w(void);
int world_tile_h(void);
int world_map_w(void);
int world_map_h(void);
int world_walk_blocked(int actor);
int world_on_screen(double px, double py, double margin);
void world_view_center(double *x, double *y);
int world_indoors(void);
void world_camera_hold(int held, double x, double y);
void world_map_view_area(int x0, int y0, int w, int h); /* Peer: Show Map View round the party (w 0: the whole map) */
void world_camera_center(double *x, double *y);
void world_camera_follow(int actor);
void world_eye_cell(int *x, int *y, int *onFloor);
int world_actor_gone(int actor);
void world_actor_remove(int actor);
void world_actor_place(int actor, int x, int y, int onFloor);
void world_change_look(int actor, int other);        /* other -1: its own look again */
void world_thing_look(int uid, const Sprite *sprite);
void world_thing_move(int uid, int x, int y, int onFloor);
void world_door_set(int uid, const char *state);
int world_set_tile(int x, int y, int onFloor, int tile);
int world_get_tile(int x, int y, int onFloor);
int world_effect_start(const Sprite *sprite, int follows, int cellX, int cellY);   /* follows: an actor, or -1 for the cell */
void world_effect_stop(int id);
void world_hit_outline(int actor);
int world_actor_lift(int actor);
int world_character_source(int characterId);
int world_thing_hp(int uid, int initial);
void world_thing_set_hp(int uid, int hp);
int world_thing_z(int uid);
int world_thing_floor(int uid);
int world_thing_spent(int uid);
int world_thing_belongs_to(int uid);
void world_thing_set_belongs(int uid, int characterId);
int world_trap_sprung(int uid);
void world_trap_set_sprung(int uid);
int world_thing_facing(int uid);
void world_thing_set_facing(int uid, int facing);
void world_camera(double *x, double *y);
void world_maybe_bleed(int actor, int damage);
void world_death_blood(int actor);          /* Ultima 6: blood under a body where it died */
int world_death_blood_at(int cx, int cy);   /* Ultima 6: a death's blood on this cell (Look) */
/* A map that wraps around: distances the short way round (pixels, cells). */
double world_wrap_dx(double dx);
double world_wrap_dy(double dy);
int world_wrap_cells_x(int d);
int world_wrap_cells_y(int d);
int world_wraps(void);
void world_update_bleeding(double ms);
void world_set_key_check(int (*check)(int actor, int doorUid));
void world_set_door_breaker(int (*breaks)(int actor, int doorUid, int locked), void (*bash)(int actor, int doorUid));
void world_lock_own_doors(int actor, int cells);
int world_heading_to_seat(int actor);
void world_thing_break_glass(int uid, const Sprite *broken);
void world_thing_center(int uid, double *px, double *py);
int world_things_near(double px, double py, double reach, int *out, int max);
void world_effect_once(const Sprite *sprite, int cellX, int cellY);
void world_blit(uint32_t *pixels, const Picture *picture, int x, int y, int w, int h);
void world_blit_alpha(uint32_t *pixels, const Picture *picture, int x, int y, int w, int h, int opacity);
const Sprite *world_item_look(int category, int itemId, int lit, int spent, int locked, int quantity, int liquid);
const Sprite *world_thing_sprite(int uid);
void world_screen_cell(int sx, int sy, int *x, int *y, int *onFloor);
int world_reachable(int x, int y, int z);
void world_thing_set_flying(int uid, int lift);
void world_actor_joined(int actor, const Sprite *sprite, int frame);   /* a monster's joined look (its frame by who touches it), NULL: its poses */
int world_reachable_thing(int uid);   /* Exult is_grabable for a thing on the map (its own box) */
void world_thing_add_quantity(int uid, int n);
int world_thing_quantity(int uid);
int world_thing_at_cell(int category, int itemId, int x, int y, int except);
/* 0: where it would rest is out of reach (behind a wall) - it stays where it was. */
int world_thing_drop_at(int uid, int screenX, int screenY, int onFloor);
/* Saving and loading. */
void world_save(cJSON *map, cJSON *runtime, cJSON *(*extra)(int uid, cJSON *entry));
void world_restore_player(cJSON *runtime);
cJSON *world_thing_placed(int uid);
int world_spot_top(int uid);                 /* things on it (b1104): the top thing's object id, -1 none */
int world_spot_has(int uid, int objectId);   /* 1 if a thing (objectId; -1 any) lies on one of its spots (b1116) */
int world_spot_any(int objectId);            /* 1 if any placed holder here has such a thing on it (b1116) */
int world_spot_free_for(int objectId);       /* 1 if some placed holder here has a free spot that takes it (Use: "On what?" - b1122) */
int world_spot_take(int uid);                /* Get: the top thing off (its id, -1 none) */
int world_spot_put(int uid, int objectId);   /* a thing put on its first free spot that takes it: 1 */
int world_spot_put_at(int x, int y, int objectId); /* on whichever object on that cell takes it: its uid, 0 none */
int world_thing_count(void);
int world_thing_uid_at(int i);
const char *world_actor_name(int actor);
void world_actor_set_movement(int actor, int kind); /* Change Movement (b1176) */
int world_creature_length(int actor, int delta, int setTo); /* Character Kit Grow / Shorten / Set Length (b1176) */
int world_creature_segments(int actor);
void world_kit_fire_character(int characterId, int trigger); /* a Character Kit creature's event pages for this trigger (b1179) */
void world_kit_hp_changed(int characterId, int before, int after);
int world_add_actor(cJSON *character, int x, int y, int onFloor);
int world_body_of(int characterId);
int world_thing_open(int uid);
void world_thing_set_open(int uid, int open);
int world_thing_lit(int uid);
void world_thing_set_lit(int uid, int lit);
void world_thing_set_spent(int uid, int spent);
int world_thing_stage(int uid);
int world_thing_stage_count(int uid);
void world_thing_set_stage(int uid, int stage);
double world_thing_grow(int uid, double minutes);
void world_thing_set_grow(int uid, double minutes);
int world_thing_liquid(int uid);
void world_thing_set_liquid(int uid, int liquid);
int world_thing_is_liquid(int uid); /* a liquid container (a bucket, a bottle) */
void world_thing_set_frame(int uid, int frame);
cJSON *world_thing_entry(int uid);
int world_thing_by_instance(int instanceId);
int world_things_of_type(int type, int *out, int max);
void world_actor_place_lift(int actor, int x, int y, int lift);
void world_player_units(int *ux, int *uy);
void world_player_pixel(double *px, double *py);
void world_thing_become(int uid, int objectId);
void world_ground(int cx, int cy, int *tile, int *walk, int *wet);
int world_units_x(void);
int world_units_y(void);
int world_thing_vehicle(int uid);
void world_thing_box(int uid, int *l, int *tp, int *w, int *d, int *z, int *h);
int world_thing_solid(int uid);
int world_thing_kind(int uid);
int world_things_in(int l, int tp, int w, int d, int *out, int max);
void world_floor_things_ready(void);
int world_floor_things_in(int l, int tp, int w, int d, int *out, int max); /* only tile objects, traps and lights */
void world_actor_foot(int actor, int *l, int *tp, int *w, int *d, int *lift, int *h);
const char *world_blocked(int l, int tp, int w, int d, int zFrom, int zTo, const int *uids, int nu, const int *actors, int na);
void world_shift_thing(int uid, int dx, int dy, int dz);
void world_turn_thing(int uid, int quarters, double cx, double cy);
void world_shift_actor(int actor, double dx, double dy, int dz);
void world_actor_set_facing(int actor, int facing);
int world_actor_facing_of(int actor);
int world_line_clear(double fromX, double fromY, int fromLift, double toX, double toY);
int world_sound_clear(double fromX, double fromY, int fromLift, double toX, double toY); /* the same for a sound: "Sound can pass through" lets it */
void world_draw_sprite(uint32_t *pixels, const Sprite *sprite, double x, double y, int lift, uint32_t ms);
int world_put_body(int actor, int x, int y, int onFloor);
#include <stddef.h>
int world_tile_key(int x, int y, int onFloor, char *key, size_t size);
void world_light_state(int uid, int *lit, int *spent, double *burnLeft);
void world_set_light_state(int uid, int lit, int spent, double burnLeft);
int world_light_spent(int uid);
void world_light_lit_now(int uid);
void world_burn_lights(double minutes);
void *world_thing_own_contents(int uid);   /* a cJSON array, or NULL */
int world_lever_on(int objectId, int on);
int world_door_open_any(int objectId, int open);
/* Chairs and beds: sitting / lying down, getting up, the Sit and Sleep schedules, the main character's walk-up-and-sit. */
int world_go_to_furniture(int actor, int bed, int onlyUid);
int world_go_to_chair_within(int actor, int tiles);   /* the closest free chair it can reach within that many tiles */
int world_arrive_furniture(int actor);      /* 1 seated, -1 the spot was taken meanwhile, 0 wasn't heading for one */
void world_stand_up(int actor);
int world_seated(int actor);
int world_seated_on(int actor);
int world_thing_occupied(int uid);
int world_in_bed(int actor);
int world_player_sit(int uid);
int world_player_sitting_down(void);
void world_cancel_player_sit(void);
void world_hit(int sx, int sy, int *actor, int *uid);
int world_thing_type(int uid);
/* A chair's or bed's own event pages (By Enter / By Exit when someone sits or gets up) - events.c. */
void world_furniture_event(int uid, int trigger, int actor);
/* Using things: doors, lights, covers. */
int world_thing_object_id(int uid);
int world_thing_instance(int uid);
void world_door_state(int uid, int *open, int *locked);
void world_door_open(int uid);
int world_door_by_hand(int uid);                  /* a double-click or someone walking through can open it */
int world_door_close(int uid);                    /* 0: someone is in the doorway */
void world_door_set_locked(int uid, int locked);
int world_light_lit(int uid);
void world_light_set(int uid, int lit);
int world_bed_under_cover(int uid);
int world_nearest_bed(void);
void world_bark_thing(int uid, const char *text, int ms);
int world_actor_facing(int actor);
/* Walk To Location: a way there (A* by Exult's walking rules), walked at the player's pace; 0 when there's none just now. floor 0 = any. */
int world_walk_to(int actor, int x, int y, int floor, int beside);
void world_kit_struck(int actor); /* a creature's leader strikes: its bite picture a moment (b1187) */
int world_walking(int actor);
void world_hit_box(int sx, int sy, int *actor, int *uid);
void world_free_spot_near(int actor, int *x, int *y);
int world_actor_walking_now(int actor);
int world_actor_stationary(int actor);   /* Moves on: Stationary - never moves */
int world_keys_held(void); /* a direction key held (it takes over from an event's walk) */
void world_draw_stats(int *thingsOnMap, int *drawnLast);
int world_hearing_at(double drawnX, double drawnY, double *volume, double *balance);   /* Exult's sound positions: 0 too far */
void world_sound_from_actor(int resourceId, int actor);   /* heard from where they are (the main character: as it is) */
void world_sound_at_thing(int resourceId, int uid);       /* heard from a thing on the map */
int world_actor_heard(int actor);
void world_sound_at_point(int resourceId, double px, double py, int lift);   /* heard from a point on the map */                         /* within hearing (24 tiles) */
void world_camera_origin(double *x, double *y);   /* the view's top-left in world pixels */
uint32_t world_shade_colour(uint32_t c);   /* a colour under the sky's light (for what is drawn under it: clouds) */   /* for the timing diary */
void world_keys_let_go(void);   /* the game paused or Cinema Mode began: no direction counts as held till pressed again */
void world_walk_cancel(int actor);
void world_spawn_now(void *spawn);                  /* a monster egg hatching in play (eggs.c) */
int world_floor_of_lift(int lift);
void world_levitate(int actor, double seconds);     /* Levitate (a spell) */
void world_levitation_update(double ms);
void world_actor_cell(int actor, int *x, int *y, int *onFloor);
int world_can_stand(int actor, int x, int y, int onFloor);
/* Things on the map (uid: a thing's own number while the game runs; category: Book 3, Object 4, Container 5). */
int world_find_object(int instanceId, int objectId, int x, int y);
int world_find_item(int category, int itemId, int x, int y);
/* Find Thing's handles: an object's own number on the map, a book's or container's 1000000 + its number; -1 none */
int world_thing_handle(int uid);
int world_thing_by_handle(int handle);                                   /* -1: not on the map */
int world_find_nearest(int category, int itemId, int x, int y, int onFloor); /* the same floor first, then the fewest cells */
int world_thing_on_top(int x, int y, int onFloor);                       /* the highest thing there (not tiles or roofs) */
int world_thing_there(int uid);
void world_thing_info(int uid, int *category, int *itemId, int *quantity, int *x, int *y, int *instanceId);
void world_thing_remove(int uid);
int world_thing_put(int category, int itemId, int quantity, int x, int y, int onFloor);
/* Where a placed thing is exactly: its cell, its offsets within it, its lift. */
void world_thing_spot(int uid, int *x, int *y, int *offX, int *offY, int *z);
int world_thing_kit_body(int uid);
int world_kit_piece(int body, int category, int itemId, int nth); /* "KitPiece:Object:71:0" (b905) */  /* a piece of an Object Kit: its body (0 none) */
int world_kit_object(int body);     /* the body's Custom object (its Object Kit) */
int world_kit_lift(int body);
void world_kit_settle(void);       /* every Object Kit lying on the map without its body: built round it */       /* the whole body lifted: its Custom object's uid, put where it was (-1 none) */
/* drag.cc "put back the rest": a copy of a thing (even one since picked up), so many of it, exactly at that spot. Its uid (-1: none). */
int world_thing_copy_at(int fromUid, int quantity, int x, int y, int offX, int offY, int z);
int world_pose_length(int actor, const char *pose);
void world_face_cell(int actor, int x, int y, const char *pose);
void world_settle_on_squares(double ms);
/* Words over someone's head for a while (Show Bark), drawn by world_draw_barks over everything. */
void world_bark(int actor, const char *text, int ms);
void world_bark_font(int actor, const char *text, int ms, const char *font);
void world_draw_barks(uint32_t *pixels);
/* The game (game.json) as read, kept while the game runs (a cJSON root). */
void *world_json(void);
double world_weight_on(int uid);   /* objects, containers and people resting on a placed thing (Weight On Object) */
int world_raise_platform(int uid, int dir);      /* Ultima 8's Move Platform: one lift, with all on it */
/* Things that fly and bounce (Burst): one thrown (map pixels, a lift, speeds in pixels a second), each frame, bursting on death. */
struct Item;
int world_hurl(struct Item *gift, double x, double y, int lift, double vx, double vy, double vz);
void world_hurled_update(double ms);
void world_burst_on_death(int characterId, int actor);
void world_hurled_reset(void);
void world_u8_liquids(double ms);                /* Ultima 8: water and lava, each frame the game runs */
int world_u8_player_hidden(void);
void world_u8_new_map(void);
int world_u8_follow_by_leap(int actor);         /* a follower climbing after the player: 1 = seen to */
void world_u8_toggle_kneel(void);
void world_u8_dodge(int roll, int left);       /* Crusader: a roll (2 cells) or a side-step (1) left or right */
int world_u8_swap(int actor);                  /* Crusader: the player and this character change places */
int world_u8_in_air(void);
/* Ultima 6 (u6.c): the world seen through the HUD's Game View at (x, y), w x h on the screen, the avatar in its middle. */
void world_set_view(int x, int y, int w, int h);
/* After the window opens (main.c): the view the screen's size, as Fill the screen may have widened it (not Ultima 6's Game View). */
void world_screen_opened(void);
/* Ultima 8 (world.c): the Avatar's speed this frame, a jump, where it is drawn on the screen. */
int world_u8(void);
void world_u8_set_speed(double factor);
void world_u8_jump(int dx, int dy, int up);
void world_u8_player_screen(double *x, double *y);
void world_u8_facing_vector(int *dx, int *dy);
int world_u8_running(void);
int world_u8_jumping(void);
int world_u8_stepping(void);
int world_u8_was_moving(void);
void world_u8_landing(int on);                 /* a thrown thing landing: no reach asked */
int world_u8_beside(int actor);                /* close enough to talk (32) */
int world_u8_reaches_actor(int actor);         /* close enough to hand them something (128) */
int world_u8_can_throw_to(int cellX, int cellY, int rangeUnits); /* 1 yes, 0 too far, -1 in the way */
void world_camera_now(double *x, double *y);
void world_screen_to_map(double sx, double sy, double *mx, double *my);
void world_map_to_screen(double mx, double my, double *sx, double *sy);
void world_draw_center(uint32_t *pixels, const Picture *pic, double mx, double my, double rise);
/* Ultima 6: can the avatar see this square now (line of sight; 1 when it's off)? */
int world_square_seen(int x, int y);

/* Ultima 6 / 5: a square whose tile stops arrows, bolts and spells (Tile Properties). */
int world_blocks_missiles(int x, int y);

/* Ultima 6 / 5: the number under a stack (more than one) at the bottom-centre of a box. */
void world_draw_quantity(uint32_t *pixels, int quantity, int x, int y, int w, int h, uint32_t ms);

/* A character's Idle look facing south (NULL if they aren't on this map). */
const Sprite *world_character_idle_south(int characterId);

/* Ultima 6's vehicles (U6GameWindow.Ride.cs): Use on one beside you boards it (1 if it was one); Use on yourself while riding gets off. */
int world_u6_board(int uid);
int world_u6_leave(void);
int world_riding(void);

/* Ultima 5's whole-square steps and time (U6GameWindow.U6Combat.cs). */
void world_player_snap_center(void);
int world_cliff_between(int fx, int fy, int tx, int ty);
int world_player_square_free(int tx, int ty); /* 1 free, 2 a character in the way, 0 blocked */
void world_player_ask_aside(int dx, int dy);
int world_u5_turn_minutes(void);

/* Ultima 5's 3D dungeons, wind and gem (world.c). */
int world_in_dungeon(void);
int world_dungeon_facing(void);
void world_dungeon_set_facing(int f);
int world_dungeon_wall(int x, int y, const char *side, int slot);   /* side N/S/E/W; slot -1: read it */
int world_edge_stops(int fx, int fy, int tx, int ty, int player);   /* 0 none, 1 cliff, 2 wall, 3 locked */
void world_draw_map_view(uint32_t *pixels, int mark);
int world_riding_sails(void);

int world_ground_clear(int x0, int y0, int x1, int y1, int sound); /* Ultima 6: the ground between (forest, mountains) */
int world_sight_line_clear(int x0, int y0, int x1, int y1); /* nothing stops sight between them (Drop, Move) */
#endif
