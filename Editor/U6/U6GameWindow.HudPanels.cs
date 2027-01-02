// Ultima 6 engine (U6GameWindow): the HUD's pieces and panels in play - Ultima 6 projects only.
using System.Windows.Input;
using SandcastleRpgMaker.Engine;

namespace SandcastleRpgMaker.Editor;

/// <summary>
/// The HUD in play, as the HUD commands change it (the user, 2026-11-26: serious power for the HUD, in place of paperdolls):
/// any piece shown, hidden or toggled, moved, its picture or (a Label's) words changed; custom panels - every Panel after the
/// first (the main one shows a member) - closed as the game starts unless ticked Open at the start, opened and closed by
/// their key (HUD Editor) or Show / Hide HUD Panel, their key switched off and on (Enable / Disable Panel Key); a piece in a
/// custom panel shows only while it is open. All kept in saves (GameSave.U6HudPieces). The HUD Editor's pieces stay as made.
/// </summary>
public partial class U6GameWindow
{
    /// <summary>Each piece the commands changed (by its Id).</summary>
    private readonly Dictionary<int, U6HudPieceState> _hudState = new();

    private U6HudPieceState HudStateOf(HudPiece piece)
    {
        if (!_hudState.TryGetValue(piece.Id, out var state)) _hudState[piece.Id] = state = new U6HudPieceState { Id = piece.Id };
        return state;
    }

    /// <summary>Shown by itself: as a command left it, else a custom panel as ticked (Open at the start), anything else shown.</summary>
    private bool HudPieceOwnShown(HudPiece piece) =>
        _hudState.TryGetValue(piece.Id, out var state) && state.Shown is bool shown ? shown : !Hud.IsCustomPanel(piece) || piece.StartsOpen;

    /// <summary>On the screen now: shown, and its custom panel (if in one) open.</summary>
    private bool HudPieceShown(HudPiece piece)
    {
        if (!HudPieceOwnShown(piece)) return false;
        if (piece.PanelId > 0 && piece.Kind != HudPieceKind.Panel)
            return Hud.Piece(piece.PanelId) is { } panel && Hud.IsCustomPanel(panel) && HudPieceOwnShown(panel);
        return true;
    }

    /// <summary>The piece as it is now: moved, another picture, other words (a copy - the HUD Editor's stays as made).</summary>
    private HudPiece HudPieceNow(HudPiece piece)
    {
        if (!_hudState.TryGetValue(piece.Id, out var state) || (state.X is null && state.Y is null && state.Sprite is null && state.Text is null)) return piece;
        var now = piece.Copy();
        if (state.X is int x) now.X = x;
        if (state.Y is int y) now.Y = y;
        if (state.Sprite is { } sprite) now.Sprite = sprite;
        if (state.Text is { } text) now.Text = text;
        return now;
    }

    /// <summary>The HUD's pieces on the screen now, as they are now, in the HUD's order.</summary>
    private IEnumerable<HudPiece> HudPiecesNow => Hud.Pieces.Where(HudPieceShown).Select(HudPieceNow).ToList();

    /// <summary>The panel shown in one view (inventory, portrait and stats).</summary>
    private void SetHudView(HudPanelView view)
    {
        if (_hudCustomView != 0) { _hudCustomView = 0; _hudView = view == HudPanelView.Inventory ? HudPanelView.Portrait : HudPanelView.Inventory; }
        if (_hudView != view) ToggleHudView();
    }

    /// <summary>A view by its Id (b1190): 0 inventory, 1 portrait and stats, else a custom one (unknown: the inventory).</summary>
    private void SetHudViewId(int id)
    {
        if (id >= HudDesign.FirstCustomViewId && Hud.CustomViews.Any(v => v.Id == id))
        {
            _hudCustomView = id;
            _hudView = HudPanelView.Always; // (neither the inventory nor the portrait)
            _hudPartyView = false;
            if (_hudFocus == HudFocus.Panel) _hudFocus = HudFocus.Map;
            RefreshHudPanel();
            DrawHudCursors();
            return;
        }
        SetHudView(id == 1 ? HudPanelView.Portrait : HudPanelView.Inventory);
    }

    /// <summary>The game starts, or the party wakes: the HUD's default view (HUD Editor > Panel shows > Default).</summary>
    private void ShowDefaultHudView()
    {
        _hudDefaultViewSet = true;
        if (Hud.DefaultView != 0) SetHudViewId(Hud.DefaultView);
    }

    /// <summary>A view's keys pressed (HUD Editor > Panel shows > Keys): that view. True if they were some view's.</summary>
    private bool HudViewKeyTook(KeyEventArgs e)
    {
        if (e.IsRepeat) return false;
        string pressed = HudKeyCombo.Of(Keyboard.Modifiers, e.Key == Key.System ? e.SystemKey : e.Key);
        if (pressed.Length == 0) return false;
        foreach (var (id, _, keys) in Hud.AllViews())
            if (keys.Length > 0 && string.Equals(keys, pressed, StringComparison.OrdinalIgnoreCase)) { SetHudViewId(id); return true; }
        return false;
    }

    /// <summary>The cursor picked the Character Sprite (issues.odt 2026-12-08, Savage Empire / Martian Dreams): a thing being moved -
    /// the open bag closes so it can go back among the member's things; else its On Activate Common Event (the member shown the
    /// Activator), or the built-in: the open bag closes, else the stats show.</summary>
    private void CharacterSpritePicked()
    {
        if (Hud.First(HudPieceKind.CharacterSprite) is not { } piece) return;
        if (_hudVerb == HudVerb.Move && _hudPickedItem is not null && _hudOpenBag is not null) { _hudOpenBag = null; RefreshHudPanel(); DrawHudCursors(); return; }
        if (_hudVerb == HudVerb.Look) { FinishHudVerb(HudMember?.Name ?? "", W("YouSee", _hudOpenBag is { } open ? HudItemName(open) : HudMember?.Name ?? W("Nothing"))); return; }
        if (_hudVerb is not null and not HudVerb.Use) { FinishHudVerb("", W("NotPossible")); return; }
        if (_hudVerb is not null) EndHudVerb();
        if (piece.CommonEventId >= 0 && _systemSettings.CommonEvents.FirstOrDefault(ce => ce.Id == piece.CommonEventId) is { Commands.Count: > 0 } ev && (HudMember ?? _player) is { } who)
        {
            RunCommandsOn(ev.Commands, who);
            return;
        }
        if (_hudOpenBag is not null) { _hudOpenBag = null; RefreshHudPanel(); DrawHudCursors(); }
        else ToggleHudView();
    }

    private void InitHudPanels()
    {
        var h = _execContext.GameHandlers;
        h[EventCommandType.U6ShowHidePiece] = c =>
        {
            if (Hud.Named(c.Get("Piece")) is not { } piece) return false;
            bool now = HudPieceOwnShown(piece);
            HudStateOf(piece).Shown = c.Get("Value") switch { "Hidden" => false, "Toggled" => !now, _ => true };
            HudChanged();
            return true;
        };
        h[EventCommandType.U6HudPanel] = c =>
        {
            var member = HudMember;
            switch (c.Get("Action"))
            {
                case "Show the inventory": SetHudView(HudPanelView.Inventory); break;
                case "Show the portrait and stats": SetHudView(HudPanelView.Portrait); break;
                case "Switch inventory / stats": ToggleHudView(); break;
                case "Close the open bag": _hudOpenBag = null; RefreshHudPanel(); DrawHudCursors(); break;
                case "Show a member":
                    if (CharacterDefinitionFor(c.Get("Who")) is not { } who) return false;
                    ShowInHud(who);
                    break;
                case "Open a carried bag":
                {
                    var carrier = CharacterDefinitionFor(c.Get("Who")) ?? member;
                    if (carrier is null) return false;
                    string bagName = c.Get("Bag").Trim();
                    InventoryItemInstance? Find(List<InventoryItemInstance> list) =>
                        list.FirstOrDefault(i => IsBag(i) && (bagName.Length == 0 || string.Equals(HudItemName(i), bagName, StringComparison.OrdinalIgnoreCase))) ?? list.Select(i => Find(i.Contents)).FirstOrDefault(f => f is not null);
                    if (Find(carrier.Inventory) is not { } bag) return false;
                    ShowInHud(carrier);
                    SetHudView(HudPanelView.Inventory);
                    if (ContainerDef(bag.ItemId) is { } data) EnsureContainerSeeded(bag, data);
                    _hudOpenBag = bag;
                    RefreshHudPanel();
                    DrawHudCursors();
                    break;
                }
                default: // Close the open bag, else switch inventory / stats - the Character Sprite's own
                    if (_hudOpenBag is not null) { _hudOpenBag = null; RefreshHudPanel(); DrawHudCursors(); }
                    else ToggleHudView();
                    break;
            }
            return true;
        };
        h[EventCommandType.U6ShowHidePanel] = c =>
        {
            if (Hud.Named(c.Get("Piece")) is not { } panel || !Hud.IsCustomPanel(panel)) return false;
            bool open = HudPieceOwnShown(panel);
            HudStateOf(panel).Shown = c.Get("Value") switch { "Closed" => false, "Toggled" => !open, _ => true };
            HudChanged();
            return true;
        };
        h[EventCommandType.U6SetPiecePicture] = c =>
        {
            if (Hud.Named(c.Get("Piece")) is not { } piece) return false;
            if (c.Get("Own") != "True" && c.Get("From") is { Length: > 0 } from && from != "This sprite")
            {
                // A character's look (b806): the member the panel shows, the main character, or someone - its pose, its facing.
                var who = from.StartsWith("The member") ? _hudMember ?? _player : from.StartsWith("The main") ? _player : CharacterDefinitionFor(c.Get("Who"));
                if (who is null) return false;
                var facing = Enum.TryParse<SpriteDirection>(c.Get("Facing"), out var f) ? f : SpriteDirection.South;
                var sprite = ResolveCharacterSprite(who, PoseByName(c.Get("Pose").Trim() is { Length: > 0 } pn ? pn : "Idle"), facing, out _, out string? key)
                             ?? ResolveCharacterSprite(who, PoseByName("Idle"), facing, out _, out key);
                if (sprite is null || key is null) return false;
                int slash = key.IndexOf('/');
                HudStateOf(piece).Sprite = new SpriteLink { SpriteGroup = key[..slash], SpriteName = key[(slash + 1)..] };
                HudChanged();
                return true;
            }
            HudStateOf(piece).Sprite = c.Get("Own") == "True" || c.Get("SpriteName").Length == 0 ? null : new SpriteLink { SpriteGroup = c.Get("SpriteGroup"), SpriteName = c.Get("SpriteName") };
            HudChanged();
            return true;
        };
        h[EventCommandType.U6SetPieceText] = c =>
        {
            if (Hud.Named(c.Get("Piece")) is not { } piece) return false;
            HudStateOf(piece).Text = SceneWords(c.Get("Text")); // {formulas} worked out now (U6GameWindow.U6Scene.cs)
            HudChanged();
            return true;
        };
        h[EventCommandType.U6MovePiece] = c =>
        {
            if (Hud.Named(c.Get("Piece")) is not { } piece) return false;
            var state = HudStateOf(piece);
            if (c.Get("Back") == "True") { state.X = null; state.Y = null; }
            else { state.X = (int)Math.Round(FormulaNumber(c, "X")); state.Y = (int)Math.Round(FormulaNumber(c, "Y")); }
            HudChanged();
            return true;
        };
        h[EventCommandType.U6EnablePanelKey] = c => SetPanelKey(c, on: true);
        h[EventCommandType.U6DisablePanelKey] = c => SetPanelKey(c, on: false);
    }

    private bool SetPanelKey(EventCommand c, bool on)
    {
        if (Hud.Named(c.Get("Piece")) is not { } panel || !Hud.IsCustomPanel(panel)) return false;
        HudStateOf(panel).KeyOff = !on;
        return true;
    }

    private void HudChanged()
    {
        BuildHud();
        DrawHudCursors();
    }

    /// <summary>A custom panel's key (HUD Editor; not switched off): it opens or closes. True when taken.</summary>
    private bool HudPanelKeyTook(Key pressed)
    {
        var now = Keyboard.Modifiers;
        foreach (var panel in Hud.CustomPanels)
        {
            if (panel.Key.Trim().Length == 0 || (_hudState.TryGetValue(panel.Id, out var s) && s.KeyOff)) continue;
            var (key, held) = U8KeyCapture.Parse(panel.Key.Trim());
            if (key != pressed) continue;
            if (held != ModifierKeys.None ? (now & held) != held : (now & (ModifierKeys.Control | ModifierKeys.Alt)) != 0) continue;
            HudStateOf(panel).Shown = !HudPieceOwnShown(panel);
            HudChanged();
            return true;
        }
        return false;
    }

    /// <summary>A save: what the commands changed. A load: the same back.</summary>
    private List<U6HudPieceState> SavedHudPieces() => _hudState.Values.ToList();
    private void RestoreHudPieces(List<U6HudPieceState>? saved)
    {
        _hudState.Clear();
        foreach (var state in saved ?? new List<U6HudPieceState>()) _hudState[state.Id] = state;
    }
}
