// Headless KEGS driver (Sandcastle test harness): no window; a script feeds the mouse and keys and dumps the
// Super Hi-Res screen. Script lines: wait N (frames of 1/60 s) | move X Y | down | up | click X Y | dbl X Y
// | key A2CODE | shot FILE | mem FILE BANKADDR LEN | quit.  X, Y in Super Hi-Res pixels (320 x 200).
#include "defc.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern Kimage g_mainwin_kimage;
extern byte *g_slow_memory_ptr;
extern byte *g_memory_ptr;
extern word32 g_mem_size_total;
extern Engine_reg engine;

static int mx = 320, my = 200, mb = 0;
static void mouse(void) { adb_update_mouse(&g_mainwin_kimage, mx, my, mb, 1); }
static void frames(int n) { while(n-- > 0) { if(run_16ms() != 0) exit(0); mouse(); } }

static void dump(const char *f, word32 addr, word32 len)
{
	FILE *o = fopen(f, "wb");
	word32 i;
	if(!o) return;
	for(i = 0; i < len; i++) {
		word32 a = addr + i, bank = a >> 16;
		byte v = 0;
		if(bank == 0xe0 || bank == 0xe1) v = g_slow_memory_ptr[a & 0x1ffff];
		else if(a < g_mem_size_total) v = g_memory_ptr[a];
		fputc(v, o);
	}
	fclose(o);
}

int
main(int argc, char **argv)
{
	char line[512], a[256];
	int ret, x, y, n;
	const char *script = getenv("KEGS_SCRIPT");
	FILE *s;

	ret = parse_argv(argc, argv, 1);
	if(ret) exit(1);
	ret = kegs_init(32, 1024, 800, 1);
	if(ret) exit(1);
	s = script ? fopen(script, "r") : 0;
	if(!s) { printf("no KEGS_SCRIPT\n"); exit(1); }
	while(fgets(line, sizeof line, s)) {
		if(sscanf(line, "wait %d", &n) == 1) frames(n);
		else if(sscanf(line, "move %d %d", &x, &y) == 2) { mx = x * 2; my = y * 2; frames(2); }
		else if(sscanf(line, "click %d %d", &x, &y) == 2) { mx = x * 2; my = y * 2; frames(4); mb = 1; frames(4); mb = 0; frames(4); }
		else if(sscanf(line, "dbl %d %d", &x, &y) == 2) { mx = x * 2; my = y * 2; frames(4); mb = 1; frames(3); mb = 0; frames(3); mb = 1; frames(3); mb = 0; frames(4); }
		else if(strncmp(line, "down", 4) == 0) { mb = 1; frames(2); }
		else if(strncmp(line, "up", 2) == 0) { mb = 0; frames(2); }
		else if(sscanf(line, "tap %x", &n) == 1) { adb_physical_key_update(&g_mainwin_kimage, n, 0, 0); frames(2); adb_physical_key_update(&g_mainwin_kimage, n, 0, 1); frames(2); }
		else if(sscanf(line, "kdown %x", &n) == 1) adb_physical_key_update(&g_mainwin_kimage, n, 0, 0);	/* held (it repeats) */
		else if(sscanf(line, "kup %x", &n) == 1) adb_physical_key_update(&g_mainwin_kimage, n, 0, 1);
		else if(sscanf(line, "key %x", &n) == 1) { adb_physical_key_update(&g_mainwin_kimage, n, 0, 0); frames(4); adb_physical_key_update(&g_mainwin_kimage, n, 0, 1); frames(4); }
		else if(sscanf(line, "shot %255s", a) == 1) { dump(a, 0xe12000, 0x8000); printf("shot %s\n", a); fflush(stdout); }
		else if(sscanf(line, "mem %255s %x %x", a, &x, &y) == 3) dump(a, (word32)x, (word32)y);
		else if(sscanf(line, "regs %d", &n) == 1) {	// the CPU each frame, n frames
			while(n-- > 0) {
				printf("pc %06x a %04x x %04x y %04x s %04x d %04x b %02x p %03x\n", engine.kpc & 0xffffff, engine.acc, engine.xreg, engine.yreg, engine.stack, engine.direct, engine.dbank, engine.psr);
				frames(1);
			}
			fflush(stdout);
		}
		else if(sscanf(line, "watch %x %d", &x, &n) == 2) {	// PC log on; frame by frame until the byte at x changes, then the log saved
			byte was = g_memory_ptr[x];
			int f = 0;
			debug_logpc_on("on");
			while(f++ < n && g_memory_ptr[x] == was) frames(1);
			printf("watch %06x: %02x -> %02x after %d frames\n", x, was, g_memory_ptr[x], f);
			fflush(stdout);
			debug_logpc_save(""); debug_logpc_off("");
		}
		else if(sscanf(line, "watchcode %x %x %d", &x, &y, &n) == 3) {	// bytes x..y kept; PC log on; frame by frame until one changes
			static byte snap[0x40000];
			word32 a, len = (word32)(y - x), hit = 0;
			int f = 0;
			if(len > sizeof snap) len = sizeof snap;
			memcpy(snap, g_memory_ptr + x, len);
			debug_logpc_on("on");
			while(f++ < n && !hit) {
				frames(1);
				for(a = 0; a < len; a++) if(g_memory_ptr[x + a] != snap[a]) { hit = x + a; break; }
			}
			printf("watchcode: first change at %06x (%02x -> %02x) after %d frames\n", hit, hit ? snap[hit - x] : 0, hit ? g_memory_ptr[hit] : 0, f);
			fflush(stdout);
			debug_logpc_save(""); debug_logpc_off("");
		}
		else if(strncmp(line, "logon", 5) == 0) debug_logpc_on("on");
		else if(strncmp(line, "logsave", 7) == 0) { debug_logpc_save(""); debug_logpc_off(""); }
		else if(strncmp(line, "quit", 4) == 0) break;
	}
	exit(0);
}
