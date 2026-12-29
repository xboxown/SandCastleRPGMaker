namespace SandcastleRpgMaker.Engine;

/// <summary>
/// The Sound Composer's AI (Task E - "all of them have AI like the C64"): your words read as the C64 composer reads them (a mood, a
/// speed, a key, a length, a style; music or a sound effect - SidComposerAi), the song written by music theory, then dressed for
/// the machine: as many channels as it plays (a pad of the chords and a counter-melody when it has room), instruments of its
/// kind (Paula / SAGA / IIgs / MEGA65: sampled-style waves; the desk: soft pads and sines), its own effects.
/// </summary>
public static class ComposerAi
{
    public static (ComposerSong Song, string Answer) Compose(string words, string platform, int? seed = null)
    {
        var (sid, answer) = SidComposerAi.Compose(words, seed);
        var song = ComposerSong.FromSid(sid);
        song.Platform = platform;
        int max = ComposerPlatform.MaxChannels(platform);
        var rnd = new Random(seed ?? Environment.TickCount);
        bool modern = platform is ComposerPlatform.Windows or ComposerPlatform.Linux or ComposerPlatform.Mac or ComposerPlatform.Ps3 or ComposerPlatform.Ps2;
        foreach (var i in song.Instruments)
            if (modern && i.Wave == ComposerWave.Triangle) i.Wave = ComposerWave.Sine;
        if (!song.IsEffect && song.Channels.Count >= 2 && max >= 4)
        {
            // a pad: the bass's notes held two octaves up, soft and wide
            var padInst = ComposerInstrument.Pad();
            if (modern) padInst.Wave = ComposerWave.Sine;
            song.Instruments.Add(padInst);
            int padIndex = song.Instruments.Count - 1;
            var pad = new ComposerChannel { Name = "Pad", Pan = 0.4, Volume = 0.55, ReverbSend = 0.4 };
            var bass = song.Channels[1].Cells;
            for (int r = 0; r < bass.Count; r++)
            {
                var b = bass[r];
                pad.Cells.Add(b.Note >= 0 && r % 8 == 0 ? new ComposerCell { Note = b.Note + 24, Instrument = padIndex, Volume = 40 } : new ComposerCell());
            }
            song.Channels.Add(pad);
            if (max >= 6)
            {
                // a counter-melody: the lead's notes a third (or sixth) below, every other one
                var counter = new ComposerChannel { Name = "Counter", Pan = -0.4, Volume = 0.45, ReverbSend = 0.3 };
                var lead = song.Channels[0].Cells;
                int shift = rnd.Next(2) == 0 ? -3 : -8;
                for (int r = 0; r < lead.Count; r++)
                {
                    var l = lead[r];
                    counter.Cells.Add(l.Note >= 0 && r % 4 == 2 ? new ComposerCell { Note = l.Note + shift, Instrument = 0, Volume = 36 } : l.Note == ComposerSong.NoteOff ? new ComposerCell { Note = ComposerSong.NoteOff } : new ComposerCell());
                }
                song.Channels.Add(counter);
            }
        }
        while (song.Channels.Count > max) song.Channels.RemoveAt(song.Channels.Count - 1);
        answer = answer.Replace(" On the C64 it plays on voice 3 over the music.", ""); // (b1092: not on a C64 here)
        return (song, answer + $" Dressed for {platform}: {song.Channels.Count} channel(s).");
    }
}
