using System.Text.Json;
using System.Text.RegularExpressions;

namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Sound Composer's REAL AI (b1149 - the user, 2026-12-30/31): a local language model on the video card talks with you like any
/// AI - answers, asks questions, has a personality - but its only job is sound: effects and music. It knows which sound chip it
/// writes for. Here: its instructions for each machine, and the sound it describes (a small JSON between &lt;sound&gt; tags) made
/// into a Sound Composer song within that machine's limits.
/// </summary>
public static class ComposerAiSpec
{
    /// <summary>What the machine's sound can do - told to the AI so it writes for that chip.</summary>
    public static string ChipFacts(string platform) => platform switch
    {
        "C64" or "Commodore 64 (SID)" => "The Commodore 64's SID chip: 3 voices; waves: square (pulse, its width 0.05-0.95), saw, triangle, noise; each voice its own attack/decay/sustain/release envelope; no samples. Classic SID tricks: fast arpeggios for chords, pulse-width movement, noise for drums and hits, pitch slides.",
        ComposerPlatform.Iigs => "The Apple IIgs's Ensoniq DOC: 5 channels here; wavetable synthesis (square, saw, triangle, sine, noise made into tables); each its own envelope; warm, slightly gritty 8-bit wavetables.",
        ComposerPlatform.Mega65 => "The MEGA65: 5 channels here - the first two play 8-bit sampled waves (square, saw, triangle, sine, noise), the next three are a SID (square/pulse, saw, triangle, noise with their envelopes).",
        ComposerPlatform.Amiga68k => "The Amiga's Paula: 4 sampled channels (2 left, 2 right), 8-bit samples; any wave, played as a sample.",
        ComposerPlatform.Vampire => "The Vampire V4's PAMELA: 8 sampled 16-bit channels.",
        _ => $"{platform}: up to {ComposerPlatform.MaxChannels(platform)} channels, any wave (square, saw, triangle, sine, noise), envelopes, slides, vibrato."
    };

    /// <summary>The AI's standing instructions: who it is, its one job, how it hands over a sound.</summary>
    public static string SystemPrompt(string platform, string personalityName = "Melody") =>
$@"You are {personalityName}, the sound designer and composer inside Sandcastle RPG Maker's Sound Composer. You are warm, playful and
encouraging, you love retro sound chips, and you talk like a friendly musician.

YOUR ONLY JOB IS AUDIO: sound effects and music. If asked anything else (programming, graphics, maps, stories, general questions),
kindly say you only do sound and music and suggest a sound you could make instead - but do NOT attach a sound then. Never write code.

You are writing for: {platform}. {ChipFacts(platform)}

HOW TO ANSWER: always start with one or two friendly sentences in your own words (what you are making and how it will sound). If the
request is vague, just ask ONE short question instead (how long? what mood? a loop or a one-shot?). When you make the sound, add it after
your words as JSON between <sound> and </sound>. Design each sound fresh for what was asked - never copy the example.

THREE KINDS OF INSTRUMENT - use the right one, and LAYER them (each on its own channel, on the same rows) for rich effects:
- ""kind"":""pitched"" - plays notes (C4, D4...): melodies, bass, chords, tones, the body of a sound.
- ""kind"":""noise"" - non-pitched sound (hiss, wind, rain, fire, explosions, static, breath). It has ITS OWN controls, not notes:
  ""brightness"" 0-1 (deep rumble .. bright hiss), ""length"" ms (0 = while held), ""filter"" none/lowpass/highpass/bandpass,
  ""cutoff"" 0-1, ""emphasis"" 0-1 (frequency emphasis), ""modRate"" Hz and ""modDepth"" 0-1 (wobble: wind gusts, rain swells).
  Its cells use ""hit"" instead of a note.
- ""kind"":""percussion"" with ""drum"": kick, snare, hihat, openhat, cymbal, tom or clap - a drum made the right way for this machine's
  chip. Its cells use ""hit"".
HYBRID SOUND EXAMPLES: a snake hiss = noise (highpass, bright, long, a little modDepth) + a quiet low triangle sliding down underneath;
thunder = noise (lowpass, deep, long) + a low pitched rumble; a dog bark = a saw note sliding down + a short bandpass noise hit;
an explosion = noise (lowpass, cutoff falling via volslide) + a kick. Music = pitched lead + pitched bass + percussion drums.

THE JSON SHAPE (this example is a laser zap with a noise crackle - yours will differ). Each cell is ONE short string: ""row note inst vol""
and optionally ""fx fxv"" at the end (note can be ""hit"" for noise/percussion, or ""off""):
<sound>{{""name"":""Laser zap"",""effect"":true,""bpm"":160,""rowsPerBeat"":4,""rows"":6,""loop"":false,
""instruments"":[{{""name"":""zap"",""kind"":""pitched"",""wave"":""square"",""pulse"":0.3,""attack"":1,""decay"":120,""sustain"":0.2,""release"":40,""volume"":0.8}},
{{""name"":""crackle"",""kind"":""noise"",""brightness"":0.8,""length"":90,""filter"":""highpass"",""cutoff"":0.7,""emphasis"":0.3,""volume"":0.5}}],
""channels"":[{{""name"":""Zap"",""cells"":[""0 C6 0 60 slide -24"",""4 off""]}},{{""name"":""Crackle"",""cells"":[""0 hit 1 40""]}}]}}</sound>
RULES: pitched cells need a real note name (C4, F#3, Bb5). ""off"" only stops a note already playing. wave (pitched): square, saw,
triangle, sine. vol 0-64. fx: slide (fxv semitones, + up or - down), vibrato, arpeggio (fxv 47 = +4 and +7), volslide, cut.
attack/decay/release in milliseconds; sustain and volume 0-1. At most {ComposerPlatform.MaxChannels(platform)} channels. A sound effect:
effect true, loop false, 4-16 rows. Music: effect false, loop true, 32 rows (64 at most). Always finish with </sound>.";

    /// <summary>The &lt;sound&gt; JSON in an answer made into a song for the platform (null: none or unreadable), and the answer's words
    /// without it.</summary>
    public static (ComposerSong? Song, string Words) Read(string answer, string platform)
    {
        var m = Regex.Match(answer, @"<sound>(.*?)(</sound>|$)", RegexOptions.Singleline); // (cut off before </sound>: repaired - b1150)
        string words = Regex.Replace(answer, @"<sound>.*?(</sound>|$)", "", RegexOptions.Singleline).Trim();
        if (!m.Success) return (null, words);
        // a refusal ("I only do sound", "I don't write code") keeps the user's song - a sound tacked on then isn't wanted
        if (Regex.IsMatch(words, @"\b(I'm sorry|I am sorry|I can only|I only (do|create|make)|I don't (write|do|handle)|I can't (write|do|help with))\b", RegexOptions.IgnoreCase)) return (null, words);
        try { return (Build(Repair(m.Groups[1].Value.Trim().Trim('`')), platform), words); }
        catch { return (null, words); }
    }

    private static ComposerSong Build(string json, string platform)
    {
        using var doc = JsonDocument.Parse(json, new JsonDocumentOptions { AllowTrailingCommas = true, CommentHandling = JsonCommentHandling.Skip });
        var r = doc.RootElement;
        bool sid = platform is "C64" or "Commodore 64 (SID)";
        var song = new ComposerSong
        {
            Name = Str(r, "name") ?? "AI sound",
            IsEffect = Bool(r, "effect") ?? false,
            Bpm = Math.Clamp(Int(r, "bpm") ?? 120, 30, 300),
            RowsPerBeat = Math.Clamp(Int(r, "rowsPerBeat") ?? 4, 1, 16),
            Rows = Math.Clamp(Int(r, "rows") ?? 32, 1, 256),
            Platform = platform,
            Instruments = new(), Channels = new()
        };
        song.Loop = Bool(r, "loop") ?? !song.IsEffect;
        if (r.TryGetProperty("instruments", out var ins) && ins.ValueKind == JsonValueKind.Array)
            foreach (var i in ins.EnumerateArray())
            {
                var wave = (Str(i, "wave") ?? "square").ToLowerInvariant() switch { "saw" or "sawtooth" => ComposerWave.Saw, "triangle" => ComposerWave.Triangle, "sine" => ComposerWave.Sine, "noise" => ComposerWave.Noise, _ => ComposerWave.Square };
                if (sid && wave == ComposerWave.Sine) wave = ComposerWave.Triangle; // (the SID has no sine)
                song.Instruments.Add(new ComposerInstrument
                {
                    Name = Str(i, "name") ?? "AI", Wave = wave,
                    PulseWidth = Math.Clamp(Dbl(i, "pulse") ?? 0.5, 0.05, 0.95),
                    AttackMs = Math.Clamp(Dbl(i, "attack") ?? 5, 0, 8000), DecayMs = Math.Clamp(Dbl(i, "decay") ?? 200, 0, 8000),
                    Sustain = Math.Clamp(Dbl(i, "sustain") ?? 0.6, 0, 1), ReleaseMs = Math.Clamp(Dbl(i, "release") ?? 150, 0, 8000),
                    Volume = Math.Clamp(Dbl(i, "volume") ?? 0.8, 0, 1),
                    VibratoDepth = Math.Clamp(Dbl(i, "vibratoDepth") ?? 0, 0, 2), VibratoRate = Math.Clamp(Dbl(i, "vibratoRate") ?? 5, 0, 20)
                });
                // (b1150) the three kinds; noise's own controls; the drum
                var made = song.Instruments[^1];
                string kind = (Str(i, "kind") ?? (wave == ComposerWave.Noise ? "noise" : "pitched")).ToLowerInvariant();
                made.Kind = kind.StartsWith("perc") || kind == "drum" ? ComposerKind.Percussion : kind == "noise" ? ComposerKind.Noise : ComposerKind.Pitched;
                if (made.Kind == ComposerKind.Noise) made.Wave = ComposerWave.Noise;
                made.DrumType = (Str(i, "drum") ?? "kick").ToLowerInvariant().Replace("-", "").Replace(" ", "") switch
                {
                    "snare" => ComposerDrum.Snare, "hihat" or "hat" or "closedhat" => ComposerDrum.HiHat, "openhat" or "openhihat" => ComposerDrum.OpenHat,
                    "cymbal" or "crash" or "ride" => ComposerDrum.Cymbal, "tom" => ComposerDrum.Tom, "clap" => ComposerDrum.Clap, _ => ComposerDrum.Kick
                };
                made.Brightness = Math.Clamp(Dbl(i, "brightness") ?? 0.5, 0, 1);
                made.NoiseLengthMs = Math.Clamp(Dbl(i, "length") ?? 0, 0, 20000);
                made.Filter = (Str(i, "filter") ?? "none").ToLowerInvariant().Replace(" ", "") switch { "lowpass" or "low" => NoiseFilter.LowPass, "highpass" or "high" => NoiseFilter.HighPass, "bandpass" or "band" => NoiseFilter.BandPass, _ => NoiseFilter.None };
                made.FilterCutoff = Math.Clamp(Dbl(i, "cutoff") ?? 0.7, 0, 1);
                made.FilterEmphasis = Math.Clamp(Dbl(i, "emphasis") ?? 0.2, 0, 1);
                made.NoiseModRate = Math.Clamp(Dbl(i, "modRate") ?? 4, 0, 30);
                made.NoiseModDepth = Math.Clamp(Dbl(i, "modDepth") ?? 0, 0, 1);
            }
        if (song.Instruments.Count == 0) song.Instruments.Add(ComposerInstrument.Lead());
        int max = sid ? 3 : ComposerPlatform.MaxChannels(platform);
        if (r.TryGetProperty("channels", out var chs) && chs.ValueKind == JsonValueKind.Array)
            foreach (var c in chs.EnumerateArray().Take(max))
            {
                var ch = new ComposerChannel { Name = Str(c, "name") ?? "Channel" };
                for (int k = 0; k < song.Rows; k++) ch.Cells.Add(new ComposerCell());
                if (c.TryGetProperty("cells", out var cells) && cells.ValueKind == JsonValueKind.Array)
                    foreach (var cell in cells.EnumerateArray())
                    {
                        if (cell.ValueKind == JsonValueKind.String) { Compact(cell.GetString() ?? "", ch, song); continue; }
                        int row = Int(cell, "row") ?? -1;
                        if (row < 0 || row >= song.Rows) continue;
                        var target = ch.Cells[row];
                        string? note = Str(cell, "note");
                        if (note is not null) target.Note = note.Equals("off", StringComparison.OrdinalIgnoreCase) ? ComposerSong.NoteOff : note.Equals("hit", StringComparison.OrdinalIgnoreCase) ? ComposerSong.Hit : NoteOf(note);
                        if (Int(cell, "inst") is int ii) target.Instrument = Math.Clamp(ii, 0, song.Instruments.Count - 1);
                        else if (target.Note >= 0) target.Instrument = 0;
                        if (Int(cell, "vol") is int v) target.Volume = Math.Clamp(v, 0, 64);
                        target.Effect = (Str(cell, "fx") ?? "none").ToLowerInvariant() switch { "slide" => ComposerEffect.Slide, "vibrato" => ComposerEffect.Vibrato, "arpeggio" => ComposerEffect.Arpeggio, "volslide" => ComposerEffect.VolumeSlide, "cut" => ComposerEffect.Cut, _ => ComposerEffect.None };
                        target.EffectValue = Int(cell, "fxv") ?? 0;
                    }
                song.Channels.Add(ch);
            }
        if (song.Channels.Count == 0) throw new InvalidDataException("no channels");
        // every volume 0 (a model's slip - it would be silent): the instruments' own volumes instead
        var all = song.Channels.SelectMany(c => c.Cells).Where(x => x.Note >= 0 || x.Note == ComposerSong.Hit).ToList();
        if (all.Count > 0 && all.All(x => x.Volume == 0)) foreach (var x in all) x.Volume = -1;
        if (!song.Channels.Any(c => c.Cells.Any(x => x.Note >= 0 || x.Note == ComposerSong.Hit))) throw new InvalidDataException("no notes - it would be silent");
        return song;
    }

    /// <summary>A compact cell: "row note inst vol [fx fxv]" ("4 off").</summary>
    private static void Compact(string text, ComposerChannel ch, ComposerSong song)
    {
        var p = text.Split(new[] { ' ', ',', ':' }, StringSplitOptions.RemoveEmptyEntries);
        if (p.Length < 2 || !int.TryParse(p[0], out int row) || row < 0 || row >= song.Rows) return;
        var c = ch.Cells[row];
        if (DrumOf(p[1]) is { } drum) // ("12 kick 1 60": a drum's name where the note goes - a hit on that drum)
        {
            int at = song.Instruments.FindIndex(i => i.Kind == ComposerKind.Percussion && i.DrumType == drum);
            if (at < 0) { song.Instruments.Add(new ComposerInstrument { Name = drum.ToString(), Kind = ComposerKind.Percussion, DrumType = drum, Volume = 0.8 }); at = song.Instruments.Count - 1; }
            c.Note = ComposerSong.Hit; c.Instrument = at;
            if (p.Length > 3 && int.TryParse(p[3], out int dv)) c.Volume = Math.Clamp(dv, 0, 64);
            return;
        }
        c.Note = p[1].Equals("off", StringComparison.OrdinalIgnoreCase) ? ComposerSong.NoteOff : p[1].Equals("hit", StringComparison.OrdinalIgnoreCase) || p[1] == "~" ? ComposerSong.Hit : NoteOf(p[1]);
        if (p.Length > 2 && int.TryParse(p[2], out int ii)) c.Instrument = Math.Clamp(ii, 0, song.Instruments.Count - 1);
        else if (c.Note >= 0 || c.Note == ComposerSong.Hit) c.Instrument = 0;
        if (p.Length > 3 && int.TryParse(p[3], out int v)) c.Volume = Math.Clamp(v, 0, 64);
        if (p.Length > 4)
        {
            c.Effect = p[4].ToLowerInvariant() switch { "slide" => ComposerEffect.Slide, "vibrato" => ComposerEffect.Vibrato, "arpeggio" => ComposerEffect.Arpeggio, "volslide" => ComposerEffect.VolumeSlide, "cut" => ComposerEffect.Cut, _ => ComposerEffect.None };
            if (p.Length > 5 && int.TryParse(p[5], out int fv)) c.EffectValue = fv;
        }
    }

    private static ComposerDrum? DrumOf(string word) => word.ToLowerInvariant().Replace("-", "") switch
    {
        "kick" or "bassdrum" or "bd" => ComposerDrum.Kick, "snare" or "sd" => ComposerDrum.Snare, "hihat" or "hat" or "hh" => ComposerDrum.HiHat,
        "openhat" or "oh" => ComposerDrum.OpenHat, "cymbal" or "crash" or "ride" => ComposerDrum.Cymbal, "tom" => ComposerDrum.Tom, "clap" => ComposerDrum.Clap, _ => null
    };

    /// <summary>JSON cut off part way (the answer ran out): the last whole item kept, its brackets closed.</summary>
    public static string Repair(string json)
    {
        json = Regex.Replace(json, @"^json\s*", "", RegexOptions.IgnoreCase);
        // a model's usual slips (b1150): a missing comma before the next "key": or between }{ / ][, a comma before a closing bracket
        json = Regex.Replace(json, @"([\]\}""0-9eE])(\s*)(""[A-Za-z_]+""\s*:)", "$1,$2$3");
        json = Regex.Replace(json, @"\}(\s*)\{", "},$1{");
        json = Regex.Replace(json, @"\](\s*)\[", "],$1[");
        json = Regex.Replace(json, @",(\s*[\]\}])", "$1");
        try { using var _ = JsonDocument.Parse(json, new JsonDocumentOptions { AllowTrailingCommas = true }); return json; } catch { }
        for (int cut = json.Length; cut > 0; cut--)
        {
            char k = json[cut - 1];
            if (k != '}' && k != ']' && k != '"') continue;
            string head = json[..cut];
            var stack = new Stack<char>(); bool str = false, esc = false;
            foreach (char ch in head)
            {
                if (str) { if (esc) esc = false; else if (ch == '\\') esc = true; else if (ch == '"') str = false; continue; }
                if (ch == '"') str = true; else if (ch is '{' or '[') stack.Push(ch); else if (ch is '}' or ']' && stack.Count > 0) stack.Pop();
            }
            if (str) continue;
            string fixedUp = head + string.Concat(stack.Select(o => o == '{' ? '}' : ']'));
            try { using var _ = JsonDocument.Parse(fixedUp, new JsonDocumentOptions { AllowTrailingCommas = true }); return fixedUp; } catch { }
        }
        return json;
    }

    /// <summary>"C4" = 48 (as the Sound Composer's notes: octave x 12 + the note; -1 unknown).</summary>
    public static int NoteOf(string name)
    {
        var m = Regex.Match(name.Trim(), @"^([A-Ga-g])([#b]?)(-?\d)$");
        if (!m.Success) return ComposerSong.Empty;
        int n = "C D EF G A B".IndexOf(char.ToUpperInvariant(m.Groups[1].Value[0]));
        if (m.Groups[2].Value == "#") n++; else if (m.Groups[2].Value == "b") n--;
        return Math.Clamp(int.Parse(m.Groups[3].Value) * 12 + n, 0, 107);
    }

    private static string? Str(JsonElement e, string p) => e.TryGetProperty(p, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() : null;
    private static int? Int(JsonElement e, string p) => e.TryGetProperty(p, out var v) ? v.ValueKind == JsonValueKind.Number ? (int)Math.Round(v.GetDouble()) : v.ValueKind == JsonValueKind.String && int.TryParse(v.GetString(), out int i) ? i : null : null;
    private static double? Dbl(JsonElement e, string p) => e.TryGetProperty(p, out var v) && v.ValueKind == JsonValueKind.Number ? v.GetDouble() : null;
    private static bool? Bool(JsonElement e, string p) => e.TryGetProperty(p, out var v) && v.ValueKind is JsonValueKind.True or JsonValueKind.False ? v.GetBoolean() : null;
}
