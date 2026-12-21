/* The game's data read straight from its file into a cJSON tree, a piece at a time (jsonstream.c). */
#ifndef SANDCASTLE_JSONSTREAM_H
#define SANDCASTLE_JSONSTREAM_H
#include "../third_party/cJSON.h"
/* game.sdbx or a save (compressed or not): its tree, or NULL (damaged set if the file was there but couldn't be read) */
cJSON *json_stream_parse_file(const char *path, int *damaged);
#endif
