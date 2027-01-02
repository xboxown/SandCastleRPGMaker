// Ultima 6 engine (U6GameWindow): the HUD (HUD Editor) in play - Ultima 6 projects only.
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The game's screen as the HUD Editor made it, as Ultima 6 draws its own (Nuvie): the frame over the whole 320 x 200
/// screen, the world only inside the Game View (the avatar always in its middle), the text area with what happens and
/// what the player types, the panel showing one member - inventory or portrait and stats - and the buttons. A project
/// without a Game View yet: the world fills the screen, as before.
/// </summary>
public partial class U6GameWindow
{
    private HudDesign Hud => _systemSettings.Ultima6.Hud;

    /// <summary>The whole screen (the HUD's size), and the world's part of it (the Game View).</summary>
    private double _screenW = 320, _screenH = 200, _viewW = 320, _viewH = 200;
    private double ScreenWidth => _screenW;
    private double ScreenHeight => _screenH;
    private double ViewportWidth => _viewW;
    private double ViewportHeight => _viewH;

    private readonly List<SpriteAnimator> _hudAnimators = new();
    private readonly List<SpriteAnimator> _hudPanelAnimators = new();
    /// <summary>The panel's pieces (rebuilt when the member or the view changes) and the words that change (date, text area).</summary>
    private readonly List<FrameworkElement> _hudPanelVisuals = new();
    private readonly Dictionary<int, Canvas> _hudWordPieces = new();
    private readonly Dictionary<int, (Image Image, SpriteEntry Sprite)> _hudFramePieces = new();
    private readonly Dictionary<int, Image> _hudButtons = new();
    /// <summary>Pictures ticked In front (HUD Editor): moved over the panel's pieces each time the panel is drawn.</summary>
    private readonly List<Image> _hudFrontPictures = new();
    /// <summary>The member shown in the panel (null: the main character) and which view - Ultima 6's inventory or portrait.</summary>
    private CharacterDefinition? _hudMember;
    private HudPanelView _hudView = HudPanelView.Inventory;
    /// <summary>A custom panel view shown (its Id - b1190), 0 none: then _hudView is Always (neither inventory nor portrait).</summary>
    private int _hudCustomView;
    /// <summary>The HUD's own pieces (pictures, labels, buttons...) that belong to one panel view: shown only with it (b1191).</summary>
    private readonly List<(HudPiece Piece, UIElement Visual)> _hudViewVisuals = new();
    private bool _hudDefaultViewSet;
    /// <summary>The text area: lines already said (wrapped to its width), and the line being typed (a verb's prompt: "Move-").</summary>
    private readonly List<string> _hudLines = new();
    private string _hudPrompt = string.Empty;
    /// <summary>Change HUD Frame: the frame in play in place of the HUD Editor's (null: its own).</summary>
    private SpriteLink? _hudFrameOverride;
    /// <summary>The verb picked (a command button or its key) waiting for its target; null: none.</summary>
    private HudVerb? _hudVerb;

    /// <summary>Sizes the screen and the world's window by the HUD, then draws it. Called once, as the window is made.</summary>
    private void InitU6Hud()
    {
        var hud = Hud;
        _screenW = Math.Max(160, hud.Width);
        _screenH = Math.Max(100, hud.Height);
        if (hud.First(HudPieceKind.GameView) is { } view)
        {
            _viewW = Math.Max(16, view.Width);
            _viewH = Math.Max(16, view.Height);
            WorldView.Margin = new Thickness(view.X, view.Y, 0, 0);
        }
        else
        {
            (_screenW, _screenH, _viewW, _viewH) = (320, 200, 320, 200); // no HUD yet: the world fills the screen
            WorldView.Margin = new Thickness(0);
        }
        WorldView.Width = _viewW;
        WorldView.Height = _viewH;
        foreach (var layer in new FrameworkElement[] { CloudLayer, WeatherLayer, LightingOverlay, FlashOverlay, MessageLayer })
        {
            layer.Width = _viewW;
            layer.Height = _viewH;
        }
        BuildHud();
        InitializeU6Keys(); // Ultima 6's keys (U6GameWindow.U6Keys.cs)
        InitHudPanels(); // the HUD commands, custom panels (U6GameWindow.HudPanels.cs)
    }

    private void BuildHud()
    {
        foreach (var animator in _hudAnimators) animator.Stop();
        _hudAnimators.Clear();
        _hudWordPieces.Clear();
        _hudFramePieces.Clear();
        _hudButtons.Clear();
        _hudFrontPictures.Clear();
        _hudViewVisuals.Clear();
        HudBackLayer.Children.Clear();
        HudLayer.Children.Clear();
        HudBackLayer.Width = HudLayer.Width = _screenW;
        HudBackLayer.Height = HudLayer.Height = _screenH;
        var hud = Hud;
        if (hud.First(HudPieceKind.GameView) is null) return;
        if (SpriteOfLink(_hudFrameOverride ?? hud.Frame) is { } frameSprite) HudBackLayer.Children.Add(HudImage(frameSprite, 0, 0, _screenW, _screenH, _hudAnimators));

        foreach (var piece in HudPiecesNow) // (shown, as the HUD commands left them - U6GameWindow.HudPanels.cs)
        {
            int before = HudLayer.Children.Count;
            BuildHudPiece(piece);
            if (piece.ViewId > 0) // (in one panel view only: shown with it - b1191)
                for (int i = before; i < HudLayer.Children.Count; i++) _hudViewVisuals.Add((piece, HudLayer.Children[i]));
        }
        RefreshHudPanel();
        RefreshHudText();
        RefreshHudClock();
    }

    /// <summary>The pieces that belong to one panel view: shown only while it is (b1191 - the view changed, or the HUD built).</summary>
    private void ApplyHudViewVisuals()
    {
        foreach (var (piece, visual) in _hudViewVisuals)
            visual.Visibility = Hud.Shown(piece, _hudView, _hudCustomView) ? Visibility.Visible : Visibility.Collapsed;
    }

    private void BuildHudPiece(HudPiece piece)
    {
        var hud = Hud;
        {
            switch (piece.Kind)
            {
                case HudPieceKind.GameView:
                    break;
                case HudPieceKind.Label:
                    HudLayer.Children.Add(HudWordsAt(piece, piece.Text));
                    break;
                case HudPieceKind.Picture or HudPieceKind.Panel:
                    if (SpriteOfLink(piece.Sprite) is { } picture)
                    {
                        var image = HudImage(picture, piece.X, piece.Y, piece.Width, piece.Height, _hudAnimators);
                        HudLayer.Children.Add(image);
                        if (piece.Kind == HudPieceKind.Picture && piece.InFront) _hudFrontPictures.Add(image); // over the panel's pieces (RefreshHudPanel)
                    }
                    break;
                case HudPieceKind.CommandButton or HudPieceKind.CustomButton:
                {
                    var p = piece;
                    FrameworkElement look;
                    if (SpriteOfLink(piece.Sprite) is { } sprite)
                    {
                        var image = HudImage(sprite, piece.X, piece.Y, piece.Width, piece.Height, _hudAnimators);
                        _hudButtons[piece.Id] = image;
                        look = image;
                    }
                    else
                    {
                        // No sprite yet: its verb's first letter in a box, so it can be clicked and seen.
                        var box = new Border { Width = piece.Width, Height = piece.Height, BorderBrush = Brushes.Gray, BorderThickness = new Thickness(1), Background = Brushes.Black };
                        box.Child = HudWords(piece.Kind == HudPieceKind.CommandButton ? piece.Verb.ToString()[..1] : piece.Name[..Math.Min(1, piece.Name.Length)], null);
                        Canvas.SetLeft(box, piece.X);
                        Canvas.SetTop(box, piece.Y);
                        look = box;
                    }
                    look.IsHitTestVisible = true;
                    look.Cursor = Cursors.Hand;
                    look.MouseLeftButtonDown += (_, e) => { e.Handled = true; HudButtonClicked(p); };
                    HudLayer.Children.Add(look);
                    break;
                }
                case HudPieceKind.Compass or HudPieceKind.SunMoon:
                    if (SpriteOfLink(piece.Sprite) is { } dial)
                    {
                        var image = HudImage(dial, piece.X, piece.Y, piece.Width, piece.Height, null);
                        _hudFramePieces[piece.Id] = (image, dial);
                        HudLayer.Children.Add(image);
                    }
                    break;
                case HudPieceKind.TextArea or HudPieceKind.DateText:
                {
                    var holder = new Canvas { Width = piece.Width, Height = piece.Height, ClipToBounds = true, IsHitTestVisible = false };
                    Canvas.SetLeft(holder, piece.X);
                    Canvas.SetTop(holder, piece.Y);
                    _hudWordPieces[piece.Id] = holder;
                    HudLayer.Children.Add(holder);
                    break;
                }
            }
        }
    }

    // ---------- The panel: one member, inventory or portrait ----------

    private CharacterDefinition? HudMember => _hudMember is { } m && (m == _player || m.IsInParty) ? m : _player;

    /// <summary>Draws the panel's pieces for the shown member in the shown view (Ultima 6: one member at a time).</summary>
    private int _hudCarriedKey;

    /// <summary>Each frame: what the member shown carries or wears changed (an event took the cannonballs - issues.odt 2026-12-21): shown again.</summary>
    private void WatchCarried()
    {
        if (HudMember is not { } member || Hud.First(HudPieceKind.GameView) is null) return;
        var key = new HashCode();
        key.Add(member.Id);
        void Of(List<InventoryItemInstance> list)
        {
            foreach (var i in list) { key.Add(i.InstanceId); key.Add(i.ItemId); key.Add(i.Quantity); key.Add(i.IsLitRuntime); if (i.Contents.Count > 0) Of(i.Contents); }
            key.Add(list.Count);
        }
        Of(member.Inventory);
        foreach (var (slot, id) in member.EquippedSlots) { key.Add(slot); key.Add(id); }
        int now = key.ToHashCode();
        if (now == _hudCarriedKey) return;
        bool first = _hudCarriedKey == 0;
        _hudCarriedKey = now;
        if (!first) { RefreshHudPanel(); DrawHudCursors(); }
    }

    private void RefreshHudPanel()
    {
        if (!_hudDefaultViewSet) // the game's first look at the panel: the HUD's default view (b1190)
        {
            _hudDefaultViewSet = true;
            if (Hud.DefaultView == 1) _hudView = HudPanelView.Portrait;
            else if (Hud.DefaultView >= HudDesign.FirstCustomViewId && Hud.CustomViews.Any(v => v.Id == Hud.DefaultView)) { _hudCustomView = Hud.DefaultView; _hudView = HudPanelView.Always; }
        }
        ApplyHudViewVisuals(); // (the HUD's pieces of one view - b1191)
        foreach (var animator in _hudPanelAnimators) animator.Stop();
        _hudPanelAnimators.Clear();
        foreach (var visual in _hudPanelVisuals) HudLayer.Children.Remove(visual);
        _hudPanelVisuals.Clear();
        if (Hud.First(HudPieceKind.GameView) is null || HudMember is not { } member) return;
        if ((_talkStyle is null or { Portrait: U6TalkStyle.PortraitHud } ? _hudTalker : null) is var talkerShown && (talkerShown ?? _hudLooked) is { } talker) // talking (U6GameWindow.U6Talk.cs; Conversation Style's portrait), or someone looked at: the portrait and name
        {
            foreach (var piece in Hud.Pieces.Where(p => p.Kind is HudPieceKind.Portrait or HudPieceKind.MemberName))
            {
                var shown = piece.Kind == HudPieceKind.Portrait ? HudPortrait(piece, talker) : HudWordsAt(piece, talker.Name);
                if (shown is null) continue;
                _hudPanelVisuals.Add(shown);
                HudLayer.Children.Add(shown);
            }
            if (Hud.First(HudPieceKind.Portrait) is null && Hud.First(HudPieceKind.Panel) is { } panelPiece && HudPortrait(panelPiece, talker) is { } face)
            {
                _hudPanelVisuals.Add(face);
                HudLayer.Children.Add(face);
            }
            return;
        }
        if (HudPartyList() is { } partyList) // F10: the party instead (U6GameWindow.U6Verbs.cs)
        {
            _hudPanelVisuals.Add(partyList);
            HudLayer.Children.Add(partyList);
            return;
        }
        if (HudCastPanel() is { } spellbook) // Cast: the book (U6GameWindow.U6Cast.cs)
        {
            _hudPanelVisuals.Add(spellbook);
            HudLayer.Children.Add(spellbook);
            return;
        }
        foreach (var piece in HudPiecesNow)
        {
            if (!Hud.Shown(piece, _hudView, _hudCustomView)) continue; // (its view: inventory, portrait, a custom one - b1190)
            FrameworkElement? visual = piece.Kind switch
            {
                HudPieceKind.MemberName => HudWordsAt(piece, member.Name),
                HudPieceKind.CombatMode => HudWordsAt(piece, U6ModeWord(member)), // U6GameWindow.U6CombatModes.cs
                HudPieceKind.Weights => HudWordsAt(piece, HudPiece.WeightsText(piece.Text, EquippedWeight(member), Stat(member, BuiltInStatKind.Strength, 10), // (U6GameWindow.Weight.cs)
                    ItemWeights.Carried(member, _containers, _books, _objects), ItemWeights.MaxCarry(Stat(member, BuiltInStatKind.Strength, 10)))),
                HudPieceKind.Stats => HudWordsAt(piece, string.Join("\n", (piece.StatIds.Count > 0 ? _stats.Stats.Where(s => piece.StatIds.Contains(s.Id)) : _stats.Stats)
                    .Select(s => $"{s.Name} {StatText(member, s.Id)}"))),
                HudPieceKind.Portrait => HudPortrait(piece, member),
                HudPieceKind.BodySlot => HudBodySlot(piece, member),
                HudPieceKind.CarriedItems => HudCarried(piece, member),
                HudPieceKind.CharacterSprite => HudCharacterSprite(piece, member),
                HudPieceKind.PartyList => HudPartyList(piece), // (U6GameWindow.PartyList.cs - b1106)
                _ => null
            };
            if (visual is null) continue;
            _hudPanelVisuals.Add(visual);
            HudLayer.Children.Add(visual);
        }
        foreach (var front in _hudFrontPictures) // In front (HUD Editor): over the body slots and carried items just drawn
        {
            HudLayer.Children.Remove(front);
            HudLayer.Children.Add(front);
        }
    }

    private FrameworkElement? HudPortrait(HudPiece piece, CharacterDefinition member)
    {
        if (member.FaceSpriteName.Length == 0 || FindSprite(member.FaceSpriteGroup, member.FaceSpriteName) is not { Frames.Count: > 0 } face) return null;
        return HudImage(face, piece.X, piece.Y, piece.Width, piece.Height, _hudPanelAnimators, fit: true);
    }

    /// <summary>The Character Sprite (issues.odt 2026-12-08): the open bag's look, else a picture set on it (Set HUD Piece Picture), else the member's own, animated.</summary>
    private FrameworkElement? HudCharacterSprite(HudPiece piece, CharacterDefinition member)
    {
        SpriteEntry? sprite = null;
        if (_hudOpenBag is { } bag && Carries(member, bag)) sprite = CarriedLookNow(bag); // (open: its Open Sprite)
        sprite ??= HudStateOf(piece).Sprite is { } set ? SpriteOfLink(set) : null;
        sprite ??= ResolveCharacterSprite(member, PoseByName("Idle"), SpriteDirection.South, out _, out _);
        sprite ??= SpriteOfLink(piece.Sprite);
        return sprite is null ? null : HudImage(sprite, piece.X, piece.Y, piece.Width, piece.Height, _hudPanelAnimators, fit: true);
    }

    private FrameworkElement HudBodySlot(HudPiece piece, CharacterDefinition member)
    {
        var holder = new Canvas { Width = piece.Width, Height = piece.Height, IsHitTestVisible = false };
        Canvas.SetLeft(holder, piece.X);
        Canvas.SetTop(holder, piece.Y);
        if (SlotCoveredByTwoHanded(piece, member)) // a two-handed weapon held elsewhere: hidden, or another sprite (HUD Editor)
        {
            if (piece.WhileTwoHanded == 2 && SpriteOfLink(piece.TwoHandedSprite) is { } cover) holder.Children.Add(HudImage(cover, 0, 0, piece.Width, piece.Height, _hudPanelAnimators, fit: true));
            return holder;
        }
        var worn = member.EquippedSlots.TryGetValue(piece.Slot, out int id) ? member.Inventory.FirstOrDefault(i => i.InstanceId == id) : null;
        var sprite = worn is not null ? CarriedLookNow(worn) : SpriteOfLink(piece.Sprite);
        if (sprite is not null) holder.Children.Add(HudImage(sprite, 0, 0, piece.Width, piece.Height, worn is not null ? _hudPanelAnimators : null, fit: true)); // worn: it moves as on the map (issues.odt 2026-12-08)
        if (worn is not null) AddQuantity(holder, worn.Quantity, 0, 0, piece.Width, piece.Height);
        return holder;
    }

    /// <summary>A body slot set to hide or change (HUD Editor > While a two-handed weapon is held) while the member holds one in
    /// another slot - and has nothing in this one.</summary>
    private bool SlotCoveredByTwoHanded(HudPiece piece, CharacterDefinition member)
    {
        if (piece.WhileTwoHanded == 0 || member.EquippedSlots.ContainsKey(piece.Slot)) return false;
        foreach (var (slot, instanceId) in member.EquippedSlots)
            if (slot != piece.Slot && member.Inventory.FirstOrDefault(i => i.InstanceId == instanceId) is { } held && IsPaperdollItemTwoHanded(held)) return true;
        return false;
    }

    /// <summary>What the member carries and doesn't wear - and what's in the bag on their back - cell by cell.</summary>
    private FrameworkElement HudCarried(HudPiece piece, CharacterDefinition member)
    {
        var (columns, rows, cell, emptyLook) = CarriedGrid(piece); // an open bag: its own grid (Container Editor), here (U6GameWindow.U6Things.cs)
        var holder = new Canvas { Width = columns * cell, Height = rows * cell, IsHitTestVisible = false, ClipToBounds = true };
        Canvas.SetLeft(holder, piece.X);
        Canvas.SetTop(holder, piece.Y);
        var empty = SpriteOfLink(emptyLook);
        int total = CarriedTotal(piece);
        var (top, last) = CarriedScroll(piece); // a bag with more cells than fit: the rows from here on (U6GameWindow.U6Things.cs)
        for (int i = 0; i < columns * rows && i + top * columns < total; i++)
            if (empty is not null) holder.Children.Add(HudImage(empty, i % columns * cell, i / columns * cell, cell, cell, null));
        var layout = HudCellLayout(member, total); // each thing in its own cell (U6GameWindow.U6Things.cs)
        for (int at = top * columns; at < layout.Length && at < (top + rows) * columns; at++)
        {
            int n = at - top * columns;
            if (layout[at] is not { } item) continue;
            if (CarriedLookNow(item) is { } sprite) // a container by its state: locked, magically locked, open (U6GameWindow.Locks.cs)
                holder.Children.Add(HudImage(sprite, n % columns * cell, n / columns * cell, cell, cell, _hudPanelAnimators, fit: true)); // animated as on the map (issues.odt 2026-12-08)
            AddQuantity(holder, item.Quantity, n % columns * cell, n / columns * cell, cell, cell);
        }
        // More above, more below: a small arrow in the right corner.
        void Arrow(double y, bool up) => holder.Children.Add(new System.Windows.Shapes.Polygon
        {
            Fill = Brushes.Yellow, Stroke = Brushes.Black, StrokeThickness = 0.5, IsHitTestVisible = false,
            Points = up ? new PointCollection { new(columns * cell - 7, y + 4), new(columns * cell - 1, y + 4), new(columns * cell - 4, y) } : new PointCollection { new(columns * cell - 7, y), new(columns * cell - 1, y), new(columns * cell - 4, y + 4) }
        });
        if (top > 0) Arrow(0.5, up: true);
        if (top < last) Arrow(rows * cell - 5, up: false);
        return holder;
    }


    // ---------- The text area and the date ----------

    /// <summary>Ultima 6: what happens is told in the text area ("You see a wall.", "Chicken attacks rat.").</summary>
    private void U6Say(string text)
    {
        SoakLog("u6say: " + text);
        var box = TalkBoxPiece; // a conversation in a box of its own (Conversation Style)
        if ((box ?? Hud.First(HudPieceKind.TextArea)) is not { } area) return;
        var into = box is not null ? _boxLines : _hudLines;
        foreach (var paragraph in text.Replace("\r", "").Split('\n')) into.AddRange(ColourLines(HudWrap(ColourMarks(paragraph), area.Width, area.FontName)));
        int keep = Math.Max(1, area.Height / Math.Max(1, HudLineHeight(area.FontName)) * 4); // a few screens of history
        if (into.Count > keep) into.RemoveRange(0, into.Count - keep);
        RefreshHudText();
    }

    private void RefreshHudText()
    {
        if (Hud.First(HudPieceKind.TextArea) is not { } area || !_hudWordPieces.TryGetValue(area.Id, out var holder)) return;
        holder.Children.Clear();
        int lineH = HudLineHeight(area.FontName);
        var lines = _hudLines.ToList();
        bool boxed = TalkBoxPiece is not null;
        DrawTalkBox(); // the conversation's own box, if it has one (U6GameWindow.U6TalkStyle.cs)
        if (!boxed) lines.AddRange(ReplyListLines()); // picking from a list: the replies
        bool cursor = !boxed && (_hudVerb is not null || _hudPrompt.Length > 0 || _talkMore.Count > 0 || _pageWait);
        var cursorSprite = SpriteOfLink(area.Sprite);
        if (cursor) lines.AddRange(HudWrap(_hudPrompt + (cursorSprite is null ? "_" : ""), area.Width, area.FontName));
        int fit = Math.Max(1, area.Height / Math.Max(1, lineH));
        double y = 0;
        foreach (var line in lines.Skip(Math.Max(0, lines.Count - fit)))
        {
            var words = HudWords(line, area);
            Canvas.SetTop(words, y);
            holder.Children.Add(words);
            y += lineH;
        }
        // The cursor sprite (HUD Editor > Text Area): after the last words; one frame blinks, frames play.
        _cursorBlink?.Stop();
        _cursorAnimator?.Stop(); // (the last one's frames stop: a new one for the new picture)
        _cursorAnimator = null;
        if (!cursor || cursorSprite is null || lines.Count == 0) return;
        string last = lines[^1];
        int cw = DollLook.Frame(cursorSprite)?.PixelWidth ?? 6, ch = DollLook.Frame(cursorSprite)?.PixelHeight ?? lineH;
        // Words waiting for a key (a screenful written, more to come): the cursor at the text area's bottom right (the user, 2026-12-09)
        var (cx, cy) = (_talkMore.Count > 0 || _pageWait) && _hudVerb is null && _hudPrompt.Length == 0
            ? (Math.Max(0, area.Width - cw), Math.Max(0, area.Height - ch))
            : (HudTextWidth(last, area.FontName) + (last.Length > 0 ? 1 : 0), y - lineH);
        var image = HudImage(cursorSprite, cx, cy, cw, ch, null);
        if (cursorSprite.Frames.Count > 1) _cursorAnimator = new SpriteAnimator(cursorSprite, image, _resources, 0);
        else
        {
            _cursorBlink ??= new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(500) };
            _cursorBlink.Tick -= CursorBlinkTick;
            _cursorBlink.Tick += CursorBlinkTick;
            _cursorImage = image;
            _cursorBlink.Start();
        }
        holder.Children.Add(image);
    }

    private System.Windows.Threading.DispatcherTimer? _cursorBlink;
    private Image? _cursorImage;
    private SpriteAnimator? _cursorAnimator;
    private void CursorBlinkTick(object? sender, EventArgs e)
    {
        if (_cursorImage is { } image) image.Visibility = image.Visibility == Visibility.Visible ? Visibility.Hidden : Visibility.Visible;
    }

    /// <summary>Each game minute: the date and wind words, the compass and the sun and moons.</summary>
    private void RefreshHudClock()
    {
        string wind = HudWind();
        foreach (var piece in Hud.Pieces)
        {
            if (piece.Kind == HudPieceKind.DateText && _hudWordPieces.TryGetValue(piece.Id, out var holder))
            {
                holder.Children.Clear();
                int month = _clock.Day / 28 % 12 + 1, day = _clock.Day % 28 + 1, year = 161 + _clock.Day / 336; // Britannia: 12 months of 28 days, from 161
                holder.Children.Add(HudWords($"{month}-{day}-{year:0000} Wind:{wind}", piece));
            }
            else if (_hudFramePieces.TryGetValue(piece.Id, out var dial))
            {
                int frames = Math.Max(1, dial.Sprite.Frames.Count);
                int frame = piece.Kind == HudPieceKind.Compass
                    ? Array.IndexOf(WindNames, wind) is int w and >= 0 ? w * frames / 8 : 0
                    : (_clock.Hour * 60 + _clock.Minute) * frames / (24 * 60);
                if (DollLook.Frame(dial.Sprite, Math.Clamp(frame, 0, frames - 1)) is { } bitmap) dial.Image.Source = bitmap;
            }
        }
    }

    private static readonly string[] WindNames = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" };

    /// <summary>The wind: turns now and then through the day (Ultima 6 shows it beside the date); "C" while calm.</summary>
    private string HudWind() => WindNow(); // Set Wind's while it lasts (U6GameWindow.Wind.cs)

    private string HudWindOwn()
    {
        int hourOfGame = _clock.Day * 24 + _clock.Hour;
        int roll = (int)((uint)(hourOfGame / 3 * 2654435761u) >> 24) % 10;
        return roll == 0 ? "C" : WindNames[roll % 8];
    }

    // ---------- The buttons ----------

    private void HudButtonClicked(HudPiece piece)
    {
        if (piece.Kind == HudPieceKind.CommandButton) StartU6Verb(piece.Verb); // as its key: Rest, Cast and Combat do their own thing (U6GameWindow.U6Verbs.cs)
        else RunHudCustomButton(piece);
    }

    /// <summary>A verb picked: its prompt in the text area ("Move-"), waiting for what it's done to.</summary>
    private void StartHudVerb(HudVerb verb)
    {
        _hudVerb = verb;
        _hudPrompt = VerbWord(verb) + "-";
        ShowHudPressed(verb);
        RefreshHudText();
    }

    private void EndHudVerb()
    {
        _hudVerb = null;
        _hudPrompt = string.Empty;
        ShowHudPressed(null);
        RefreshHudText();
    }

    private static string VerbWord(HudVerb verb) => verb switch
    {
        HudVerb.Combat => "Combat",
        _ => verb.ToString()
    };

    /// <summary>The picked verb's button in its pressed look (its pressed sprite, else its own darkened).</summary>
    private void ShowHudPressed(HudVerb? verb)
    {
        foreach (var piece in Hud.Pieces.Where(p => p.Kind == HudPieceKind.CommandButton))
        {
            if (!_hudButtons.TryGetValue(piece.Id, out var image)) continue;
            bool pressed = verb == piece.Verb;
            var sprite = pressed && SpriteOfLink(piece.PressedSprite) is { } down ? down : SpriteOfLink(piece.Sprite);
            if (pressed && DollLook.Frame(sprite) is { } bitmap) image.Source = bitmap;
            image.Opacity = pressed && !piece.PressedSprite.IsSet ? 0.55 : 1;
        }
    }

    private readonly HashSet<int> _hudButtonsRunning = new();

    /// <summary>A custom button: its event, once - again on the next click once it has finished (Always, Only Once).</summary>
    private void RunHudCustomButton(HudPiece piece)
    {
        if (_hudButtonsRunning.Contains(piece.Id) || piece.EventPages.Count == 0 || piece.EventPages[0].Commands.Count == 0) return;
        _hudButtonsRunning.Add(piece.Id);
        RunHudButtonCommands(piece.EventPages[0].Commands, () => _hudButtonsRunning.Remove(piece.Id));
    }

    // ---------- Drawing helpers ----------

    private SpriteEntry? SpriteOfLink(SpriteLink link) => link.IsSet ? DollLook.SpriteOf(link, _sprites) : null;

    /// <summary>A sprite on the HUD at its place and size, animated when it has frames and a list to keep its animator in.</summary>
    /// <summary>A stack's number under it in a cell (U6QuantityDigits).</summary>
    private void AddQuantity(Canvas holder, int quantity, double x, double y, double w, double h)
    {
        if (U6QuantityDigits.Picture(quantity, _sprites) is not { } digits) return;
        var number = new Image { Source = digits, Width = digits.PixelWidth, Height = digits.PixelHeight, Stretch = Stretch.None, IsHitTestVisible = false };
        RenderOptions.SetBitmapScalingMode(number, BitmapScalingMode.NearestNeighbor);
        Canvas.SetLeft(number, x + (w - digits.PixelWidth) / 2);
        Canvas.SetTop(number, y + h - digits.PixelHeight);
        U6QuantityDigits.Pulse(number, quantity, _sprites); // the built-in digits pulse
        holder.Children.Add(number);
    }

    private Image HudImage(SpriteEntry sprite, double x, double y, double w, double h, List<SpriteAnimator>? animators, bool fit = false)
    {
        var image = new Image { Width = w, Height = h, Stretch = fit ? Stretch.Uniform : Stretch.Fill, IsHitTestVisible = false, SnapsToDevicePixels = true };
        RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
        if (sprite.Frames.Count > 1 && animators is not null) animators.Add(new SpriteAnimator(sprite, image, _resources, 0));
        else image.Source = DollLook.Frame(sprite);
        Canvas.SetLeft(image, x);
        Canvas.SetTop(image, y);
        return image;
    }

    private SpriteFont? HudFont(string name) => InGameFont; // Ultima 6: one font for every word (list item 58)

    private int HudLineHeight(string fontName) =>
        HudFont(fontName)?.RenderText("Ag", 1, null) is { } probe ? Math.Max(6, probe.PixelHeight + 1) : 8;

    /// <summary>One line of words in the piece's font and colour (InGameFont when none; a plain small font until it has glyphs).</summary>
    private FrameworkElement HudWords(string text, HudPiece? piece)
    {
        Brush? tint = piece is { TextColor.Length: > 0 } && ColorConverter.ConvertFromString(piece.TextColor) is Color c ? new SolidColorBrush(c) : null;
        if (text.Contains('\u0003')) return ColouredWords(text, piece); // [COLOR=...] words (U6GameWindow.TextColours.cs)
        if (text.Contains('\u0001'))
        {
            // Keywords (U6GameWindow.U6Talk.cs) in the keyword colour, the rest as the piece's.
            Brush keyTint = ColorConverter.ConvertFromString(KeywordColour) is Color k ? new SolidColorBrush(k) : Brushes.Gold; // Conversation Style's, else System Settings'
            var row = new StackPanel { Orientation = Orientation.Horizontal, IsHitTestVisible = false };
            bool inKeyword = false;
            foreach (var part in System.Text.RegularExpressions.Regex.Split(text, "([\u0001\u0002])"))
            {
                if (part == "\u0001") { inKeyword = true; continue; }
                if (part == "\u0002") { inKeyword = false; continue; }
                if (part.Length == 0) continue;
                // The font drops spaces at the ends of a piece of words: they're put back as gaps.
                double space = Math.Max(2, HudTextWidth("a a", piece?.FontName ?? "") - HudTextWidth("aa", piece?.FontName ?? ""));
                if (part.StartsWith(' ')) row.Children.Add(new Border { Width = space });
                if (part.Trim().Length == 0) continue;
                var segment = HudWords(part.Trim(), inKeyword ? new HudPiece { FontName = piece?.FontName ?? "", TextColor = "" } : piece);
                if (inKeyword)
                {
                    if (segment is Image img && HudFont(piece?.FontName ?? "")?.RenderText(part.Trim(), 1, keyTint) is { } colored) { img.Source = colored; img.Width = colored.PixelWidth; img.Height = colored.PixelHeight; }
                    else if (segment is TextBlock tb) tb.Foreground = keyTint;
                }
                row.Children.Add(segment);
                if (part.EndsWith(' ')) row.Children.Add(new Border { Width = space });
            }
            return row;
        }
        if (text.Length > 0 && HudFont(piece?.FontName ?? "")?.RenderText(text, 1, tint) is { } bitmap)
        {
            var image = new Image { Source = bitmap, Width = bitmap.PixelWidth, Height = bitmap.PixelHeight, Stretch = Stretch.None, IsHitTestVisible = false };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.NearestNeighbor);
            return image;
        }
        return new TextBlock { Text = text, Foreground = tint ?? Brushes.White, FontSize = 7, FontFamily = new FontFamily("Consolas"), IsHitTestVisible = false };
    }

    private FrameworkElement HudWordsAt(HudPiece piece, string text)
    {
        var holder = new Canvas { Width = piece.Width, Height = piece.Height, ClipToBounds = true, IsHitTestVisible = false };
        Canvas.SetLeft(holder, piece.X);
        Canvas.SetTop(holder, piece.Y);
        int lineH = HudLineHeight(piece.FontName);
        double y = 0;
        foreach (var line in text.Split('\n'))
        {
            var words = HudWords(line, piece);
            Canvas.SetTop(words, y);
            holder.Children.Add(words);
            y += lineH;
        }
        return holder;
    }

    private double HudTextWidth(string text, string fontName)
    {
        text = StripColourMarks(text.Replace("\u0001", "").Replace("\u0002", ""));
        if (text.Length == 0) return 0;
        if (HudFont(fontName)?.RenderText(text, 1, null) is { } bitmap) return bitmap.PixelWidth;
        return text.Length * 4.2; // the plain 7-point stand-in
    }

    /// <summary>Words wrapped to the width, word by word (a word longer than the line is cut).</summary>
    private List<string> HudWrap(string text, double width, string fontName)
    {
        var lines = new List<string>();
        var line = string.Empty;
        foreach (var word in text.Split(' '))
        {
            string candidate = line.Length == 0 ? word : line + " " + word;
            if (HudTextWidth(candidate, fontName) <= width || line.Length == 0)
            {
                line = candidate;
                continue;
            }
            lines.Add(line);
            line = word;
        }
        lines.Add(line);
        return lines;
    }
}

public partial class U6GameWindow
{
    /// <summary>A custom button's commands, the main character setting them off; done() once they have all finished (waits and all).</summary>
    private void RunHudButtonCommands(List<EventCommand> commands, Action done)
    {
        var (previous, previousStep) = (_activator, _activatedByCharacterStep);
        _activator = null;
        _activatedByCharacterStep = false;
        try
        {
            _execContext.SelfBookId = -1;
            EventCommandInterpreter.Run(commands, _execContext, new List<string>(), finished: done);
        }
        catch { done(); throw; }
        finally { (_activator, _activatedByCharacterStep) = (previous, previousStep); }
    }
}
