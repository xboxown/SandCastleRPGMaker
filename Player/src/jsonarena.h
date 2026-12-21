/* The game's data parsed into big blocks (jsonarena.c). */
#ifndef SANDCASTLE_JSONARENA_H
#define SANDCASTLE_JSONARENA_H
void json_arena_install(void);           /* once, at start: cJSON's allocations go through it */
void json_arena_begin(void);             /* a parse of the game's data starts */
void json_arena_end(const void *root);   /* ...and ended: its blocks are root's (NULL: it failed, they go back) */
void json_arena_release(const void *root); /* root was cJSON_Delete'd: its blocks back */
long json_arena_bytes(void);
#endif
