using System.IO;
using System.Windows;
using System.Windows.Controls;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 5 Commodore 64 mode (File > New Project > Style: Ultima 5 Commodore 64; ultima5.txt C1-C6): an Ultima 5 project whose game
/// runs on a real Commodore 64 with a 1581 drive, on its own 6502 player (Player/c64), from a D81 only. The same editor, kept inside
/// the C64 (Commodore64Limits): the Sprite Editor paints with the C64's 16 colours only, maps up to 128 x 128, 16 x 16 tiles, no
/// videos, SID sound. Tools > Commodore 64 Check lists what doesn't fit; Build makes the D81; Test runs it in VICE (x64sc, the
/// 1581 emulated in full - the game runs code in the drive).
/// </summary>
public partial class MainWindow
{
    private bool IsCommodore64 => IsUltima5 && _projectMachine == GameMachine.Commodore64;
    private MenuItem? _c64CheckMenuItem, _c64EmulatorMenuItem;
    private Separator? _c64Separator;

    private void ApplyCommodore64Tools()
    {
        if (_c64CheckMenuItem is null)
        {
            _c64Separator = new Separator();
            _c64CheckMenuItem = new MenuItem { Header = "Commodore 64 Check...", ToolTip = "Everything in the project the Commodore 64 can't hold: map sizes, tiles, colours per cell, sprite sizes, sounds" };
            _c64CheckMenuItem.Click += (_, _) => ShowCommodore64Check(onlyIfProblems: false);
            _c64EmulatorMenuItem = new MenuItem { Header = "Commodore 64 Emulator (VICE)...", ToolTip = "Where VICE's x64sc.exe is - Test the Engine runs the D81 in it, the 1581 drive emulated in full" };
            _c64EmulatorMenuItem.Click += (_, _) => PickViceEmulator(force: true);
            ToolsMenu.Items.Insert(0, _c64Separator);
            ToolsMenu.Items.Insert(0, _c64EmulatorMenuItem);
            ToolsMenu.Items.Insert(0, _c64CheckMenuItem);
        }
        var show = IsCommodore64 ? Visibility.Visible : Visibility.Collapsed;
        _c64CheckMenuItem.Visibility = _c64EmulatorMenuItem!.Visibility = _c64Separator!.Visibility = show;
    }

    // ---- The check ------------------------------------------------------------------------------------------------

    /// <summary>Everything the Commodore 64 can't hold; empty = the game fits. "Note:" lines don't stop the Build.</summary>
    private List<string> Commodore64Problems()
    {
        var problems = new List<string>();
        var maps = _worlds.Count > 0 ? _worlds : _map is null ? new List<MapData>() : new List<MapData> { _map };
        if (maps.Count == 0) problems.Add("There is no map yet (Maps tab > Add Map).");
        if (maps.Count > Commodore64Limits.MaxMaps) problems.Add($"{maps.Count} maps: the Commodore 64 game holds {Commodore64Limits.MaxMaps} at most.");
        foreach (var m in maps)
        {
            if (m.Width > Commodore64Limits.MaxMapWidth || m.Height > Commodore64Limits.MaxMapHeight)
                problems.Add($"Map \"{m.MapName}\" is {m.Width} x {m.Height}: at most {Commodore64Limits.MaxMapWidth} x {Commodore64Limits.MaxMapHeight} (Maps tab > Resize).");
            if (m.Tileset.TileWidth != Commodore64Limits.TileSize || m.Tileset.TileHeight != Commodore64Limits.TileSize)
                problems.Add($"Map \"{m.MapName}\": its tiles are {m.Tileset.TileWidth} x {m.Tileset.TileHeight} - the Commodore 64's are 16 x 16.");
            if (m.Characters.Count > Commodore64Limits.MaxCharactersPerMap) problems.Add($"Map \"{m.MapName}\" has {m.Characters.Count} characters: {Commodore64Limits.MaxCharactersPerMap} at most.");
            if (m.Objects.Count > Commodore64Limits.MaxObjectsPerMap) problems.Add($"Map \"{m.MapName}\" has {m.Objects.Count} objects: {Commodore64Limits.MaxObjectsPerMap} at most.");
        }
        if (_videoDatabase.Videos.Count > 0) problems.Add($"Note: the project has {_videoDatabase.Videos.Count} video(s): the Commodore 64 plays none - they are left out.");
        int samples = _resourceDatabase.Entries.Count(r => r.Kind is ResourceKind.Sound or ResourceKind.Music);
        if (samples > 0) problems.Add($"Note: {samples} sound(s) and music: the Commodore 64 plays SID sound - the game makes SID sounds of its own for now.");
        try
        {
            var tiles = new HashSet<string>();
            foreach (var m in maps) foreach (var key in CellKeys(m)) tiles.Add(key);
            if (tiles.Count > Commodore64Limits.MaxTiles) problems.Add($"The maps use {tiles.Count} different tiles: the Commodore 64 game holds {Commodore64Limits.MaxTiles}.");
            // Colours: only the C64's 16; each 8 x 8 quarter of a tile at most 4 (multicolour: 3 and the background).
            int offPalette = 0, crowded = 0;
            foreach (var key in tiles.Take(400))
                foreach (var part in key.Length == 0 ? Array.Empty<string>() : key.Split('|'))
                {
                    int colon = part.LastIndexOf(':');
                    if (TilePixels(part[..colon], int.Parse(part[(colon + 1)..])) is not { } px) continue;
                    if (px.Any(c => (c >> 24) >= 128 && !Commodore64Limits.IsPaletteColour((byte)(c >> 16), (byte)(c >> 8), (byte)c))) offPalette++;
                    for (int q = 0; q < 4; q++)
                    {
                        var cell = new HashSet<uint>();
                        for (int y = 0; y < 8; y++) for (int x = 0; x < 8; x++) { uint c = px[(q / 2 * 8 + y) * 16 + q % 2 * 8 + x]; if ((c >> 24) >= 128) cell.Add(c & 0xFFFFFF); }
                        if (cell.Count > Commodore64Limits.ColoursPerCell - 1) { crowded++; break; }
                    }
                }
            if (offPalette > 0) problems.Add($"{offPalette} tile(s) use colours that aren't the C64's 16 - open the tilesheet in the Sprite Editor and save it (it turns them into the C64's).");
            if (crowded > 0) problems.Add($"Note: {crowded} tile(s) have an 8 x 8 quarter with more than 3 colours besides the background - the C64 draws the 3 most used there.");
        }
        catch (Exception ex) { problems.Add("Note: the tiles couldn't all be read (" + ex.Message + ")."); }
        // Characters' and objects' pictures: one tile each, 16 x 16.
        int big = 0;
        foreach (var group in _spriteDatabase.Groups.Where(g => g.Identity is SpriteFolderIdentity.Character or SpriteFolderIdentity.Object))
            foreach (var sprite in group.Sprites)
                if (sprite.Frames.FirstOrDefault() is { } f && FrameCache.Get(f.FilePath) is { } pic && (pic.PixelWidth > Commodore64Limits.MaxSpriteWidth || pic.PixelHeight > Commodore64Limits.MaxSpriteHeight)) big++;
        if (big > 0) problems.Add($"{big} character / object sprite(s) are bigger than {Commodore64Limits.MaxSpriteWidth} x {Commodore64Limits.MaxSpriteHeight}: the Commodore 64 draws them as one tile.");
        return problems;
    }

    private bool ShowCommodore64Check(bool onlyIfProblems)
    {
        var problems = Commodore64Problems();
        bool blocking = problems.Any(p => !p.StartsWith("Note:"));
        if (problems.Count == 0)
        {
            if (!onlyIfProblems) MessageBox.Show(this, "Everything fits the Commodore 64.", "Commodore 64 Check", MessageBoxButton.OK, MessageBoxImage.Information);
            return true;
        }
        string text = string.Join("\n", problems.Take(25).Select(p => "- " + p)) + (problems.Count > 25 ? $"\n...and {problems.Count - 25} more." : "");
        MessageBox.Show(this, (blocking ? "The Commodore 64 can't hold this yet:\n\n" : "Note:\n\n") + text, "Commodore 64 Check", MessageBoxButton.OK, blocking ? MessageBoxImage.Warning : MessageBoxImage.Information);
        return !blocking;
    }

    // ---- VICE ---------------------------------------------------------------------------------------------------------

    private static string ViceSettingFile => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "SandcastleRpgMaker", "vice.txt");

    /// <summary>VICE's x64sc.exe: the one picked before, else asked for (once).</summary>
    private string? PickViceEmulator(bool force = false)
    {
        try { if (!force && File.Exists(ViceSettingFile) && File.ReadAllText(ViceSettingFile).Trim() is { Length: > 0 } saved && File.Exists(saved)) return saved; } catch { }
        var dialog = new Microsoft.Win32.OpenFileDialog { Title = "Where is VICE's x64sc.exe? (the Commodore 64 emulator)", Filter = "x64sc.exe|x64sc.exe|Programs|*.exe" };
        if (dialog.ShowDialog(this) != true) return null;
        try { Directory.CreateDirectory(Path.GetDirectoryName(ViceSettingFile)!); File.WriteAllText(ViceSettingFile, dialog.FileName); } catch { }
        return dialog.FileName;
    }
}

public partial class MainWindow
{
    /// <summary>Build: the D81 (Player/c64 - the 6502 player and the 1581's own code). Until the player is ready: the check only.</summary>
    private void BuildCommodore64Game()
    {
        if (!ShowCommodore64Check(onlyIfProblems: true)) return;
        MessageBox.Show(this, "The Commodore 64 player (6502, married to the 1581) is being written - Build makes the D81 when it is ready. The Commodore 64 Check passed: the project fits.", "Build", MessageBoxButton.OK, MessageBoxImage.Information);
    }

    private void LaunchCommodore64Test()
    {
        if (!ShowCommodore64Check(onlyIfProblems: true)) return;
        MessageBox.Show(this, "The Commodore 64 player is being written - Test the Engine runs the D81 in VICE when it is ready.", "Test the Engine", MessageBoxButton.OK, MessageBoxImage.Information);
    }
}
