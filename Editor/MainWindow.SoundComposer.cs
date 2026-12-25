using System.Windows;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

public partial class MainWindow
{
    /// <summary>The platform last picked at Build (the Sound Composer opens on its tab).</summary>
    private BuildPlatform? _lastBuildPlatform;

    /// <summary>Tools > Sound Composer (Task E): every platform's tab - or, for an Ultima 6 Apple IIgs / MEGA65 project, only its own.</summary>
    private void SoundComposerMenuItem_Click(object sender, RoutedEventArgs e)
    {
        if (IsCommodore64) { OpenSidComposer(); return; } // the C64's own composer (its own mode - no tabs)
        OpenSoundComposer();
    }

    private static string ComposerPlatformOf(BuildPlatform p) => p switch
    {
        BuildPlatform.Linux => ComposerPlatform.Linux,
        BuildPlatform.MacModern or BuildPlatform.MacPowerPC => ComposerPlatform.Mac,
        BuildPlatform.MorphOS => ComposerPlatform.MorphOs,
        BuildPlatform.AmigaOS4 => ComposerPlatform.AmigaOs4,
        BuildPlatform.Amiga68k => ComposerPlatform.Amiga68k,
        BuildPlatform.AmigaVampire => ComposerPlatform.Vampire,
        BuildPlatform.PlayStation2 => ComposerPlatform.Ps2,
        BuildPlatform.PlayStation3 => ComposerPlatform.Ps3,
        _ => ComposerPlatform.Windows
    };

    private void OpenSoundComposer(ResourceEntry? entry = null)
    {
        string[] platforms = IsAppleIIgs ? new[] { ComposerPlatform.Iigs } : IsMega65 ? new[] { ComposerPlatform.Mega65 } : ComposerPlatform.All;
        string start = platforms.Length == 1 ? platforms[0] : ComposerPlatformOf(_lastBuildPlatform ?? BuildPlatform.Windows);
        var window = new SoundComposerWindow(_resourceDatabase, entry, platforms, start) { Owner = this };
        window.Show();
    }
}
