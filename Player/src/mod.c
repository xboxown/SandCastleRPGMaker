/*
 * The Sound Composer's Amiga songs (Task E, b1069): a ProTracker module replayer - "M.K." (Paula's 4 channels), "6CHN" / "8CHN"
 * (the Vampire V4's PAMELA: 8 channels) and "16CH". Played as Paula plays: each channel's sample stepped at the Amiga clock /
 * its period, 8-bit signed, its volume 0-64; channels 1 + 4 left, 2 + 3 right (PAMELA's 5-8 likewise, by its own pan); speed
 * and tempo (Fxx), arpeggio (0xy), slides (1xx / 2xx), tone portamento (3xx), vibrato (4xy), volume slide (Axy), position jump
 * (Bxx), set volume (Cxx), pattern break (Dxx), extended E (fine slides, note cut / delay, retrigger). Mixed to 16-bit stereo.
 */
#include <stdlib.h>
#include <string.h>
#include "mod.h"

#define AMIGA_CLOCK 3546895.0

static int be16(const unsigned char *p) { return p[0] << 8 | p[1]; }
void (*mod_filter_hook)(int on) = 0;

static const short SINE[32] = { 0, 24, 49, 74, 97, 120, 141, 161, 180, 197, 212, 224, 235, 244, 250, 253, 255, 253, 250, 244, 235, 224, 212, 197, 180, 161, 141, 120, 97, 74, 49, 24 };
static const short PERIODS[36] = { 856, 808, 762, 720, 678, 640, 604, 570, 538, 508, 480, 453, 428, 404, 381, 360, 339, 320, 302, 285, 269, 254, 240, 226, 214, 202, 190, 180, 170, 160, 151, 143, 135, 127, 120, 113 };

int mod_is(const unsigned char *d, long n)
{
    if (n < 1084) return 0;
    const unsigned char *t = d + 1080;
    return !memcmp(t, "M.K.", 4) || !memcmp(t, "M!K!", 4) || !memcmp(t, "FLT4", 4) || !memcmp(t, "4CHN", 4) || !memcmp(t, "6CHN", 4) || !memcmp(t, "8CHN", 4) || !memcmp(t, "16CH", 4) || !memcmp(t, "FLT8", 4);
}

int mod_open(Mod *m, const unsigned char *d, long n, int rate, int loop)
{
    memset(m, 0, sizeof *m);
    if (!mod_is(d, n)) return 0;
    const unsigned char *t = d + 1080;
    m->channels = !memcmp(t, "6CHN", 4) ? 6 : !memcmp(t, "8CHN", 4) || !memcmp(t, "FLT8", 4) ? 8 : !memcmp(t, "16CH", 4) ? 16 : 4;
    m->data = d; m->size = n; m->rate = rate; m->loop = loop;
    m->length = d[950] ? d[950] : 1;
    m->orders = d + 952;
    int patterns = 0;
    for (int i = 0; i < 128; i++) if (d[952 + i] + 1 > patterns) patterns = d[952 + i] + 1;
    m->patterns = d + 1084;
    long sampleAt = 1084 + (long)patterns * 64 * 4 * m->channels;
    for (int i = 0; i < 31; i++)
    {
        const unsigned char *h = d + 20 + i * 30;
        ModSample *s = &m->samples[i];
        s->length = be16(h + 22) * 2L;
        s->finetune = h[24] & 15;
        s->volume = h[25] > 64 ? 64 : h[25];
        s->loopStart = be16(h + 26) * 2L;
        s->loopLength = be16(h + 28) * 2L;
        if (sampleAt + s->length > n) s->length = n - sampleAt > 0 ? n - sampleAt : 0;
        s->data = (const signed char *)(d + sampleAt);
        sampleAt += be16(h + 22) * 2L;
        if (s->loopStart + s->loopLength > s->length) s->loopLength = s->length - s->loopStart > 0 ? s->length - s->loopStart : 0;
    }
    m->speed = 6; m->tempo = 125;
    m->tickFrames = rate * 5 / (m->tempo * 2);
    for (int c = 0; c < m->channels; c++) m->ch[c].pan = (c % 4 == 0 || c % 4 == 3) ? 64 : 192; /* Paula's: 1 + 4 left, 2 + 3 right */
    m->master = 128;
    /* The Sound Composer's settings block at the end ("SCND" - ComposerExport): stereo / mono, separation, the LED filter,
       the master, each channel's pan */
    long tail = 12 + m->channels;
    if (sampleAt + tail <= n && !memcmp(d + n - tail, "SCND", 4) && d[n - tail + 4] == 1 && d[n - tail + 11] == m->channels)
    {
        const unsigned char *b = d + n - tail;
        int stereo = b[6], sep = b[7] > 100 ? 100 : b[7];
        m->ledFilter = b[8]; m->master = b[10] > 128 ? 128 : b[10]; m->hasSettings = 1;
        for (int c = 0; c < m->channels; c++)
        {
            int pan = b[12 + c] - 128; /* -128..127 */
            m->ch[c].pan = stereo ? 128 + pan * sep / 100 : 128;
        }
    }
    if (m->hasSettings && mod_filter_hook) mod_filter_hook(m->ledFilter);
    m->tick = m->speed; /* the first row read at once */
    return 1;
}

static void row(Mod *m)
{
    const unsigned char *p = m->patterns + ((long)m->orders[m->order] * 64 + m->row) * 4 * m->channels;
    int jumpTo = -1, breakTo = -1;
    for (int c = 0; c < m->channels; c++, p += 4)
    {
        ModChannel *ch = &m->ch[c];
        int sample = (p[0] & 0xF0) | (p[2] >> 4), period = (p[0] & 15) << 8 | p[1], fx = p[2] & 15, fxv = p[3];
        ch->fx = fx; ch->fxv = fxv; ch->delay = 0;
        if (sample > 0 && sample <= 31) { ch->sample = &m->samples[sample - 1]; ch->volume = ch->sample->volume; }
        if (fx == 0xE && fxv >> 4 == 0xD) { ch->delay = fxv & 15; ch->delayPeriod = period; continue; }
        if (period && ch->sample)
        {
            if (fx == 3 || fx == 5) ch->target = period;
            else { ch->period = period; ch->pos = 0; ch->active = 1; ch->vibPos = 0; }
        }
        ch->arpBase = ch->period;
        switch (fx)
        {
            case 3: if (fxv) ch->portaSpeed = fxv; break;
            case 4: if (fxv & 15) ch->vibDepth = fxv & 15; if (fxv >> 4) ch->vibSpeed = fxv >> 4; break;
            case 9: if (ch->sample && fxv * 256L < ch->sample->length) ch->pos = fxv * 256.0; break;
            case 0xB: jumpTo = fxv; break;
            case 0xC: ch->volume = fxv > 64 ? 64 : fxv; break;
            case 0xD: breakTo = (fxv >> 4) * 10 + (fxv & 15); break;
            case 0xE:
                switch (fxv >> 4)
                {
                    case 1: ch->period -= fxv & 15; if (ch->period < 113) ch->period = 113; break;
                    case 2: ch->period += fxv & 15; if (ch->period > 856) ch->period = 856; break;
                    case 0xA: ch->volume += fxv & 15; if (ch->volume > 64) ch->volume = 64; break;
                    case 0xB: ch->volume -= fxv & 15; if (ch->volume < 0) ch->volume = 0; break;
                }
                break;
            case 0xF:
                if (fxv == 0) { m->ended = 1; break; }
                if (fxv < 32) m->speed = fxv; else { m->tempo = fxv; m->tickFrames = m->rate * 5 / (m->tempo * 2); }
                break;
        }
    }
    if (jumpTo >= 0 || breakTo >= 0)
    {
        m->order = jumpTo >= 0 ? jumpTo : m->order + 1;
        m->row = breakTo >= 0 && breakTo < 64 ? breakTo : 0;
    }
    else if (++m->row >= 64) { m->row = 0; m->order++; }
    if (m->order >= m->length) { if (m->loop) m->order = 0; else m->ended = 1; }
}

static void effects(Mod *m)
{
    for (int c = 0; c < m->channels; c++)
    {
        ModChannel *ch = &m->ch[c];
        int fx = ch->fx, fxv = ch->fxv;
        switch (fx)
        {
            case 0:
                if (fxv)
                {
                    int step = m->tick % 3, semis = step == 1 ? fxv >> 4 : step == 2 ? fxv & 15 : 0;
                    int base = 0; for (int i = 0; i < 36; i++) if (PERIODS[i] <= ch->arpBase) { base = i; break; }
                    int idx = base + semis; if (idx > 35) idx = 35;
                    ch->period = semis ? PERIODS[idx] : ch->arpBase;
                }
                break;
            case 1: ch->period -= fxv; if (ch->period < 113) ch->period = 113; break;
            case 2: ch->period += fxv; if (ch->period > 856) ch->period = 856; break;
            case 3: case 5:
                if (ch->target)
                {
                    if (ch->period < ch->target) { ch->period += ch->portaSpeed; if (ch->period > ch->target) ch->period = ch->target; }
                    else if (ch->period > ch->target) { ch->period -= ch->portaSpeed; if (ch->period < ch->target) ch->period = ch->target; }
                }
                if (fx == 5) goto volslide;
                break;
            case 4: case 6:
                ch->vibPos = (ch->vibPos + ch->vibSpeed) & 63;
                if (fx == 6) goto volslide;
                break;
            case 0xA:
            volslide:
                if (fxv >> 4) { ch->volume += fxv >> 4; if (ch->volume > 64) ch->volume = 64; }
                else { ch->volume -= fxv & 15; if (ch->volume < 0) ch->volume = 0; }
                break;
            case 0xE:
                if (fxv >> 4 == 0xC && m->tick == (fxv & 15)) ch->volume = 0;
                if (fxv >> 4 == 9 && (fxv & 15) && m->tick % (fxv & 15) == 0) ch->pos = 0;
                if (fxv >> 4 == 0xD && m->tick == ch->delay && ch->delayPeriod && ch->sample) { ch->period = ch->delayPeriod; ch->pos = 0; ch->active = 1; }
                break;
        }
    }
}

long mod_render(Mod *m, short *out, long frames)
{
    long made = 0;
    while (made < frames)
    {
        if (m->tickLeft == 0)
        {
            if (m->ended) break;
            if (++m->tick >= m->speed) { m->tick = 0; row(m); if (m->ended && !m->loop) {} }
            else effects(m);
            m->tickLeft = m->tickFrames;
        }
        long n = frames - made < m->tickLeft ? frames - made : m->tickLeft;
        for (long i = 0; i < n; i++)
        {
            int l = 0, r = 0;
            for (int c = 0; c < m->channels; c++)
            {
                ModChannel *ch = &m->ch[c];
                const ModSample *s = ch->sample;
                if (!ch->active || !s || s->length <= 2 || ch->period <= 0) continue;
                long at = (long)ch->pos;
                if (at >= s->length)
                {
                    if (s->loopLength > 2) { ch->pos = s->loopStart + (ch->pos - s->length) - (long)((ch->pos - s->length) / s->loopLength) * s->loopLength; at = (long)ch->pos; if (at >= s->length) at = s->loopStart; }
                    else { ch->active = 0; continue; }
                }
                if (s->loopLength > 2 && at >= s->loopStart + s->loopLength) { ch->pos -= s->loopLength; at = (long)ch->pos; }
                int v = s->data[at] * ch->volume * m->master >> 7; /* -8192..8128 */
                l += v * (256 - ch->pan) >> 7;
                r += v * ch->pan >> 7;
                int period = ch->period;
                if (ch->fx == 4 || ch->fx == 6) period += SINE[ch->vibPos & 31] * ch->vibDepth / 128 * ((ch->vibPos & 32) ? -1 : 1);
                if (period < 50) period = 50;
                ch->pos += AMIGA_CLOCK / period / m->rate;
            }
            int div = m->channels > 4 ? 4 : 2; /* more channels: a little quieter each, as PAMELA's mix */
            l /= div; r /= div;
            out[2 * (made + i)] = (short)(l > 32767 ? 32767 : l < -32768 ? -32768 : l);
            out[2 * (made + i) + 1] = (short)(r > 32767 ? 32767 : r < -32768 ? -32768 : r);
        }
        made += n;
        m->tickLeft -= n;
    }
    return made;
}

void mod_restart(Mod *m)
{
    const unsigned char *d = m->data; long n = m->size; int rate = m->rate, loop = m->loop;
    void (*hook)(int) = mod_filter_hook;
    mod_filter_hook = 0; /* (the filter is set once, as the song starts) */
    mod_open(m, d, n, rate, loop);
    mod_filter_hook = hook;
}

/* ---------------- the PS2's SPU2 ADPCM (VAG) ---------------- */

static long be32(const unsigned char *p) { return (long)p[0] << 24 | (long)p[1] << 16 | (long)p[2] << 8 | p[3]; }

int vag_open(Vag *v, const unsigned char *d, long n)
{
    memset(v, 0, sizeof *v);
    if (n < 64 || memcmp(d, "VAGp", 4)) return 0;
    long size = be32(d + 12);
    v->rate = (int)be32(d + 16);
    v->data = d + 48; v->size = size < n - 48 ? size : n - 48;
    v->at = 16; /* the leading silent block */
    return v->rate >= 1000;
}

long vag_render(Vag *v, short *mono, long frames)
{
    static const int F0[5] = { 0, 60, 115, 98, 122 }, F1[5] = { 0, 0, -52, -55, -60 };
    long made = 0;
    while (made < frames)
    {
        if (v->have == 0)
        {
            if (v->ended || v->at + 16 > v->size) { v->ended = 1; break; }
            const unsigned char *b = v->data + v->at;
            int f = b[0] >> 4, sh = b[0] & 15;
            if (f > 4) f = 0;
            for (int k = 0; k < 14; k++)
                for (int h = 0; h < 2; h++)
                {
                    int q = h ? b[2 + k] >> 4 : b[2 + k] & 15;
                    if (q >= 8) q -= 16;
                    int s = (q << 12 >> sh) + ((v->s1 * F0[f] + v->s2 * F1[f] + 32) >> 6);
                    if (s > 32767) s = 32767; else if (s < -32768) s = -32768;
                    v->block[k * 2 + h] = (short)s; v->s2 = v->s1; v->s1 = s;
                }
            v->have = 28; v->next = 0;
            if (b[1] & 1) v->ended = 1;
            v->at += 16;
        }
        while (v->have && made < frames) { mono[made++] = v->block[v->next++]; v->have--; }
    }
    return made;
}

void vag_restart(Vag *v) { v->at = 16; v->have = 0; v->s1 = v->s2 = 0; v->ended = 0; }
