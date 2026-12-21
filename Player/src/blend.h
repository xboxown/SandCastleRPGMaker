/* Mixing colours without dividing (a 68k divide costs tens of cycles a pixel): alpha 0..255 taken as 0..256,
   red and blue mixed together in one multiply, green in another. Within one step of the exact "/ 255" result. */
#ifndef SANDCASTLE_BLEND_H
#define SANDCASTLE_BLEND_H
#include <stdint.h>
#include "gpuworld.h"

#ifdef GPU_WORLD
/* c, seen a/255, over a pixel of the see-through layer that isn't solid: how solid it is now, and its colour */
static inline uint32_t over_clear(uint32_t d, uint32_t c, uint32_t a)
{
    if (!(d >> 24)) return a << 24 | (c & 0xFFFFFFu);
    uint32_t under = (d >> 24) * (255 - a) / 255, n = a + under;
    if (!n) return 0;
    uint32_t r = (((c >> 16) & 255) * a + ((d >> 16) & 255) * under) / n, g = (((c >> 8) & 255) * a + ((d >> 8) & 255) * under) / n, b = ((c & 255) * a + (d & 255) * under) / n;
    return n << 24 | r << 16 | g << 8 | b;
}
#define OVER_GPU(d, c, a) if (overGpu && ((d) >> 24) != 255) { (d) = over_clear(d, c, (uint32_t)(a)); continue; }
#else
#define OVER_GPU(d, c, a)
#endif

/* c over d, c seen a/255 (the result opaque) */
static inline uint32_t blend_px(uint32_t d, uint32_t c, uint32_t a)
{
#ifdef GPU_WORLD
    if (overGpu && (d >> 24) != 255) return over_clear(d, c, a);
#endif
    uint32_t a1 = a + (a >> 7), k = 256 - a1;
    uint32_t rb = (((c & 0xFF00FFu) * a1 + (d & 0xFF00FFu) * k) >> 8) & 0xFF00FFu;
    uint32_t g = (((c & 0xFF00u) * a1 + (d & 0xFF00u) * k) >> 8) & 0xFF00u;
    return 0xFF000000u | rb | g;
}

/* x / 255 for 0 <= x <= 65535, exactly */
static inline uint32_t div255(uint32_t x) { return (x + 1 + (x >> 8)) >> 8; }

#endif
