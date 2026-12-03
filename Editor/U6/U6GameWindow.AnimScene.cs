using System.IO;
// Ultima 6 engine (U6GameWindow) - Ultima 6 projects only.
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Play Animation Scene (Ultima 6 tab, IIgs list item 69 - the user): a scene of Tools > Animation Scenes (a sprite of the group
/// "Animation Scenes") over the whole screen or the Game View - each frame for its own time, its sound with it - and the event
/// goes on when it ends (a key or a click skips it, if so). Over a scene already up (Begin Scene) it plays on it and leaves it
/// up; otherwise the screen comes back after it. The Apple IIgs plays the same (ext.s XtAnim).
/// </summary>
public partial class U6GameWindow
{
    private bool PlayAnimSceneCommand(EventCommand c, Action<bool> done)
    {
        if (ProjectSession.IsUltima5) { done(true); return true; } // Ultima 5: no Animation Scenes - passed over
        var sprite = _sprites.Groups.FirstOrDefault(g => g.Name == c.Get("SpriteGroup"))?.Sprites.FirstOrDefault(s => s.Name == c.Get("SpriteName"))
                     ?? _sprites.Groups.SelectMany(g => g.Sprites).FirstOrDefault(s => s.Name == c.Get("SpriteName"));
        if (sprite is null || sprite.Frames.Count == 0) { done(false); return true; }
        bool ownScene = _scene is null;
        if (ownScene) BeginScene(c.Get("Area") == "The Game View", "#000000");
        var scene = _scene!;
        var image = new Image { Width = scene.Width, Height = scene.Height, Stretch = Stretch.Uniform };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        scene.Children.Add(image);
        var timer = new DispatcherTimer();
        int i = -1;
        bool over = false;
        bool skipping = c.Get("Skip") != "False";
        void Finish()
        {
            if (over) return;
            over = true;
            timer.Stop();
            if (_sceneKeyWait is not null && skipping) _sceneKeyWait = null;
            if (ownScene) EndScene(); else scene.Children.Remove(image);
            done(true);
        }
        if (skipping) _sceneKeyWait = (Finish, null);
        void Next()
        {
            if (++i >= sprite.Frames.Count || _scene != scene) { Finish(); return; }
            var f = sprite.Frames[i];
            try { var b = new BitmapImage(); b.BeginInit(); b.CacheOption = BitmapCacheOption.OnLoad; b.UriSource = new Uri(Path.GetFullPath(f.FilePath)); b.EndInit(); image.Source = b; }
            catch { image.Source = null; }
            if (f.SoundResourceId >= 0) SoundPlayback.TryPlayFor(this, _resources, f.SoundResourceId, false);
            timer.Interval = TimeSpan.FromMilliseconds(Math.Max(15, f.DurationMs));
        }
        timer.Tick += (_, _) => Next();
        Next();
        timer.Start();
        return true;
    }
}
