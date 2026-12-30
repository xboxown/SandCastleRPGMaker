// Ultima 6 engine (U6GameWindow) - copied from the Ultima 7 engine (GameTestWindow, build 523) and changed for Ultima 6 here only.
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Threading;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The engine's own mouse pointer, Exult-style (mouse.h / mouse.cc): the
/// operating system's pointer is switched off for the whole game window
/// (ForceCursor, so no gump or control can bring it back) and a sprite
/// pointer is drawn on top of everything instead, at the game's own scale,
/// its hot spot at the sprite's Origin. The resting pointer is the hand;
/// refusals flash another pointer for 600 ms (Mouse::flash_shape) and then
/// the hand returns. A pointer with no sprite assigned shows as a black
/// square of the pointer size. Animated pointer sprites animate, with any
/// per-frame sound, through the same SpriteAnimator everything else uses.
/// </summary>
public partial class U6GameWindow
{
    private SystemSettings _systemSettings = new();
    private readonly Border _pointerHost = new() { IsHitTestVisible = false };
    private readonly Image _pointerImage = new() { IsHitTestVisible = false, Stretch = Stretch.Fill };
    private SpriteAnimator? _pointerAnimator;
    private MousePointerKind? _shownPointer;
    private DispatcherTimer? _pointerFlashTimer;
    /// <summary>The hot spot - the exact pixel that "points" - in unscaled sprite pixels.</summary>
    private Point _pointerHotspot;
    private double _pointerScale = -1;
    private Point _lastPointerPosition;

    /// <summary>Called once from the constructor.</summary>
    private void InitializePointer(SystemSettings settings)
    {
        _systemSettings = settings;
        Cursor = Cursors.None;
        ForceCursor = true; // overrides every child's own Cursor (gump hand cursors, buttons, ...) - the Windows pointer never shows in the game
        RenderOptions.SetBitmapScalingMode(_pointerImage, BitmapScalingMode.NearestNeighbor);
        _pointerHost.Child = _pointerImage;
        PointerCanvas.Children.Add(_pointerHost);

        // handledEventsToo: the drag pipeline marks every move during a drag as handled, which would otherwise skip this and freeze the pointer while the dragged item moves.
        AddHandler(PreviewMouseMoveEvent, new MouseEventHandler((_, e) => MovePointer(e.GetPosition(PointerCanvas))), handledEventsToo: true);
        MouseLeave += (_, _) => _pointerHost.Visibility = Visibility.Hidden;
        MouseEnter += (_, e) =>
        {
            _pointerHost.Visibility = Visibility.Visible;
            MovePointer(e.GetPosition(PointerCanvas));
        };

        _pointerFlashTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(MousePointerCatalog.FlashMilliseconds) };
        _pointerFlashTimer.Tick += (_, _) =>
        {
            _pointerFlashTimer.Stop();
            ShowPointer(RestingPointer);
        };
        Closed += (_, _) => { _pointerFlashTimer.Stop(); _pointerAnimator?.Stop(); };
        Closed += (_, _) => { if (!IsShippedGame) MainWindow.AfterU6Test(); }; // the Floating Text tab shown or hidden after a test (b1137)

        _pointerHost.Visibility = IsMouseOver ? Visibility.Visible : Visibility.Hidden;
        ShowPointer(RestingPointer);
    }

    /// <summary>Exult Mouse::flash_shape: show this pointer for 600 ms, then return to the hand.</summary>
    private void FlashPointer(MousePointerKind kind, bool playSound = true)
    {
        if (U6Pointers) return; // Ultima 6: no refusal pointers - the text area tells it
        ShowPointer(kind);
        if (!playSound) { _pointerFlashTimer?.Stop(); _pointerFlashTimer?.Start(); return; } // something else makes the sound
        // Exult plays a sound together with the flash (drag.cc: flash_shape(Mouse::redx); play_sound_effect(76)) - here that sound is the pointer sprite's own, set per frame in the Sprite Editor: its first frame's sound plays the moment it flashes, the rest as the animation reaches them.
        if (MousePointerCatalog.Resolve(_sprites, _systemSettings.MousePointers.Sprites.GetValueOrDefault(kind)) is { } sprite)
            MousePointerCatalog.PlayFirstFrameSound(sprite, _resources);
        _pointerFlashTimer?.Stop();
        _pointerFlashTimer?.Start();
    }

    /// <summary>A refusal the player should see and feel: the message in the status bar, and the matching Exult pointer flashed.</summary>
    private void Refuse(MousePointerKind pointer, string message)
    {
        StatusText.Text = message;
        if (!_quietRefusals) FlashPointer(pointer); // an event's hand-over: nobody dragged anything

    }

    private void ShowPointer(MousePointerKind kind)
    {
        if (U6Pointers) { MovePointer(_lastPointerPosition); return; } // Ultima 6's own pointers, chosen by where the mouse is
        if (_shownPointer == kind) return;
        _shownPointer = kind;
        _pointerAnimator?.Stop();
        _pointerAnimator = null;
        _pointerImage.Source = null;

        var sprite = MousePointerCatalog.Resolve(_sprites, _systemSettings.MousePointers.Sprites.GetValueOrDefault(kind));
        if (sprite is not null)
        {
            _pointerHost.Background = null;
            _pointerHotspot = new Point(sprite.OriginX, sprite.OriginY);
            _pointerAnimator = new SpriteAnimator(sprite, _pointerImage, _resources);
        }
        else
        {
            // No sprite: a black square, per spec - never the Windows pointer.
            _pointerHost.Background = Brushes.Black;
            _pointerHotspot = new Point(0, 0);
        }
        _pointerScale = -1; // re-apply size for the new pointer
        MovePointer(_lastPointerPosition);
    }

    /// <summary>All pointers share one size (System Settings); 16x16 until one is chosen.</summary>
    private (int Width, int Height) PointerSize()
    {
        var pointers = _systemSettings.MousePointers;
        return pointers.Width > 0 && pointers.Height > 0 ? (pointers.Width, pointers.Height) : (16, 16);
    }

    // ---------- Ultima 6's pointers (Nuvie MapWindow::update_mouse_cursor) ----------

    private bool U6Pointers => Hud.First(HudPieceKind.GameView) is not null;
    private string? _u6PointerShown;

    /// <summary>The crosshairs on the avatar or while a verb waits for its target; else the arrow (over the map too - no direction arrows, list item 59).</summary>
    private string U6PointerKey(Point position)
    {
        if (_u6Title is not null || _scene is not null || _pointer is { IsDragging: true }) return "U6.Arrow";
        var inView = PointerCanvas.TranslatePoint(position, WorldView);
        if (inView.X < 1 || inView.Y < 1 || inView.X >= ViewportWidth - 1 || inView.Y >= ViewportHeight - 1) return "U6.Arrow";
        if (_hudVerb is not null) return "U6.Crosshair";
        var world = PointerCanvas.TranslatePoint(position, GameCanvas);
        int dx = (int)Math.Floor(world.X / _tileWidth) - _playerX, dy = (int)Math.Floor(world.Y / _tileHeight) - _playerY;
        if (dx == 0 && dy == 0) return "U6.Crosshair";
        return "U6.Arrow"; // (list item 59, the user: no direction arrows in Ultima 6 mode - the arrow and the crosshairs only; played with the keyboard)
    }

    private void ShowU6Pointer(string key)
    {
        if (_u6PointerShown == key) return;
        _u6PointerShown = key;
        _pointerAnimator?.Stop();
        _pointerAnimator = null;
        _pointerImage.Source = null;
        if (MousePointerCatalog.Resolve(_sprites, _systemSettings.MousePointers.U8Arrows.GetValueOrDefault(key)) is { } sprite)
        {
            _pointerHost.Background = null;
            _pointerHotspot = new Point(sprite.OriginX, sprite.OriginY);
            _pointerAnimator = new SpriteAnimator(sprite, _pointerImage, _resources);
        }
        else
        {
            _pointerHost.Background = Brushes.Black; // not drawn yet: a black square, never the Windows pointer
            _pointerHotspot = new Point(0, 0);
        }
        _pointerScale = -1;
    }

    private void MovePointer(Point position)
    {
        _lastPointerPosition = position;
        if (U6Pointers)
        {
            string key = U6PointerKey(position);
            // A verb waiting for its target: one cross - the map cursor follows the mouse (the arrows move it too), no second pointer over the map.
            bool aiming = key == "U6.Crosshair" && _hudVerb is not null && _hudFocus == HudFocus.Map;
            if (aiming)
            {
                var world = PointerCanvas.TranslatePoint(position, GameCanvas);
                var cell = ((int)Math.Floor(world.X / _tileWidth), (int)Math.Floor(world.Y / _tileHeight));
                if (cell != _mapCursor) { _mapCursor = cell; DrawHudCursors(); }
            }
            _pointerImage.Opacity = aiming ? 0 : 1;
            _pointerHost.Background = aiming ? null : _pointerHost.Background;
            ShowU6Pointer(key);
            if (aiming) _pointerHost.Background = null;
        }
        // Same scale as the game world (Exult scales its pointer with the whole screen) - kept in step if the window is resized.
        double scale = ViewportScale.ScaleX;
        if (scale != _pointerScale)
        {
            _pointerScale = scale;
            var (width, height) = PointerSize();
            _pointerHost.Width = width * scale;
            _pointerHost.Height = height * scale;
        }
        Canvas.SetLeft(_pointerHost, position.X - _pointerHotspot.X * scale);
        Canvas.SetTop(_pointerHost, position.Y - _pointerHotspot.Y * scale);
    }
}
