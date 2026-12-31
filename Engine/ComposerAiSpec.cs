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

SOUND DESIGN RECIPES (ideas, adapt them):
- animal or voice sounds (bark, growl, roar, meow): a saw or square note with a quick downward slide, short attack, plus a noise hit on
  another channel at the same moment; a bark is 1-3 short notes (2-3 rows each) with a gap; low notes (A2-E3) for big animals.
- hits, explosions, footsteps, doors: noise with fast attack and decay; deeper = lower notes; a creak = a triangle or square note with a
  slow vibrato and a slide.
- magic, pickups, power-ups: square or triangle arpeggios going up (fx arpeggio 47 or 37), high notes (C5-C6).
- lasers, zaps: square with a long downward slide from a high note.
- music: a lead melody, a bass line an octave or two lower, drums as noise (short decay) on beats, chords by arpeggio on chips.

THE JSON SHAPE (this example is a laser zap - yours will differ):
<sound>{{""name"":""Laser zap"",""effect"":true,""bpm"":160,""rowsPerBeat"":4,""rows"":6,""loop"":false,
""instruments"":[{{""name"":""zap"",""wave"":""square"",""pulse"":0.3,""attack"":1,""decay"":120,""sustain"":0.2,""release"":40,""volume"":0.8,""vibratoDepth"":0,""vibratoRate"":5}}],
""channels"":[{{""name"":""Zap"",""cells"":[{{""row"":0,""note"":""C6"",""inst"":0,""vol"":60,""fx"":""slide"",""fxv"":-24}},{{""row"":4,""note"":""off""}}]}}]}}</sound>
RULES: every row that makes a sound needs a real note name (C4, F#3, Bb5 - even for noise: the note sets its pitch). ""off"" only stops a
note that is already playing. wave: square, saw, triangle, sine, noise. vol 0-64. fx: none, slide (fxv semitones, + up or - down),
vibrato, arpeggio (fxv 47 = +4 and +7), volslide, cut. attack/decay/release in milliseconds; sustain and volume 0-1. At most
{ComposerPlatform.MaxChannels(platform)} channels. A sound effect: effect true, loop false, 4-16 rows. Music: effect false, loop true,
32-64 rows, melody + bass + drums when there is room. Rows not listed are empty.";

    /// <summary>The &lt;sound&gt; JSON in an answer made into a song for the platform (null: none or unreadable), and the answer's words
    /// without it.</summary>
    public static (ComposerSong? Song, string Words) Read(string answer, string platform)
    {
        var m = Regex.Match(answer, @"<sound>(.*?)</sound>", RegexOptions.Singleline);
        string words = Regex.Replace(answer, @"<sound>.*?(</sound>|$)", "", RegexOptions.Singleline).Trim();
        if (!m.Success) return (null, words);
        // a refusal ("I only do sound", "I don't write code") keeps the user's song - a sound tacked on then isn't wanted
        if (Regex.IsMatch(words, @"\b(I'm sorry|I am sorry|I can only|I only (do|create|make)|I don't (write|do|handle)|I can't (write|do|help with))\b", RegexOptions.IgnoreCase)) return (null, words);
        try { return (Build(m.Groups[1].Value, platform), words); }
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
                        int row = Int(cell, "row") ?? -1;
                        if (row < 0 || row >= song.Rows) continue;
                        var target = ch.Cells[row];
                        string? note = Str(cell, "note");
                        if (note is not null) target.Note = note.Equals("off", StringComparison.OrdinalIgnoreCase) ? ComposerSong.NoteOff : NoteOf(note);
                        if (Int(cell, "inst") is int ii) target.Instrument = Math.Clamp(ii, 0, song.Instruments.Count - 1);
                        else if (target.Note >= 0) target.Instrument = 0;
                        if (Int(cell, "vol") is int v) target.Volume = Math.Clamp(v, 0, 64);
                        target.Effect = (Str(cell, "fx") ?? "none").ToLowerInvariant() switch { "slide" => ComposerEffect.Slide, "vibrato" => ComposerEffect.Vibrato, "arpeggio" => ComposerEffect.Arpeggio, "volslide" => ComposerEffect.VolumeSlide, "cut" => ComposerEffect.Cut, _ => ComposerEffect.None };
                        target.EffectValue = Int(cell, "fxv") ?? 0;
                    }
                song.Channels.Add(ch);
            }
        if (song.Channels.Count == 0) throw new InvalidDataException("no channels");
        if (!song.Channels.Any(c => c.Cells.Any(x => x.Note >= 0))) throw new InvalidDataException("no notes - it would be silent");
        return song;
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
