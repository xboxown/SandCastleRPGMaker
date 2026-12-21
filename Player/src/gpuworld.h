/* The world drawn by the graphics chip (b854 - the PS2; GPU_WORLD_TEST: any SDL machine, to compare the two).
 *
 * The world's pictures (ground, walls, things, people, cloud shadows) aren't painted into the game's picture by the processor:
 * they go on a list, and at platform_present the chip draws them from textures it keeps. The game's picture (pixels) is then a
 * see-through layer over them: only what's drawn over the world - words, windows, the pointer - its other pixels 0.
 * overGpu: this frame is drawn so (blend.h's mixing then keeps the layer's see-through parts right). Off - the world painted by
 * the processor as everywhere else: the title, Ultima 5's 3D dungeons, Ultima 8's Flip Screen, a world drawn over its seam, the CRT effect, a screenshot. */
#ifndef SANDCASTLE_GPUWORLD_H
#define SANDCASTLE_GPUWORLD_H
#if defined(PLATFORM_PS2) || defined(GPU_WORLD_TEST)
#define GPU_WORLD
#include <stdint.h>
struct Picture;
extern int overGpu;
int platform_gpu_ok(void);                       /* it can (no CRT effect) */
void platform_gpu_begin(uint32_t black);         /* a new world: the list emptied; the colour where nothing is */
void platform_gpu_clear(uint32_t *pixels);       /* the layer emptied: only the rows that had something on them */
void platform_gpu_off(void);                     /* this frame is the processor's */
/* p's box dw x dh at (x, y), only its columns i0..i1 and rows j0..j1. shade: the light on it (gen: which light, 0 none) */
void platform_gpu_draw(struct Picture *p, uint32_t gen, uint32_t (*shade)(uint32_t), int x, int y, int dw, int dh, int i0, int i1, int j0, int j1, int opacity, int mirror);
void platform_gpu_fill(int x0, int y0, int x1, int y1, uint32_t colour); /* a solid box, in its turn among them */
void platform_gpu_shift(int x, int y);           /* everything moved this frame (an earthquake) */
void platform_gpu_forget(struct Picture *p);     /* p is about to be freed */
#endif
#endif
