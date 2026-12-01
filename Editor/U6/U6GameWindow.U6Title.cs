// Ultima 6 engine (U6GameWindow): Ultima 6's own title menu - Ultima 6 projects only (the Ultima 7 engine's paperdoll title and Save/Load screen are not used).
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// Ultima 6's main menu (Nuvie's original menu): over the title picture (System Settings > Ultima 6 > Title), four choices -
/// Introduction (the intro video again), Create New Character (a new game), Acknowledgments (the maker's words), Journey Onward
/// (the saved game; greyed when there is none). Up / Down and Enter, or a click. Saving is Ultima 6's: one saved game, Ctrl+S
/// saves it and Ctrl+R restores it - there is no Save/Load screen. Wherever the Ultima 7 engine would open its Save/Load screen
/// (the "Open Save/Load Screen" command, a dead avatar double-clicked) this menu comes up instead.
/// </summary>
public partial class U6GameWindow
{
    private Canvas? _u6Title;
    private int _u6TitlePick;
    private bool _u6Acks;
    /// <summary>Brought up during play (not the game's start): Escape goes back to the game, if the avatar lives.</summary>
    private bool _u6TitleInPlay;
    private static readonly string[] U6TitleChoices = { "TitleIntro", "TitleCreate", "TitleAcks", "TitleJourney" };

    /// <summary>The title made as a HUD (System Settings > Title Screen > HUD; issues.odt 2026-11-30), else null - Ultima 6's own menu.</summary>
    private HudDesign? TitleHudDesign => _systemSettings.Ultima6.TitleHudDesign;
    private readonly List<(HudPiece Piece, Rect Box)> _titleButtons = new();
    private readonly List<SpriteAnimator> _titleAnimators = new();
    private int _titleHover = -1, _titlePressed = -1;
    private bool _titleButtonRunning, _titleMouseHooked;

    private bool HasSavedGame => ProjectSession.ProjectIdProvider?.Invoke() is { } projectId && GameSaveStore.List(projectId).Count > 0;
    private bool IntroVideo => _systemSettings.Title.IntroVideoId is int v && v >= 0 && ProjectSession.Videos.Videos.Any(x => x.Id == v);
    private bool HasIntro => Hud.IntroCommands.Count > 0 || IntroVideo;

    /// <summary>The game's start: the intro video, then the menu.</summary>
    private void ShowU6Title()
    {
        if (IsShippedGame) GameStatusBar.Visibility = Visibility.Collapsed;
        SilenceAmbient();
        if (IntroVideo) PlayVideoCommand(new EventCommand { Parameters = { ["VideoId"] = _systemSettings.Title.IntroVideoId.ToString(), ["Skippable"] = "True" } }, _ => OpenU6Title(inPlay: false));
        else OpenU6Title(inPlay: false);
    }

    private void OpenU6Title(bool inPlay)
    {
        _u6TitleInPlay = inPlay;
        _u6Acks = false;
        _u6TitlePick = HasSavedGame ? 3 : 1;
        _titleHover = _titlePressed = -1;
        _titleButtonRunning = false;
        if (!_titleMouseHooked) { PreviewMouseMove += (_, e) => U6TitleHover(e.GetPosition(HudLayer)); _titleMouseHooked = true; }
        SilenceAmbient();
        if (_systemSettings.Title.MusicId >= 0) SoundPlayback.TryPlayFor(TitleMusicOwner, _resources, _systemSettings.Title.MusicId, _systemSettings.Title.MusicLoops, null);
        if (_u6Title is null)
        {
            _u6Title = new Canvas { Width = ScreenWidth, Height = ScreenHeight, Background = Brushes.Black, ClipToBounds = true };
            Panel.SetZIndex(_u6Title, 100000);
            HudLayer.Children.Add(_u6Title);
        }
        DrawU6Title();
        StatusText.Text = "";
    }

    private void DrawU6Title()
    {
        if (_u6Title is not { } title) return;
        title.Children.Clear();
        foreach (var animator in _titleAnimators) animator.Stop();
        _titleAnimators.Clear();
        _titleButtons.Clear();
        var u6 = _systemSettings.Ultima6;
        if (TitleHudDesign is { } th)
        {
            DrawTitleHud(title, th);
            if (!_u6Acks) return;
        }
        else if (SpriteOfLink(u6.TitleSprite) is { } picture) title.Children.Add(HudImage(picture, 0, 0, ScreenWidth, ScreenHeight, null, fit: true));
        int lineH = HudLineHeight("");
        if (_u6Acks)
        {
            var page = new HudPiece { X = 16, Y = 16, Width = (int)ScreenWidth - 32, Height = (int)ScreenHeight - 32 };
            var lines = u6.Acknowledgments.Replace("\r", "").Split('\n').SelectMany(l => HudWrap(l, page.Width, "")).ToList();
            title.Children.Add(HudWordsAt(page, string.Join("\n", lines)));
            return;
        }
        double width = U6TitleChoices.Max(c => HudTextWidth(W(c), "")) + 8;
        double left = (ScreenWidth - width) / 2, top = ScreenHeight - (U6TitleChoices.Length + 1) * (lineH + 2);
        for (int i = 0; i < U6TitleChoices.Length; i++)
        {
            double y = top + i * (lineH + 2);
            bool enabled = i switch { 0 => HasIntro, 3 => HasSavedGame, _ => true };
            if (i == _u6TitlePick)
            {
                var mark = new Rectangle { Width = width, Height = lineH + 2, Fill = new SolidColorBrush(Color.FromArgb(160, 0x60, 0x30, 0x10)), Stroke = Brushes.Gold, StrokeThickness = 1 };
                Canvas.SetLeft(mark, left);
                Canvas.SetTop(mark, y - 1);
                title.Children.Add(mark);
            }
            var words = HudWords(W(U6TitleChoices[i]), null);
            words.Opacity = enabled ? 1 : 0.4;
            Canvas.SetLeft(words, left + (width - HudTextWidth(W(U6TitleChoices[i]), "")) / 2);
            Canvas.SetTop(words, y);
            title.Children.Add(words);
        }
    }

    /// <summary>The title HUD: its frame, then its pieces in order - pictures, words, buttons (each in its look: its own, under the mouse
    /// or picked with the keys, pressed). Pieces of the game's own (the world, the text area, the panel) have no place on a title.</summary>
    private void DrawTitleHud(Canvas title, HudDesign th)
    {
        double sx = ScreenWidth / Math.Max(1, th.Width), sy = ScreenHeight / Math.Max(1, th.Height);
        if (SpriteOfLink(th.Frame) is { } frame) title.Children.Add(HudImage(frame, 0, 0, ScreenWidth, ScreenHeight, _titleAnimators));
        foreach (var piece in th.Pieces)
        {
            double x = piece.X * sx, y = piece.Y * sy, w = piece.Width * sx, h = piece.Height * sy;
            switch (piece.Kind)
            {
                case HudPieceKind.Picture when SpriteOfLink(piece.Sprite) is { } pic:
                    title.Children.Add(HudImage(pic, x, y, w, h, _titleAnimators));
                    break;
                case HudPieceKind.Label:
                    title.Children.Add(HudWordsAt(new HudPiece { X = (int)x, Y = (int)y, Width = (int)w, Height = (int)h, FontName = piece.FontName, TextColor = piece.TextColor },
                        string.Join("\n", piece.Text.Replace("\r", "").Split('\n').SelectMany(l => HudWrap(l, (int)Math.Max(8, w), piece.FontName)))));
                    break;
                case HudPieceKind.CustomButton:
                {
                    int index = _titleButtons.Count;
                    _titleButtons.Add((piece, new Rect(x, y, w, h)));
                    bool pressed = index == _titlePressed, over = index == _titleHover || (_titleHover < 0 && index == _u6TitlePick && _titlePickedByKeys);
                    var look = pressed && SpriteOfLink(piece.PressedSprite) is { } ps ? ps : over && SpriteOfLink(piece.HoverSprite) is { } hs ? hs : SpriteOfLink(piece.Sprite);
                    if (look is null) { title.Children.Add(HudWordsAt(new HudPiece { X = (int)x, Y = (int)y, Width = (int)w, Height = (int)h }, piece.Name)); break; }
                    var image = HudImage(look, x, y, w, h, _titleAnimators);
                    if (pressed && !piece.PressedSprite.IsSet) image.Opacity = 0.6; // no pressed look: its own, darkened
                    title.Children.Add(image);
                    break;
                }
            }
        }
    }

    private bool _titlePickedByKeys;

    /// <summary>The mouse over a title HUD's button: its look under the mouse.</summary>
    private void U6TitleHover(Point onScreen)
    {
        if (_u6Title is null || TitleHudDesign is null || _u6Acks || IsPlayingVideo) return;
        int over = TitleButtonAt(onScreen);
        if (over == _titleHover) return;
        _titleHover = over;
        if (over >= 0) { _u6TitlePick = over; _titlePickedByKeys = false; }
        DrawU6Title();
    }

    private int TitleButtonAt(Point onScreen)
    {
        for (int i = _titleButtons.Count - 1; i >= 0; i--) if (_titleButtons[i].Box.Contains(onScreen)) return i; // the topmost
        return -1;
    }

    /// <summary>A title HUD's button pressed (a click, or Enter on the one picked): its pressed look a moment, then its event.</summary>
    private void PressTitleButton(int index)
    {
        if (index < 0 || index >= _titleButtons.Count || _titleButtonRunning) return;
        var piece = _titleButtons[index].Piece;
        _titlePressed = index;
        DrawU6Title();
        var timer = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(150) };
        timer.Tick += (_, _) =>
        {
            timer.Stop();
            _titlePressed = -1;
            if (_u6Title is null) return;
            DrawU6Title();
            if (piece.EventPages.Count == 0 || piece.EventPages[0].Commands.Count == 0) return;
            _titleButtonRunning = true;
            RunTitleEvent(piece.EventPages[0].Commands, () => { _titleButtonRunning = false; if (_u6Title is not null) DrawU6Title(); });
        };
        timer.Start();
    }

    /// <summary>Title Menu Action (a title HUD's button's event, or any event): what the menu's choices do.</summary>
    private void U6TitleAction(string action)
    {
        switch (action)
        {
            case "Start the game":
                if (_u6Title is not null && !_u6TitleInPlay) CloseU6Title(); // the game begins (after the rest of the button's event)
                else { RestartRequested = true; Close(); }                  // in play: a fresh game
                break;
            case "Journey Onward (the saved game)":
                if (HasSavedGame) U6TitleChoose(3);
                break;
            case "Acknowledgments":
                if (_u6Title is not null) { _u6Acks = true; DrawU6Title(); }
                else U6Say(_systemSettings.Ultima6.Acknowledgments);
                break;
            case "Introduction (the intro video)":
                if (IntroVideo) PlayVideoCommand(new EventCommand { Parameters = { ["VideoId"] = _systemSettings.Title.IntroVideoId.ToString(), ["Skippable"] = "True" } }, _ => { if (_u6Title is not null) DrawU6Title(); });
                break;
        }
    }

    private void CloseU6Title()
    {
        if (_u6Title is null) return;
        foreach (var animator in _titleAnimators) animator.Stop();
        _titleAnimators.Clear();
        HudLayer.Children.Remove(_u6Title);
        _u6Title = null;
        SoundPlayback.StopFor(TitleMusicOwner);
        GameCanvas.Focus();
    }

    /// <summary>A key at the menu: Up / Down, Enter; Escape - the acknowledgments put away, or (brought up in play) back to the game.</summary>
    private bool U6TitleKey(KeyEventArgs e)
    {
        if (_u6Title is null) return false;
        e.Handled = true;
        if (e.IsRepeat && e.Key is not (Key.Up or Key.Down)) return true;
        if (_u6Acks) { _u6Acks = false; DrawU6Title(); return true; }
        if (TitleHudDesign is not null)
        {
            // A title HUD: the keys go through its buttons (a console's pad too), Enter presses the one picked.
            int n = _titleButtons.Count;
            switch (e.Key)
            {
                case Key.Up or Key.Left when n > 0: _u6TitlePick = (Math.Clamp(_u6TitlePick, 0, n - 1) + n - 1) % n; _titlePickedByKeys = true; _titleHover = -1; DrawU6Title(); break;
                case Key.Down or Key.Right or Key.Tab when n > 0: _u6TitlePick = (Math.Clamp(_u6TitlePick, 0, n - 1) + 1) % n; _titlePickedByKeys = true; _titleHover = -1; DrawU6Title(); break;
                case Key.Enter or Key.Return or Key.Space when n > 0: PressTitleButton(Math.Clamp(_u6TitlePick, 0, n - 1)); break;
                case Key.Escape when _u6TitleInPlay && !_gameOver: CloseU6Title(); break;
            }
            return true;
        }
        switch (e.Key)
        {
            case Key.Up: _u6TitlePick = (_u6TitlePick + U6TitleChoices.Length - 1) % U6TitleChoices.Length; DrawU6Title(); break;
            case Key.Down: _u6TitlePick = (_u6TitlePick + 1) % U6TitleChoices.Length; DrawU6Title(); break;
            case Key.Enter or Key.Return or Key.Space: U6TitleChoose(_u6TitlePick); break;
            case Key.Escape when _u6TitleInPlay && !_gameOver: CloseU6Title(); break;
        }
        return true;
    }

    /// <summary>A click at the menu: the choice under it (the acknowledgments: put away).</summary>
    private void U6TitleClick(Point onScreen)
    {
        if (_u6Title is null) return;
        if (_u6Acks) { _u6Acks = false; DrawU6Title(); return; }
        if (TitleHudDesign is not null) { PressTitleButton(TitleButtonAt(onScreen)); return; } // a title HUD: its button under the click
        int lineH = HudLineHeight("");
        double top = ScreenHeight - (U6TitleChoices.Length + 1) * (lineH + 2);
        int i = (int)Math.Floor((onScreen.Y - top + 1) / (lineH + 2));
        if (i < 0 || i >= U6TitleChoices.Length) return;
        _u6TitlePick = i;
        DrawU6Title();
        U6TitleChoose(i);
    }

    private void U6TitleChoose(int choice)
    {
        switch (choice)
        {
            case 0 when Hud.IntroCommands.Count > 0: // its scene (HUD Editor > Introduction scene)
                SoundPlayback.StopFor(TitleMusicOwner);
                RunTitleEvent(Hud.IntroCommands, () => { if (_u6Title is not null) OpenU6Title(_u6TitleInPlay); });
                break;
            case 0 when IntroVideo:
                SoundPlayback.StopFor(TitleMusicOwner);
                _u6Title!.Visibility = Visibility.Collapsed;
                PlayVideoCommand(new EventCommand { Parameters = { ["VideoId"] = _systemSettings.Title.IntroVideoId.ToString(), ["Skippable"] = "True" } }, _ => { if (_u6Title is { } t) { t.Visibility = Visibility.Visible; OpenU6Title(_u6TitleInPlay); } });
                break;
            case 1: // a new game: at the start, the game begins (its Create New Character scene first); in play, a fresh one
                if (_u6TitleInPlay) { RestartRequested = true; Close(); }
                else if (Hud.CreateCommands.Count > 0) { SoundPlayback.StopFor(TitleMusicOwner); RunTitleEvent(Hud.CreateCommands, CloseU6Title); }
                else CloseU6Title();
                break;
            case 2:
                _u6Acks = true;
                DrawU6Title();
                break;
            case 3 when HasSavedGame:
            {
                var projectId = ProjectSession.ProjectIdProvider!.Invoke()!.Value;
                var newest = GameSaveStore.List(projectId).OrderByDescending(s => s.SavedAtUtc).First();
                CloseU6Title();
                BeginDiskProgress();
                try { LoadGame(GameSaveStore.Read(projectId, newest, ReportDiskProgress), ""); EndDiskProgress(); }
                catch (Exception ex) { CancelDiskProgress(); GameError(ex, 1000); }
                break;
            }
        }
    }
}
