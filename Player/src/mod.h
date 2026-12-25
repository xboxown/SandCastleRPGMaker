#ifndef MOD_H
#define MOD_H
/* The Sound Composer's machine songs (b1069): ProTracker / PAMELA modules, and the PS2's VAG (mod.c). */

typedef struct ModSample { const signed char *data; long length, loopStart, loopLength; int volume, finetune; } ModSample;
typedef struct ModChannel
{
    const ModSample *sample; double pos; int period, target, portaSpeed, volume, pan, active;
    int fx, fxv, arpBase, vibPos, vibSpeed, vibDepth, delay, delayPeriod;
} ModChannel;
typedef struct Mod
{
    const unsigned char *data, *orders, *patterns; long size;
    int channels, length, order, row, tick, speed, tempo, rate, loop, ended, master, ledFilter, hasSettings;
    long tickFrames, tickLeft;
    ModSample samples[31];
    ModChannel ch[16];
} Mod;

/* The machine's audio filter (the Amiga's power-LED filter - platform_amiga_audio.c sets it); the song's wish, as it starts. */
extern void (*mod_filter_hook)(int on);

int mod_is(const unsigned char *d, long n);
int mod_open(Mod *m, const unsigned char *d, long n, int rate, int loop);
/* Stereo frames into out (2 shorts each); fewer at the end of a song that doesn't loop. */
long mod_render(Mod *m, short *out, long frames);
void mod_restart(Mod *m);

typedef struct Vag { const unsigned char *data; long size, at; int rate, s1, s2, have, next, ended; short block[28]; } Vag;
int vag_open(Vag *v, const unsigned char *d, long n);
long vag_render(Vag *v, short *mono, long frames);
void vag_restart(Vag *v);
#endif
