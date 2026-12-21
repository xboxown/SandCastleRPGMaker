/*
 * The PlayStation 2's own part of the player (built with PLATFORM_PS2, beside platform_sdl2.c):
 *  - start-up: the IOP's drivers (disc, memory card, USB keyboard and mouse, controller, sound);
 *  - the game's data on the disc: cdrom0:\DATA\, its files by short upper-case names (GAME.SDB...),
 *    the same rule the editor's ISO writer uses (Engine/Ps2Iso.cs: Ps2Name);
 *  - the saves on the memory card: mc0:/SANDCAST/<the game's folder>/;
 *  - the controller as the Windows game's keyboard and mouse (ps2_controller below).
 */
#ifdef PLATFORM_PS2
#include "platform.h"
#include <ctype.h>
#include <stdio.h>
#include <string.h>
#include <kernel.h>
#include <sifrpc.h>
#include <iopcontrol.h>
#include <loadfile.h>
#include <sbv_patches.h>
#include <ps2_filesystem_driver.h>
#include <ps2_joystick_driver.h>
#include <ps2_keyboard_driver.h>
#include <ps2_mouse_driver.h>
#include <ps2_audio_driver.h>
#include <libmc.h>
#undef fopen /* the real one, here */

static char dataRoot[64] = "cdrom0:\\DATA";
static int keyboardThere, mouseThere; /* their drivers loaded */

/* Drivers loaded, the data's place found (the disc - or, testing from a USB stick / host:, the folder the ELF is in). */
void ps2_boot(int argc, char **argv, char *folder, int folderSize)
{
    SifInitRpc(0);
    /* No reset of the I/O processor here: started from an ESR disc, a reset (to the console's own modules) loses ESR's
       disc reader - a real PS2 stopped on a purple screen (b567). */
    sbv_patch_enable_lmb();
    sbv_patch_disable_prefix_check();
    /* The drivers one by one - not init_ps2_filesystem_driver(), which also starts MX4SIO (an SD card in memory card slot 2):
       its card-detection thread polls the memory cards' bus for ever ("MX4SIO: Trying to init card", every second or two,
       and deinit_mx4sio_driver can't stop it) - time and bus taken from the memory cards for nothing. */
    init_poweroff_driver();
    init_fileXio_driver();
    int cards = init_memcard_driver(true);        /* the memory cards (sio2man, mcman, mcserv) */
    int usb = init_usb_driver(true);              /* USB storage (bdm, FAT) */
    int disc = init_cdfs_driver();                /* the disc */
    printf("Game: Storage drivers: memory card %d, USB %d, disc %d (0 or 1: loaded)\n", cards, usb, disc);
    int pads = init_joystick_driver(true);        /* the controller (padman) */
    int keys = init_keyboard_driver(true);        /* a USB keyboard - Ultima 6 projects need one */
    int mice = init_mouse_driver(true);           /* a USB mouse */
    int sound = init_audio_driver();
    keyboardThere = keys >= 0; mouseThere = mice >= 0;
    printf("Game: Drivers: controller %d, keyboard %d, mouse %d, sound %d (0 or 1: loaded, below 0: not)\n", pads, keys, mice, sound);
    const char *boot = argc > 0 && argv[0] ? argv[0] : "";
    if (strncmp(boot, "cdrom0:", 7) != 0 && boot[0])
    {
        /* Not from the disc (mass:/..., host:/...): the data beside the ELF, in DATA/. */
        char dir[256];
        snprintf(dir, sizeof dir, "%s", boot);
        char *slash = strrchr(dir, '/'), *back = strrchr(dir, '\\');
        if (back > slash) slash = back;
        if (slash) *slash = 0; else if (strchr(dir, ':')) strchr(dir, ':')[1] = 0;
        waitUntilDeviceIsReady(dir);
        snprintf(dataRoot, sizeof dataRoot, "%s/DATA", dir);
    }
    snprintf(folder, folderSize, "%s", dataRoot);
}

/* A file's name on the disc: upper case, 8 letters and a 3-letter ending (ISO 9660 level 1), ";1" on the disc. */
static void short_name(const char *name, char *out, int size)
{
    char base[16] = "", ext[8] = "";
    const char *dot = strrchr(name, '.');
    int b = 0, e = 0;
    for (const char *p = name; *p && p != dot && b < 8; p++) if (isalnum((unsigned char)*p) || *p == '_') base[b++] = (char)toupper((unsigned char)*p);
    if (dot) for (const char *p = dot + 1; *p && e < 3; p++) if (isalnum((unsigned char)*p) || *p == '_') ext[e++] = (char)toupper((unsigned char)*p);
    base[b] = 0; ext[e] = 0;
    snprintf(out, size, e ? "%s.%s" : "%s", base, ext);
}

/* ---------------- The memory cards: slot 1 only, and never a Free McBoot card ----------------
   The game sees only the card in slot 1 (mc0:) - slot 2 (mc1:), where Free McBoot's card usually is, doesn't exist for it.
   And if the card in slot 1 is a Free McBoot card (its folders on it), nothing is ever written to it: saving says
   "FMCB DETECTED." (error 113) - a damaged FMCB card can leave the console unable to start homebrew. */
/* A file there: opened for reading (stat() on the memory card says yes even for folders that aren't there). */
static int exists(const char *path) { FILE *f = fopen(path, "rb"); if (f) fclose(f); return f != NULL; }
void ps2_card_quiet(const char *path);
unsigned long ps2_micros(void);
int ps2_fmcb_on_card(void)
{
    /* the card looked at once for a whole save (a save writes several files: 11 reads each time was slow), again after 5 s */
    static int known = -1; static unsigned long knownAt;
    unsigned long now = ps2_micros();
    if (known >= 0 && now - knownAt < 5000000ul) return known;
    ps2_card_quiet("mc0:");
    knownAt = now; known = 0;
    static const char *SIGNS[] = { "mc0:/SYS-CONF/FREEMCB.CNF", "mc0:/SYS-CONF/FMCB_CFG.ELF", "mc0:/SYS-CONF/USBD.IRX",
                                   "mc0:/BEXEC-SYSTEM/osdmain.elf", "mc0:/BAEXEC-SYSTEM/osdmain.elf", "mc0:/BIEXEC-SYSTEM/osdmain.elf",
                                   "mc0:/BCEXEC-SYSTEM/osdmain.elf", "mc0:/BEEXEC-SYSTEM/osdmain.elf", "mc0:/BOOT/BOOT.ELF",
                                   "mc0:/FORTUNA/icon.icn", "mc0:/OPENTUNA/icon.icn" };
    for (size_t i = 0; i < sizeof SIGNS / sizeof SIGNS[0]; i++)
        if (exists(SIGNS[i])) { printf("Game: Memory card: Free McBoot found (%s) - not written to\n", SIGNS[i]); return known = 1; }
    return 0;
}
/* A path the game may write: on the card in slot 1, and that card not Free McBoot's. */
int ps2_may_write(const char *path)
{
    if (!strncmp(path, "mc1:", 4)) return 0;
    if (!strncmp(path, "mc0:", 4) && ps2_fmcb_on_card()) return 0;
    return 1;
}

/* fopen for the player on the PS2: a file of the game's data -> its place on the disc; anything else (the memory card) as it is. */
void ps2_card_quiet(const char *path);
FILE *ps2_fopen(const char *path, const char *mode)
{
    if (!strncmp(path, "mc1:", 4)) return NULL; /* slot 2: never seen */
    ps2_card_quiet(path);
    if (strpbrk(mode, "wa+") && !ps2_may_write(path)) return NULL;
    if (strncmp(path, dataRoot, strlen(dataRoot)) == 0)
    {
        const char *name = path + strlen(dataRoot);
        while (*name == '/' || *name == '\\') name++;
        char shortName[16], real[160];
        short_name(name, shortName, sizeof shortName);
        if (strncmp(dataRoot, "cdrom0:", 7) == 0) snprintf(real, sizeof real, "%s\\%s;1", dataRoot, shortName);
        else snprintf(real, sizeof real, "%s/%s", dataRoot, shortName);
        return fopen(real, mode);
    }
    return fopen(path, mode);
}

/* remove / rename on the PS2 (ps2_files.h): the controller quiet first for the memory card */
#undef remove
#undef rename
int ps2_remove(const char *path) { ps2_card_quiet(path); return remove(path); }
int ps2_rename(const char *from, const char *to)
{
    ps2_card_quiet(from);
    if (rename(from, to) == 0) return 0;
    /* the memory card's rename takes the new NAME only, in the same folder (mcman: "game.sav", not "mc0:/SANDCAST/save_1/game.sav")
       - with the whole path it refused and the save said "couldn't be written" (b853, real PS2) */
    const char *leaf = strrchr(to, '/');
    if (!strncmp(from, "mc0:", 4) && leaf)
    {
        /* the C library's rename isn't there for the memory card (with the whole path or the name only - b853): the memory card
           library's own (libmc: mcRename, the new name only, in the same folder) */
        static int mcReady;
        if (!mcReady) mcReady = mcInit(MC_TYPE_XMC) == 0 ? 1 : -1;
        int result = -99;
        if (mcReady > 0 && mcRename(0, 0, from + 4, leaf + 1) == 0) { mcSync(0, NULL, &result); if (result == 0) return 0; }
        printf("Game: card: rename %s -> %s failed (libmc %d, ready %d)\n", from, to, result, mcReady);
        return -1;
    }
    printf("Game: card: rename %s -> %s failed\n", from, to);
    return -1;
}

/* The saves' picture in the console's memory card browser: a boy in swim trunks, hands on his waist (tools/ps2_save_icon.py). Written
   once a save is safely there, if it isn't already; no room for it - the save is good without. */
extern const unsigned char ps2_icon_boy[], ps2_icon_sys[]; extern const unsigned int ps2_icon_boy_size, ps2_icon_sys_size;
static int icon_file(const char *folder, const char *name, const unsigned char *data, unsigned size)
{
    char path[96];
    snprintf(path, sizeof path, "%s/%s", folder, name);
    FILE *f = fopen(path, "rb");
    if (f)
    {
        fseek(f, 0, SEEK_END); long there = ftell(f); fclose(f);
        if (there == (long)size) return 1;
    }
    f = fopen(path, "wb");
    if (!f) return 0;
    int ok = fwrite(data, 1, size, f) == size;
    if (fclose(f) != 0) ok = 0;
    if (!ok) remove(path);
    return ok;
}
void ps2_save_icon(const char *folder)
{
    if (strncmp(folder, "mc0:", 4) != 0 || !ps2_may_write(folder)) return;
    ps2_card_quiet(folder);
    int ok = icon_file(folder, "boy.ico", ps2_icon_boy, ps2_icon_boy_size) && icon_file(folder, "icon.sys", ps2_icon_sys, ps2_icon_sys_size);
    printf("Game: Save icon: %s\n", ok ? "on the card" : "not written (no room?)");
}

/* The saves: on the memory card in slot 1, in the game's own folder. */
const char *ps2_saves_folder(void) { return "mc0:/SANDCAST"; }

long ps2_free_memory_mb(void) { return 32; }

/* ---------------- Sound: the PS2's own sound tasks (not SDL's) ----------------
   The EE runs the highest-priority task that is ready, and never shares time between the rest - with SDL's sound task
   the game's own task kept the processor, and the sound chip replayed its last piece over and over. So:
   - the mixer: above the game, wakes when the sound chip has room, mixes 1024 frames (23 ms) and goes back to sleep;
     it never reads the disc;
   - the reader (sound.c's sound_decode_ahead): between the two, reads and decodes what's playing ahead of the mixer
     into each sound's own buffer (a second and a half of music), waiting on the disc while the game runs. */
#include <audsrv.h>
#define MIX_FRAMES 1024
static AudioFill ps2Fill;
static int audioLock = -1, decoderLock = -1, decoderWake = -1;
static int gamePriority = -1; /* the game's own task's priority (the mixer 2 above it, the reader 1 above) */
static int16_t mixBuffer[MIX_FRAMES * 2] __attribute__((aligned(64)));
static unsigned char mixerStack[0x8000] __attribute__((aligned(16))), readerStack[0x10000] __attribute__((aligned(16)));
extern void *_gp;
int sound_decode_ahead(int fresh);

static int make_sema(int start, int most) { ee_sema_t s; memset(&s, 0, sizeof s); s.init_count = start; s.max_count = most; return CreateSema(&s); }
static int start_task(void (*run)(void *), void *stack, int size, int priority)
{
    ee_thread_t t; memset(&t, 0, sizeof t);
    t.func = (void *)run; t.stack = stack; t.stack_size = size; t.gp_reg = &_gp; t.initial_priority = priority;
    int id = CreateThread(&t);
    if (id >= 0) StartThread(id, NULL);
    return id;
}

static void mixer_task(void *unused)
{
    (void)unused;
    for (;;)
    {
        audsrv_wait_audio(sizeof mixBuffer);   /* asleep until the sound chip has room */
        WaitSema(audioLock);
        ps2Fill(mixBuffer, MIX_FRAMES);
        SignalSema(audioLock);
        audsrv_play_audio((const char *)mixBuffer, sizeof mixBuffer);
        SignalSema(decoderWake);               /* the reader: top the buffers up */
    }
}

static void reader_task(void *unused)
{
    (void)unused;
    for (;;)
    {
        if (sound_decode_ahead(1)) while (sound_decode_ahead(0)) { } /* until every sound has 1.5 s ahead (and a little more) */
        WaitSema(decoderWake);
    }
}

void ps2_decoder_lock(void) { if (decoderLock >= 0) WaitSema(decoderLock); }
void ps2_decoder_unlock(void) { if (decoderLock >= 0) SignalSema(decoderLock); }
void ps2_decoder_wake(void) { if (decoderWake >= 0) SignalSema(decoderWake); }

const char *platform_audio_name(void) { return "PS2 audsrv"; }
void platform_audio_route(int which) { (void)which; }

int platform_audio_open(int rate, AudioFill fill)
{
    /* 48,000 Hz: the sound chip's own rate (b578). At any other rate audsrv changes the rate itself, on the I/O processor -
       the same small processor that reads the disc and the controller. The mixer here changes each sound's rate anyway. */
    (void)rate; rate = 48000;
    struct audsrv_fmt_t format;
    format.freq = rate; format.bits = 16; format.channels = 2;
    if (audsrv_set_format(&format) != 0) { printf("Game: Sound chip: format refused (%s)\n", audsrv_get_error_string()); return 0; }
    audsrv_set_volume(MAX_VOLUME);
    ps2Fill = fill;
    audioLock = make_sema(1, 1); decoderLock = make_sema(1, 1); decoderWake = make_sema(0, 1);
    ee_thread_status_t me; memset(&me, 0, sizeof me);
    ReferThreadStatus(GetThreadId(), &me);
    int game = me.current_priority;
    if (game < 3) { game = 3; ChangeThreadPriority(GetThreadId(), game); } /* room above the game for the two */
    printf("Game: Sound tasks: game at priority %d, mixer %d, reader %d\n", game, game - 2, game - 1);
    if (start_task(reader_task, readerStack, sizeof readerStack, game - 1) < 0 || start_task(mixer_task, mixerStack, sizeof mixerStack, game - 2) < 0) return 0;
    gamePriority = game;
    return rate;
}

void platform_audio_close(void) { audsrv_stop_audio(); }
/* The game's hold on the sound (b576): while it holds it, it runs above the reader - so the reader can never keep it
   from letting go while the mixer waits (a real PS2: the mixer stuck behind the game, the sound chip replaying its
   last piece over and over). Only the game's own task calls these. */
void platform_audio_lock(void)
{
    if (audioLock < 0) return;
    if (gamePriority >= 0) ChangeThreadPriority(GetThreadId(), gamePriority - 2);
    WaitSema(audioLock);
}
void platform_audio_unlock(void)
{
    if (audioLock < 0) return;
    SignalSema(audioLock);
    if (gamePriority >= 0) ChangeThreadPriority(GetThreadId(), gamePriority);
}

/* ---------------- The controller in port 1, read straight from the PS2's pad library ----------------
   Not through SDL: SDL loads the controller driver a second time (we load it in ps2_boot), fails, and then sees no
   controller at all ("0 controllers seen" - b568, nothing answered). libpad is how PS2 games read theirs. */
#include <libpad.h>
#include <timer.h>
static char padArea[256] __attribute__((aligned(64)));
static int padOpened, padReopenNow; /* padReopenNow: closed for the memory card - opened again at once, not after a second */
static unsigned padAskedAt; /* when the sticks were last asked for (ms), 0 never */

/* The memory card and the controller share the PS2's SIO2 bus. With the controller's port open, its driver (freepad, on
   the I/O processor) keeps sending on that bus by itself, and a memory card read or write in the middle of it never
   finished: "freepad: DMA Busy" over and over, the game frozen on the Save screen, its sound repeating (b853, real PS2).
   So the port is closed before the game touches the memory card, and opened again at the next controller read - card
   work is all done inside one frame (the Save screen's list, a save, a load), between two reads. */
void ps2_card_quiet(const char *path)
{
    if (!path || strncmp(path, "mc", 2) != 0) return;
    if (!padOpened) return;
    padPortClose(0, 0);
    padOpened = 0;
    padReopenNow = 1;
}

static unsigned pad_ms(void) { unsigned t = (unsigned)(GetTimerSystemTime() / (kBUSCLK / 1000)); return t ? t : 1; }

/* The buttons held (PAD_CROSS... set when held) and the sticks (0..255, 128 the middle); 0 while there's no controller,
   or while what it sends can't be trusted (b576: a real PS2's controller, found again, sent "every button held" for a moment -
   Triangle = the inventory opened by itself - and came back with its sticks off). */
int ps2_pad_read(unsigned *buttons, int *lx, int *ly, int *rx, int *ry)
{
    if (!padOpened)
    {
        static unsigned lastTry;
        unsigned now = pad_ms();
        if (lastTry && now - lastTry < 1000 && !padReopenNow) return 0;
        lastTry = now;
        if (padPortOpen(0, 0, padArea) == 0) return 0;
        padOpened = 1;
        if (!padReopenNow) printf("Game: Controller: port 1 opened\n");
        padReopenNow = 0;
        padAskedAt = 0; /* the sticks asked on again (a port opened anew starts digital) */
    }
    /* STABLE, or FINDCTP1 (read fine, the controller's modes not asked yet - PS2SDK's own pad sample reads in both); never
       while it's being found or changing mode (FINDPAD, EXECCMD, ERROR). b578: b.ok is NOT a "the read is good" flag - it's
       the controller's first answer byte (0xFF on a real PS2): b577 refused every read for it and the controller was dead. */
    int state = padGetState(0, 0);
    if (state != PAD_STATE_STABLE && state != PAD_STATE_FINDCTP1) return 0;
    struct padButtonStatus b;
    if (padRead(0, 0, &b) == 0) return 0;
    int analog = (b.mode >> 4) == 7;
    /* The sticks on (a DualShock 2), locked so the Analog button can't turn them off - and asked again whenever they're found
       off (a controller found again starts with them off), once a second at most, and only once the last ask has finished. */
    if (!analog)
    {
        unsigned now = pad_ms();
        if ((!padAskedAt || now - padAskedAt >= 1000) && padGetReqState(0, 0) != PAD_RSTAT_BUSY && padInfoMode(0, 0, PAD_MODETABLE, -1) > 0)
        {
            padAskedAt = now;
            padSetMainMode(0, 0, PAD_MMODE_DUALSHOCK, PAD_MMODE_LOCK);
            printf("Game: Controller: sticks asked on\n");
        }
    }
    unsigned held = 0xFFFFu ^ b.btns; /* the PS2 sends 0 for a button held */
    if (held == 0xFFFFu) return 0;     /* every button at once: not a hand - a controller between modes */
    *buttons = held;
    *lx = analog ? b.ljoy_h : 128; *ly = analog ? b.ljoy_v : 128;
    *rx = analog ? b.rjoy_h : 128; *ry = analog ? b.rjoy_v : 128;
    return 1;
}

/* ---------------- A USB keyboard and mouse ----------------
   Read here, as the controller is: SDL's PS2 port has neither (their drivers loaded, nothing ever read them). */
#include <libkbd.h>
#include <libmouse.h>
#ifndef PS2KBD_READMODE_RAW
#define PS2KBD_READMODE_RAW 2
#define PS2KBD_NONBLOCKING 0
#endif
/* The next key pressed or let go: its USB code (the same numbers as SDL's scancodes). 0: none waiting. */
int ps2_keyboard_read(int *code, int *down)
{
    static int ready;
    if (!keyboardThere) return 0;
    if (!ready)
    {
        ready = 1;
        PS2KbdSetReadmode(PS2KBD_READMODE_RAW); PS2KbdSetBlockingMode(PS2KBD_NONBLOCKING); PS2KbdFlushBuffer();
        printf("Game: Keyboard: being read\n");
    }
    PS2KbdRawKey k; memset(&k, 0, sizeof k);
    PS2KbdReadRaw(&k);
    if (k.state != 0xF0 && k.state != 0xF1) return 0;
    *code = k.key; *down = k.state == 0xF1;
    { static int told; if (!told) { told = 1; printf("Game: Keyboard: first key %d\n", k.key); } }
    return 1;
}
/* How far the mouse moved since the last time, and its buttons held (1 left, 2 right). 0: no mouse plugged in. */
int ps2_mouse_read(int *dx, int *dy, unsigned *buttons)
{
    static int ready, there; static unsigned askedAt;
    if (!mouseThere) return 0;
    if (!ready) { ready = 1; PS2MouseSetReadMode(0 /* how far it moved */); }
    unsigned now = pad_ms();
    if (!askedAt || (!there && now - askedAt > 2000)) /* one plugged in later is found too */
    {
        askedAt = now;
        int was = there; there = PS2MouseEnum() > 0;
        if (there && !was) printf("Game: Mouse: found\n");
    }
    if (!there) return 0;
    static PS2MouseData m __attribute__((aligned(64)));
    memset(&m, 0, sizeof m);
    PS2MouseRead(&m);
    *dx = m.x; *dy = m.y; *buttons = m.buttons & 3u;
    return 1;
}

/* Microseconds since start-up (the EE's bus-clock timer). */
#include <timer.h>
unsigned long ps2_micros(void) { return (unsigned long)(GetTimerSystemTime() / (kBUSCLK / 1000000)); }

/* The PS2 has 32 MB: running out is told (PCSX2's log says who asked, and for how much) - never a silent write to nothing.
   build_ps2.sh links these in place of malloc / calloc / realloc / memset (-Wl,--wrap=...). */
#include <stdlib.h>
#include <malloc.h>
#include <debug.h>
/* What the game has taken from the heap so far, in KB (with the program itself, 32 MB in all). */
long ps2_memory_used_kb(void) { struct mallinfo m = mallinfo(); return (long)(m.uordblks / 1024); }
static int ranOut; /* memory ran out at some point: what a stop then says */

/* A character's whole square in one colour (BGR): the screen is 80 x 28 of them, scr_putchar's place in pixels */
static void solid_char(int x, int y, u32 colour) { scr_setbgcolor(colour); scr_putchar(x * 8, y * 8, colour, ' '); scr_setbgcolor(0x401000); }

/* The game can't go on: the reason on the TV (PS2SDK's text screen), and it waits there - never a black screen. */
void ps2_stop_screen(const char *heading, const char *text)
{
    printf("Game: STOPPED - %s: %s\n", heading, text);
    init_scr();
    scr_setbgcolor(0x401000); /* dark blue */
    scr_setfontcolor(0xffffff);
    scr_clear();
    scr_setXY(2, 3);
    scr_printf("  %s\n\n", heading);
    if (ranOut)
        scr_printf("  This game needs more memory than the PlayStation 2 has\n  (32 MB in all, about 24 MB of it for the game).\n\n"
                   "  In the editor, make the game smaller - fewer or smaller\n  maps, sprites, pictures and sounds - and build it again.\n\n");
    for (const char *line = text; *line; )
    {
        int n = (int)strcspn(line, "\n");
        if (n > 58) n = 58; /* the screen's width */
        scr_printf("  %.*s\n", n, line);
        line += n;
        if (*line == '\n') line++;
    }
    scr_printf("\n\n  Switch the PlayStation 2 off, or press its Reset button.\n");
    /* The Amiga's Guru Meditation, on this blue: a red frame round the whole screen, on and off - and the C64's cursor, a solid
       square, blinking under the last line (the user's own idea, 2026-12-20). */
    audsrv_stop_audio(); /* (else its last moment plays over and over) */
    scr_setCursor(0);
    int cx = 2, cy = scr_getY() + 1;
    if (cy > 24) cy = 24;
    for (unsigned tick = 0; ; tick++)
    {
        int red = (tick / 4) % 2 == 0, square = (tick / 2) % 2 == 0; /* the frame every 0.7 s, the cursor every third of one (20 of the C64's 60ths) */
        if (tick % 4 == 0)
        {
            const u32 c = red ? 0x0000FF : 0x401000;
            for (int x = 0; x < 80; x++) { solid_char(x, 0, c); solid_char(x, 1, c); solid_char(x, 26, c); solid_char(x, 27, c); } /* (two thick: some TVs hide the very edge) */
            for (int y = 2; y < 26; y++) { solid_char(0, y, c); solid_char(1, y, c); solid_char(78, y, c); solid_char(79, y, c); }
        }
        if (tick % 2 == 0) solid_char(cx, cy, square ? 0xFFFFFF : 0x401000);
        unsigned long from = ps2_micros();
        while (ps2_micros() - from < 167000ul) { }
    }
}

/* SDL has gsKit set aside 2 x (2 MB + 256 KB) for each frame's drawing commands; a frame of ours needs ~100 KB (gsKit sends off what
   it has and goes on, should the room run out). 4 MB of the PS2's 32 back (b854). */
struct gsGlobal *__real_gsKit_init_global_custom(int oneshot, int persistent);
struct gsGlobal *__wrap_gsKit_init_global_custom(int oneshot, int persistent)
{
    (void)oneshot; (void)persistent;
    return __real_gsKit_init_global_custom(320 * 1024, 32 * 1024);
}

void *__real_malloc(size_t n); void *__real_calloc(size_t n, size_t size); void *__real_realloc(void *p, size_t n); void *__real_memset(void *d, int c, size_t n);
static void out_of_memory(const char *what, size_t n, void *caller) { ranOut = 1; printf("Game: OUT OF MEMORY - %s of %lu bytes, asked at %p\n", what, (unsigned long)n, caller); }
void *__wrap_malloc(size_t n) { void *p = __real_malloc(n); if (!p && n) out_of_memory("malloc", n, __builtin_return_address(0)); return p; }
void *__wrap_calloc(size_t n, size_t size) { void *p = __real_calloc(n, size); if (!p && n && size) out_of_memory("calloc", n * size, __builtin_return_address(0)); return p; }
void *__wrap_realloc(void *old, size_t n) { void *p = __real_realloc(old, n); if (!p && n) out_of_memory("realloc", n, __builtin_return_address(0)); return p; }
void *__wrap_memset(void *d, int c, size_t n)
{
    if (!d && n)
    {
        /* memory that was never had, about to be written: on a real PS2 that is a crash - stopped here with the reason instead */
        char where[80];
        printf("Game: memset of %lu bytes on NULL, at %p\n", (unsigned long)n, __builtin_return_address(0));
        snprintf(where, sizeof where, "(%lu bytes at %p)", (unsigned long)n, __builtin_return_address(0));
        ranOut = 1;
        ps2_stop_screen("Out of memory", where);
    }
    return __real_memset(d, c, n);
}
#endif
