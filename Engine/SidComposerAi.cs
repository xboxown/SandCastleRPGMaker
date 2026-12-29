using System.Text.RegularExpressions;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The SID Composer's composer (the user, 2026-12-09: "a built-in AI ... asking it to compose for us" - rule-based, offline): your
/// words read for what is wanted - music or a sound effect; a mood (happy, sad, heroic, scary, calm...), a speed ("slow", "fast",
/// "120 bpm"), a key ("in D minor"), a length ("16 bars", "30 seconds", "short"), a style (arpeggios, drums, a waltz) - then the
/// song written by music theory: a chord progression for the mood, a melody of motifs (chord notes on the strong beats, steps of
/// the scale between, a phrase answered and ended on the home note), a bass on the roots, the third voice as fast arpeggios or
/// drums; sound effects from recipes (pitch sweeps, noise bursts, rising chimes). Each answer different (a new seed each time).
/// </summary>
public static class SidComposerAi
{
    private static readonly string[] Keys = { "c", "c#", "d", "d#", "e", "f", "f#", "g", "g#", "a", "a#", "b" };
    private static readonly Dictionary<string, int> KeyAlias = new() { ["db"] = 1, ["eb"] = 3, ["gb"] = 6, ["ab"] = 8, ["bb"] = 10 };
    private static readonly int[] Major = { 0, 2, 4, 5, 7, 9, 11 }, Minor = { 0, 2, 3, 5, 7, 8, 10 }, HarmMinor = { 0, 2, 3, 5, 7, 8, 11 }, Dorian = { 0, 2, 3, 5, 7, 9, 10 };

    public static (SidSong Song, string Answer) Compose(string words, int? seed = null)
    {
        string t = " " + words.ToLowerInvariant() + " ";
        // "no music", "without music", "not a song": not asking for music (issues.odt 2026-12-29 - "sound effect, no music" made music, b1092)
        t = Regex.Replace(t, @"\b(no|not|without|never|don't want|dont want|not a|not any)\s+(any\s+|a\s+)?(music|song|theme|tune|melody)\b", " ");
        var rnd = new Random(seed ?? Environment.TickCount);
        bool Any(params string[] ws) => ws.Any(w => t.Contains(w));
        bool effect = Any("effect", "sfx", "sound for", "explosion", "explode", "laser", "zap", "coin", "pickup", "pick up", "jump", "punch", "sword", "door", "footstep",
            "step sound", "teleport", "power up", "powerup", "level up", "levelup", "alarm", "beep", "splash", "thunder", "chime", "arrow", "shoot", "shot", "hit sound", "hurt", "bell ");
        if (effect && !Any("music", "song", "theme", "tune", "melody")) return ComposeEffect(t, rnd);
        return ComposeMusic(t, rnd);
    }

    // ---------------- music ----------------
    private static (SidSong, string) ComposeMusic(string t, Random rnd)
    {
        bool Any(params string[] ws) => ws.Any(w => t.Contains(w));
        string mood = Any("battle", "combat", "fight", "boss", "war", "attack", "chase") ? "battle"
            : Any("heroic", "epic", "adventure", "quest", "overworld", "travel", "brave") ? "heroic"
            : Any("scary", "spooky", "creepy", "horror", "dungeon", "cave", "dark", "evil", "mysterious", "mystery") ? "dark"
            : Any("sad", "melancholy", "sorrow", "death", "funeral", "lost", "lonely", "tragic") ? "sad"
            : Any("calm", "peaceful", "gentle", "sleep", "lullaby", "shrine", "temple", "quiet", "relax", "night") ? "calm"
            : Any("happy", "cheerful", "joy", "bright", "town", "village", "tavern", "victory", "celebrat", "festive", "fun") ? "happy" : "heroic";
        bool minor = Any(" minor") || (!Any(" major") && mood is "battle" or "dark" or "sad");
        int[] scale = mood == "dark" && minor && rnd.Next(2) == 0 ? HarmMinor : mood == "heroic" && minor ? Dorian : minor ? Minor : Major;
        // the key
        int root = mood switch { "battle" => 2, "dark" => 4, "sad" => 9, "calm" => 5, "happy" => 0, _ => 7 };
        var km = Regex.Match(t, @"\bin ([a-g])(#|b)?\b");
        if (km.Success) { string k = km.Groups[1].Value + km.Groups[2].Value; root = KeyAlias.TryGetValue(k, out int a) ? a : Array.IndexOf(Keys, k); if (root < 0) root = 0; }
        else root = (root + new[] { 0, 0, 2, 5, 7, -3, 3 }[rnd.Next(7)] + 12) % 12; // no key asked: a different one each time, near the mood's (b1092 - "always the same tune")
        // the speed
        int bpm = mood switch { "battle" => 150, "heroic" => 120, "happy" => 126, "dark" => 84, "sad" => 72, _ => 76 };
        if (Any("very slow")) bpm = 56; else if (Any("slow")) bpm = Math.Min(bpm, 80);
        if (Any("very fast")) bpm = 176; else if (Any("fast", "quick", "upbeat")) bpm = Math.Max(bpm, 144);
        var bm = Regex.Match(t, @"(\d{2,3})\s*bpm");
        if (bm.Success) bpm = Math.Clamp(int.Parse(bm.Groups[1].Value), 40, 220);
        else bpm = Math.Clamp(bpm + rnd.Next(-10, 11), 40, 220); // (b1092: a little faster or slower each time)
        int fpr = Math.Clamp((int)Math.Round(750.0 / bpm), 2, 14); // frames per sixteenth
        bool waltz = Any("waltz", "3/4");
        int rowsPerBar = waltz ? 12 : 16;
        // the length
        int bars = Any("short", "jingle", "fanfare") ? 4 : Any("long") ? 32 : 16;
        var lm = Regex.Match(t, @"(\d+)\s*bars?");
        if (lm.Success) bars = Math.Clamp(int.Parse(lm.Groups[1].Value), 2, 64);
        var sm = Regex.Match(t, @"(\d+)\s*(seconds|secs|s\b)");
        if (sm.Success) bars = Math.Clamp((int)Math.Round(int.Parse(sm.Groups[1].Value) * 50.0 / (rowsPerBar * fpr)), 2, 64);
        bars = Math.Max(2, bars / 2 * 2);
        // the chords (scale degrees, 0 = the home chord)
        var progressions = minor
            ? new[] { new[] { 0, 5, 2, 6 }, new[] { 0, 3, 4, 0 }, new[] { 0, 6, 5, 4 }, new[] { 0, 3, 6, 2 }, new[] { 0, 5, 3, 4 } }
            : new[] { new[] { 0, 4, 5, 3 }, new[] { 0, 3, 4, 0 }, new[] { 0, 5, 3, 4 }, new[] { 0, 3, 1, 4 }, new[] { 0, 2, 3, 4 } };
        var prog = progressions[rnd.Next(progressions.Length)];
        var chords = Enumerable.Range(0, bars).Select(b => b == bars - 1 ? 0 : prog[b % prog.Length]).ToArray();
        int Degree(int deg, int octave) { int d = ((deg % 7) + 7) % 7; return root + scale[d] + 12 * (octave + (deg < 0 ? -1 : deg / 7)); }
        int[] ChordNotes(int deg, int octave) => new[] { Degree(deg, octave), Degree(deg + 2, octave), Degree(deg + 4, octave) };

        // the instruments
        var song = new SidSong { Name = Title(mood, minor, root), FramesPerRow = fpr, Rows = bars * rowsPerBar, Loop = true };
        var lead = SidInstrument.Lead();
        lead.PulseWidth = mood is "calm" or "sad" ? 2048 : mood == "battle" ? 600 : 1200;
        if (mood is "calm" or "sad") { lead.Attack = 3; lead.Release = 9; }
        var bass = SidInstrument.Bass();
        var third = Any("drum", "percussion", "beat") || (!Any("arpeggio", "arp ", "chords") && mood is "battle" or "happy" && rnd.Next(3) > 0) ? "drums" : "arp";
        if (Any("no drum")) third = "arp";
        var arp = new SidInstrument { Name = "Arpeggio", Pulse = true, PulseWidth = 400, Attack = 0, Decay = 4, Sustain = 6, Release = 3 };
        var kick = new SidInstrument { Name = "Kick", Pulse = false, Noise = true, Attack = 0, Decay = 5, Sustain = 0, Release = 3 };
        var snare = new SidInstrument { Name = "Snare", Pulse = false, Noise = true, Attack = 0, Decay = 6, Sustain = 0, Release = 4 };
        var hat = new SidInstrument { Name = "Hat", Pulse = false, Noise = true, Attack = 0, Decay = 2, Sustain = 0, Release = 1 };
        var pad = SidInstrument.Pad();
        song.Instruments = new() { lead, bass, arp, kick, snare, hat, pad };
        song.Cutoff = mood switch { "dark" => 500, "sad" => 700, "calm" => 800, _ => 1300 };
        song.Resonance = mood is "dark" or "battle" ? 8 : 4;
        song.LowPass = true;
        for (int v = 0; v < 3; v++) song.Voices[v] = Enumerable.Range(0, song.Rows).Select(_ => new SidCell()).ToList();

        // voice 1: the melody - a two-bar motif, answered, varied; chord notes on the strong beats, scale steps between
        var rhythms = waltz
            ? new[] { new[] { 0, 4, 8 }, new[] { 0, 6, 8, 10 }, new[] { 0, 8 } }
            : mood is "calm" or "sad" ? new[] { new[] { 0, 8 }, new[] { 0, 4, 8, 12 }, new[] { 0, 6, 8 }, new[] { 0 } }
            : mood == "battle" ? new[] { new[] { 0, 2, 4, 6, 8, 10, 12, 14 }, new[] { 0, 3, 6, 8, 12, 14 }, new[] { 0, 4, 6, 8, 12 } }
            : new[] { new[] { 0, 4, 6, 8, 12 }, new[] { 0, 2, 4, 8, 10, 12 }, new[] { 0, 4, 8, 12 }, new[] { 0, 6, 8, 12, 14 } };
        var motif = new List<(int Bar, int Row, int Step)>();
        int deg = 4 + rnd.Next(3); // (degrees from the key's home, octave 4)
        for (int b = 0; b < 2; b++)
        {
            var rh = rhythms[rnd.Next(rhythms.Length)];
            foreach (int r in rh)
            {
                bool strong = r % (waltz ? 4 : 8) == 0;
                deg += rnd.Next(5) - 2;
                if (strong) { var tones = new[] { chords[b], chords[b] + 2, chords[b] + 4 }; deg = tones.OrderBy(x => Math.Abs(x + 7 - deg)).First() + 7; }
                deg = Math.Clamp(deg, 2, 13);
                motif.Add((b, r, deg));
            }
        }
        for (int b0 = 0; b0 < bars; b0 += 2)
        {
            bool last = b0 + 2 >= bars;
            int shift = (b0 / 2) % 4 == 2 ? 2 : (b0 / 2) % 4 == 3 ? -1 : 0; // the answer a step away
            foreach (var (bar, r, step) in motif)
            {
                int b = b0 + bar;
                if (b >= bars) break;
                int d = step + shift;
                if (last && bar == 1 && r >= rowsPerBar / 2) continue;
                bool strong = r % (waltz ? 4 : 8) == 0;
                if (strong) { var tones = new[] { chords[b], chords[b] + 2, chords[b] + 4 }; d = tones.OrderBy(x => Math.Abs(x + 7 - d)).First() + 7; }
                var c = song.Cell(0, b * rowsPerBar + r);
                c.Note = Math.Clamp(Degree(d, 3), 36, 84);
                c.Instrument = 0;
            }
            if (last) { var c = song.Cell(0, (bars - 1) * rowsPerBar + rowsPerBar / 2); c.Note = Degree(7, 3); c.Instrument = 0; } // home at the end
        }
        // voice 2: the bass
        for (int b = 0; b < bars; b++)
        {
            int r0 = b * rowsPerBar;
            int[] hits = mood == "battle" ? Enumerable.Range(0, rowsPerBar / 2).Select(i => i * 2).ToArray()
                : mood is "calm" or "sad" ? new[] { 0 } : waltz ? new[] { 0 } : new[] { 0, 6, 8, 12 };
            for (int i = 0; i < hits.Length; i++)
            {
                var c = song.Cell(1, r0 + hits[i]);
                c.Note = Math.Clamp(Degree(chords[b] + (mood != "battle" && i % 2 == 1 ? 4 : 0), 2), 12, 50);
                c.Instrument = 1;
            }
        }
        // voice 3: arpeggios of the chord, or drums
        for (int b = 0; b < bars; b++)
        {
            int r0 = b * rowsPerBar;
            if (third == "arp")
            {
                var notes = ChordNotes(chords[b], 4);
                int stepRows = mood is "calm" or "sad" ? 2 : 1;
                for (int r = 0, i = 0; r < rowsPerBar; r += stepRows, i++) { var c = song.Cell(2, r0 + r); c.Note = notes[i % 3] + (i % 6 >= 3 ? 12 : 0); c.Instrument = 2; }
            }
            else
            {
                for (int r = 0; r < rowsPerBar; r += 2)
                {
                    var c = song.Cell(2, r0 + r);
                    if (r % (waltz ? 12 : 8) == 0) { c.Note = 24; c.Instrument = 3; }
                    else if (!waltz && r % 8 == 4) { c.Note = 60; c.Instrument = 4; }
                    else if (waltz && r % 4 == 0) { c.Note = 60; c.Instrument = 4; }
                    else { c.Note = 84; c.Instrument = 5; }
                }
            }
        }
        string[] roman = minor ? new[] { "i", "ii", "III", "iv", "v", "VI", "VII" } : new[] { "I", "ii", "iii", "IV", "V", "vi", "vii" };
        string answer = $"I wrote \"{song.Name}\": {bars} bars in {Keys[root].ToUpperInvariant()} {(minor ? "minor" : "major")} at about {bpm} beats a minute{(waltz ? " in 3/4" : "")}" +
            $" ({song.Seconds:0} seconds, it loops). Voice 1: a pulse-wave melody - a two-bar idea answered and ended on the home note. Voice 2: a {(mood == "battle" ? "driving" : "walking")} sawtooth bass through the low-pass filter." +
            $" Voice 3: {(third == "arp" ? "the chords as fast arpeggios, the old C64 way" : "noise drums - kick, snare, hi-hat")}. The chords: {string.Join(" - ", prog.Select(p => roman[p]))}." +
            " Change any note in the rows, the knobs of any instrument, or ask me again for another.";
        song.Notes = answer;
        return (song, answer);
    }

    private static string Title(string mood, bool minor, int root) => mood switch
    {
        "battle" => "Battle", "heroic" => "Journey", "dark" => "Dark Halls", "sad" => "Lament", "calm" => "Still Water", _ => "Town Square"
    } + " in " + Keys[root].ToUpperInvariant() + (minor ? "m" : "");

    // ---------------- sound effects ----------------
    private static (SidSong, string) ComposeEffect(string t, Random rnd)
    {
        bool Any(params string[] ws) => ws.Any(w => t.Contains(w));
        var song = new SidSong { IsEffect = true, Loop = false, FramesPerRow = 1, Rows = 64 };
        song.Voices[0] = new List<SidCell>();
        var ins = new SidInstrument { Name = "Effect", Pulse = true, PulseWidth = 2048, Attack = 0, Decay = 8, Sustain = 0, Release = 6 };
        song.Instruments = new() { ins };
        song.Cutoff = 2000; song.Resonance = 0; song.LowPass = true;
        void Note(int row, int note, int slide = 0, int cutoff = -1) { var c = song.Cell(0, row); c.Note = note; c.Instrument = 0; c.Slide = slide; c.Cutoff = cutoff; }
        void Off(int row) => song.Cell(0, row).Note = SidSong.NoteOff;
        string what;
        int j = rnd.Next(3) - 1; // (a little different each time)
        if (Any("explosion", "explode", "bomb", "blast", "thunder"))
        {
            bool thunder = Any("thunder");
            ins.Pulse = false; ins.Noise = true; ins.Attack = 0; ins.Decay = thunder ? 13 : 11; ins.Sustain = 0; ins.Release = 10; ins.Filter = true;
            song.Cutoff = 1600; song.Resonance = 6;
            Note(0, 30 + j, -2);
            for (int r = 4; r < 40; r += 4) song.Cell(0, r).Cutoff = Math.Max(80, 1600 - r * 40);
            song.Rows = thunder ? 90 : 50; what = thunder ? "a long rumble of noise, the filter closing" : "a noise blast falling in pitch, the filter closing over it";
        }
        else if (Any("laser", "zap", "shoot", "shot", "blaster"))
        {
            ins.PulseWidth = 600; ins.Decay = 6;
            Note(0, 84 + j * 2, -120); Off(14); song.Rows = 20; what = "a pulse wave sweeping fast from high to low";
        }
        else if (Any("arrow", "whoosh", "swing", "sword"))
        {
            ins.Pulse = false; ins.Noise = true; ins.Decay = 5; ins.Filter = true; song.Cutoff = 1800; song.HighPass = Any("swing", "sword"); song.LowPass = !song.HighPass;
            Note(0, 72 + j, -30); Off(8); song.Rows = 14; what = "a short swish of noise";
        }
        else if (Any("coin", "pickup", "pick up", "gold", "collect"))
        {
            ins.PulseWidth = 1024; ins.Decay = 7;
            Note(0, 83 + j); Note(4, 88 + j); Off(14); song.Rows = 18; what = "two quick bright notes, a fourth apart";
        }
        else if (Any("level up", "levelup", "power up", "powerup", "victory", "win", "fanfare"))
        {
            ins.Pulse = false; ins.Triangle = true; ins.Decay = 8;
            int[] up = { 60, 64, 67, 72, 76, 79, 84 };
            for (int i = 0; i < up.Length; i++) Note(i * 4, up[i] + j);
            Off(40); song.Rows = 46; what = "a rising major arpeggio on the triangle wave";
        }
        else if (Any("jump", "bounce", "spring"))
        {
            ins.PulseWidth = 1500; Note(0, 55 + j, 40); Off(12); song.Rows = 16; what = "a square note bending up";
        }
        else if (Any("hit", "punch", "hurt", "damage", "smack", "attack"))
        {
            ins.Pulse = false; ins.Noise = true; ins.Decay = 4; Note(0, 40 + j); Off(5); ins.Release = 3; song.Rows = 10; what = "a short, low burst of noise";
        }
        else if (Any("door", "creak", "chest", "open"))
        {
            ins.Pulse = false; ins.Saw = true; ins.Attack = 2; ins.Decay = 9; ins.Sustain = 6; ins.Filter = true; song.Cutoff = 600;
            Note(0, 33 + j, 6); Note(14, 36 + j, -6); Off(30); song.Rows = 36; what = "a low sawtooth creaking up and down";
        }
        else if (Any("footstep", "step", "walk"))
        {
            ins.Pulse = false; ins.Noise = true; ins.Decay = 2; ins.Release = 1; ins.Filter = true; song.Cutoff = 400;
            Note(0, 20 + j); Off(2); song.Rows = 6; what = "a tiny thud of filtered noise";
        }
        else if (Any("spell", "magic", "teleport", "heal", "cast", "sparkle"))
        {
            ins.Pulse = false; ins.Triangle = true; ins.Ring = true; ins.Decay = 10; ins.Sustain = 4; ins.Release = 10;
            for (int i = 0; i < 8; i++) Note(i * 4, 72 + (i % 2 == 0 ? i : -i / 2) + j, i % 2 == 0 ? 12 : -12);
            Off(40); song.Rows = 56; what = "a shimmering ring-modulated triangle climbing in little bends";
        }
        else if (Any("death", "die", "dead", "game over", "lose", "fail"))
        {
            ins.Pulse = true; ins.PulseWidth = 2048; ins.Decay = 9; ins.Sustain = 6;
            int[] down = { 64, 63, 62, 61, 52 };
            for (int i = 0; i < down.Length; i++) Note(i * 10, down[i] + j, i == down.Length - 1 ? -2 : 0);
            Off(70); song.Rows = 80; what = "notes stepping down a semitone at a time, then sinking";
        }
        else if (Any("alarm", "siren", "beep", "warning"))
        {
            ins.PulseWidth = 2048; ins.Sustain = 12;
            for (int i = 0; i < 8; i++) Note(i * 6, (i % 2 == 0 ? 76 : 71) + j);
            Off(48); song.Rows = 52; what = "two notes beeping back and forth";
        }
        else if (Any("splash", "water", "wave"))
        {
            ins.Pulse = false; ins.Noise = true; ins.Decay = 9; ins.Filter = true; song.BandPass = true; song.LowPass = false; song.Cutoff = 1200; song.Resonance = 10;
            Note(0, 60 + j); for (int r = 3; r < 24; r += 3) song.Cell(0, r).Cutoff = 1200 - r * 30; song.Rows = 30; what = "noise through a ringing band-pass filter, fading";
        }
        else if (Any("bell", "chime", "ding"))
        {
            ins.Pulse = false; ins.Triangle = true; ins.Ring = true; ins.Decay = 12; ins.Sustain = 0; ins.Release = 12;
            Note(0, 79 + j); song.Rows = 60; what = "a bell: a ring-modulated triangle left to ring out";
        }
        else
        {
            ins.PulseWidth = 1024; Note(0, 72 + j); Off(6); song.Rows = 10; what = "a short blip";
        }
        song.Name = "Effect: " + what.Split(' ').Take(4).Aggregate((a, b) => a + " " + b);
        string answer = $"I made a sound effect - {what} ({song.Rows / 50.0:0.0} seconds). On the C64 it plays on voice 3 over the music. Turn the knobs, or ask me again for another.";
        song.Notes = answer;
        return (song, answer);
    }
}
